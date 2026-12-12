// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif
import CoralMath

/// Top-level input mode: RPN or Algebraic.
public enum InputMode: String, Sendable, Hashable, Codable, CaseIterable {
    case rpn = "RPN"
    case algebraic = "ALG"
}

/// Unified key actions dispatched by the UI keypad (and keystroke recorder in Phase 6).
public enum CalcAction: Sendable, Hashable, Codable {
    case digit(String)            // "0".."9", "."
    case exponent                 // EE
    case toggleSign               // +/- (CHS)
    case backspace
    case clearEntry               // CLx / C
    case clearAll                 // AC / CLST

    // RPN stack actions
    case enter
    case swapXY
    case rollDown
    case rollUp
    case drop
    case lastX

    // Algebraic actions
    case evaluate                 // =
    case leftParen
    case rightParen
    case comma
    case cursorLeft
    case cursorRight

    // Binary ops
    case add, subtract, multiply, divide
    case power, nthRoot, modulo, nCr, nPr
    case gcd, lcm, hypot, percentChange

    // Unary ops
    case square, cube, sqrt, cbrt, reciprocal, abs, factorial, percent
    case sin, cos, tan, asin, acos, atan
    case sinh, cosh, tanh, asinh, acosh, atanh
    case ln, log10, log2, exp, pow10, pow2  // log2 left off the keypad in 1.0.1; kept so recorded macros still decode
    case logBase                  // logᵧx: log base Y of X
    case fibonacci, nextPrime, floor, ceil, fracPart, intPart, round, random

    // Complex, Base-N, Units
    case conjugate
    case realPart
    case imagPart
    case argument
    case togglePolarRect
    case bitwiseAnd, bitwiseOr, bitwiseXor, bitwiseNot, shiftLeft, shiftRight
    case convertBase(NumberBase)
    case applyUnit(String)

    // Constants & Variables
    case constant(String)         // "π", "e", "φ", "ANS"
    case storeVariable(String)
    case recallVariable(String)
    case memoryAdd(String)
    case memorySubtract(String)
    case memoryClear(String)
    case pushValue(CalcValue)
}

/// Record emitted whenever an evaluation completes (for History Tape).
public struct CalcHistoryRecord: Sendable, Hashable, Codable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let mode: InputMode
    public let expression: String
    public let result: CalcValue
    public let formattedResult: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        mode: InputMode,
        expression: String,
        result: CalcValue,
        formattedResult: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.mode = mode
        self.expression = expression
        self.result = result
        self.formattedResult = formattedResult
    }
}

/// Unified calculator engine coordinating RPN, Algebraic, mode switching (X ↔ ANS),
/// variables/memory registers, display formatting, and history emission.
public struct CalculatorEngine: Sendable {
    public var inputMode: InputMode = .rpn
    public var angleMode: AngleMode = .deg
    public var displayFormat: DisplayFormat = .normal
    public var preferExact: Bool = true
    public var useThousandsSeparator: Bool = true
    public var useSIPrefixes: Bool = true

    public var rpn: RPNEngine
    public var algebraic: AlgebraicEngine
    public var numberBase: NumberBase {
        get { rpn.numberBase }
        set { rpn.numberBase = newValue }
    }
    public var wordSize: WordSize {
        get { rpn.wordSize }
        set { rpn.wordSize = newValue }
    }
    public var isSignedBaseN: Bool {
        get { rpn.isSignedBaseN }
        set { rpn.isSignedBaseN = newValue }
    }
    public var variables: [String: CalcValue] = [:]
    // Built-ins use fixed ids and dates so devices syncing through iCloud agree they're the same items.
    private static let builtInDate = Date(timeIntervalSince1970: 0)
    public var userFormulas: [UserFormula] = [
        UserFormula(id: UUID(uuidString: "C0A1A000-0000-4000-8000-000000000001")!, name: "hyp", parameters: ["a", "b"],
                    body: "sqrt(a^2 + b^2)", updatedAt: Self.builtInDate),
        UserFormula(id: UUID(uuidString: "C0A1A000-0000-4000-8000-000000000002")!, name: "quad", parameters: ["a", "b", "c"],
                    body: "(-b + sqrt(b^2 - 4*a*c)) / (2*a)", updatedAt: Self.builtInDate)
    ]
    public var keystrokePrograms: [KeystrokeProgram] = [
        KeystrokeProgram(id: UUID(uuidString: "C0A1A000-0000-4000-8000-000000000011")!, name: "Circle Area", steps: [
            .label("AREA"), .action(.square), .action(.constant("π")), .action(.multiply), .rtn
        ], updatedAt: Self.builtInDate),
        KeystrokeProgram(id: UUID(uuidString: "C0A1A000-0000-4000-8000-000000000012")!, name: "Celsius → Fahrenheit", steps: [
            .label("C2F"), .action(.pushValue(CalcValue(9))), .action(.multiply),
            .action(.pushValue(CalcValue(5))), .action(.divide),
            .action(.pushValue(CalcValue(32))), .action(.add), .rtn
        ], updatedAt: Self.builtInDate)
    ]
    public var recentHistory: [CalcHistoryRecord] = []
    public var lastErrorMessage: String? = nil

    public init(
        inputMode: InputMode = .rpn,
        stackMode: RPNStackMode = .classic4,
        angleMode: AngleMode = .deg
    ) {
        self.inputMode = inputMode
        self.angleMode = angleMode
        self.rpn = RPNEngine(mode: stackMode)
        self.algebraic = AlgebraicEngine()
    }

    public var formatter: CalcFormatter {
        CalcFormatter(
            displayFormat: displayFormat,
            preferExact: preferExact,
            useThousandsSeparator: useThousandsSeparator,
            useSIPrefixes: useSIPrefixes,
            angleMode: angleMode
        )
    }

    public func format(_ value: CalcValue) -> String {
        formatter.format(value)
    }

    public mutating func cycleWordSize() {
        let order: [WordSize] = [.bits64, .bits32, .bits16, .bits8]
        let idx = order.firstIndex(of: wordSize) ?? 0
        let next = order[(idx + 1) % order.count]
        wordSize = next
        rewrapCurrentIntegerForBaseSettings()
    }

    public mutating func toggleSignedBaseN() {
        isSignedBaseN.toggle()
        rewrapCurrentIntegerForBaseSettings()
    }

    private mutating func rewrapCurrentIntegerForBaseSettings() {
        switch inputMode {
        case .rpn:
            rpn.commitEntryIfNeeded()
            if case .integer(let b) = rpn.x {
                rpn.setX(.integer(BaseNInteger(rawBits: b.rawBits, wordSize: wordSize, isSigned: isSignedBaseN, base: b.base)))
            }
        case .algebraic:
            if case .integer(let b) = algebraic.ans {
                algebraic.setAns(.integer(BaseNInteger(rawBits: b.rawBits, wordSize: wordSize, isSigned: isSignedBaseN, base: b.base)))
            }
        }
    }

    /// Switches between RPN and Algebraic modes, carrying the current value (X ↔ ANS).
    public mutating func switchMode(to newMode: InputMode) {
        guard newMode != inputMode else { return }
        lastErrorMessage = nil
        switch newMode {
        case .algebraic:
            rpn.commitEntryIfNeeded()
            algebraic.setAns(rpn.x)
        case .rpn:
            let carry = algebraic.livePreview(angleMode: angleMode, variables: variables) ?? algebraic.ans
            rpn.setX(carry)
        }
        inputMode = newMode
    }

    public mutating func toggleExactDecimal() {
        preferExact.toggle()
    }

    public mutating func cycleAngleMode() {
        switch angleMode {
        case .deg: angleMode = .rad
        case .rad: angleMode = .grad
        case .grad: angleMode = .deg
        }
    }

    private func resolveUserFunction(_ name: String, _ args: [CalcValue]) -> CalcValue? {
        guard let formula = userFormulas.first(where: { $0.name == name }) else { return nil }
        return FormulaScriptEngine.evaluate(
            formula: formula,
            arguments: args,
            angleMode: angleMode,
            globalVariables: variables,
            allFormulas: userFormulas
        )
    }

    /// Executes a user formula directly from the RPN stack (pops N args) or with explicit arguments.
    @discardableResult
    public mutating func runFormula(_ formula: UserFormula, arguments: [CalcValue]? = nil) -> CalcValue {
        let args: [CalcValue]
        if let explicit = arguments {
            args = explicit
        } else {
            rpn.commitEntryIfNeeded()
            var popped: [CalcValue] = []
            for _ in 0..<formula.parameters.count {
                popped.append(rpn.x)
                rpn.drop()
            }
            args = popped.reversed()
        }
        let result = FormulaScriptEngine.evaluate(
            formula: formula,
            arguments: args,
            angleMode: angleMode,
            globalVariables: variables,
            allFormulas: userFormulas
        )
        if !result.isError {
            if inputMode == .rpn { rpn.pushValue(result) }
            else { algebraic.setAns(result) }
            let argStr = args.map { format($0) }.joined(separator: ", ")
            _ = recordHistory(expression: "\(formula.name)(\(argStr))", result: result)
        } else if case .error(let err) = result {
            lastErrorMessage = err.description
        }
        return result
    }

    public mutating func runKeystrokeProgram(_ program: KeystrokeProgram) {
        KeystrokeRunner.run(program: program, engine: &self)
        _ = recordHistory(expression: "XEQ \"\(program.name)\"", result: currentValue)
    }

    /// Current live preview string in Algebraic mode (nil if buffer empty or incomplete).
    public var algebraicLivePreviewText: String? {
        guard inputMode == .algebraic else { return nil }
        guard let val = algebraic.livePreview(angleMode: angleMode, variables: variables, userFunction: resolveUserFunction) else { return nil }
        return format(val)
    }

    /// Primary active value (`X` in RPN, `livePreview ?? ANS` in Algebraic).
    public var currentValue: CalcValue {
        switch inputMode {
        case .rpn:
            return rpn.x
        case .algebraic:
            return algebraic.livePreview(angleMode: angleMode, variables: variables, userFunction: resolveUserFunction) ?? algebraic.ans
        }
    }

    // MARK: - Action Dispatch

    @discardableResult
    public mutating func perform(_ action: CalcAction) -> CalcHistoryRecord? {
        lastErrorMessage = nil
        switch inputMode {
        case .rpn:
            return performRPN(action)
        case .algebraic:
            return performAlgebraic(action)
        }
    }

    private mutating func recordHistory(expression: String, result: CalcValue) -> CalcHistoryRecord? {
        if case .error(let err) = result {
            lastErrorMessage = err.description
            return nil
        }
        let rec = CalcHistoryRecord(
            mode: inputMode,
            expression: expression,
            result: result,
            formattedResult: format(result)
        )
        recentHistory.insert(rec, at: 0)
        if recentHistory.count > 200 {
            recentHistory.removeLast(recentHistory.count - 200)
        }
        return rec
    }

    // MARK: - RPN Dispatch

    private mutating func performRPN(_ action: CalcAction) -> CalcHistoryRecord? {
        switch action {
        case .digit(let d):
            rpn.inputDigit(d); return nil
        case .exponent:
            rpn.inputExponent(); return nil
        case .toggleSign:
            rpn.toggleSign(); return nil
        case .backspace:
            rpn.backspace(); return nil
        case .clearEntry:
            rpn.clearX(); return nil
        case .clearAll:
            rpn.clearStack(); return nil
        case .enter:
            rpn.enter(); return nil
        case .swapXY:
            rpn.swapXY(); return nil
        case .rollDown:
            rpn.rollDown(); return nil
        case .rollUp:
            rpn.rollUp(); return nil
        case .drop:
            rpn.drop(); return nil
        case .lastX:
            rpn.recallLastX(); return nil

        case .constant(let name):
            switch name {
            case "π": rpn.pushValue(.pi)
            case "e": rpn.pushValue(.e)
            case "φ": rpn.pushValue(.phi)
            case "i": rpn.pushValue(.imaginaryUnit)
            case "ANS": rpn.recallLastX()
            default: break
            }
            return nil

        case .conjugate: return applyRPNUnary("conj", MathOperations.conjugate)
        case .realPart: return applyRPNUnary("Re", MathOperations.realPart)
        case .imagPart: return applyRPNUnary("Im", MathOperations.imagPart)
        case .argument:
            let mode = angleMode
            return applyRPNUnary("arg", { MathOperations.argument($0, angleMode: mode) })
        case .togglePolarRect: return applyRPNUnary("R↔P", MathOperations.toggleComplexForm)
        case .bitwiseAnd: return applyRPNBinary("AND", MathOperations.bitwiseAnd)
        case .bitwiseOr: return applyRPNBinary("OR", MathOperations.bitwiseOr)
        case .bitwiseXor: return applyRPNBinary("XOR", MathOperations.bitwiseXor)
        case .bitwiseNot: return applyRPNUnary("NOT", MathOperations.bitwiseNot)
        case .shiftLeft: return applyRPNBinary("<<", MathOperations.shiftLeft)
        case .shiftRight: return applyRPNBinary(">>", MathOperations.shiftRight)
        case .convertBase(let base):
            rpn.commitEntryIfNeeded()
            if base == .dec {
                rpn.numberBase = .dec
                if case .integer(let b) = rpn.x {
                    rpn.setX(.real(ExactReal(BigDecimal(BigInt(b.signedValue)))))
                }
                return nil
            }
            let converted = MathOperations.convertToBase(rpn.x, base: base, wordSize: wordSize, isSigned: isSignedBaseN)
            if case .error(let err) = converted {
                lastErrorMessage = err.description
                return nil
            }
            rpn.numberBase = base
            return applyRPNUnary(base.label, { _ in converted })
        case .applyUnit(let sym):
            guard let def = UnitCatalog.unit(symbol: sym) else { return nil }
            return applyRPNUnary(sym, { MathOperations.attachUnit($0, unit: def) })

        case .pushValue(let val):
            rpn.pushValue(val); return nil

        case .storeVariable(let name):
            rpn.commitEntryIfNeeded()
            variables[name] = rpn.x
            return nil

        case .recallVariable(let name):
            if let val = variables[name] {
                rpn.pushValue(val)
            } else {
                lastErrorMessage = "Undefined: \(name)"
            }
            return nil

        case .memoryAdd(let name):
            rpn.commitEntryIfNeeded()
            let cur = variables[name] ?? .zero
            variables[name] = MathOperations.add(cur, rpn.x)
            return nil

        case .memorySubtract(let name):
            rpn.commitEntryIfNeeded()
            let cur = variables[name] ?? .zero
            variables[name] = MathOperations.subtract(cur, rpn.x)
            return nil

        case .memoryClear(let name):
            variables.removeValue(forKey: name)
            return nil

        // Binary operations
        case .add: return applyRPNBinary("+", MathOperations.add)
        case .subtract: return applyRPNBinary("−", MathOperations.subtract)
        case .multiply: return applyRPNBinary("×", MathOperations.multiply)
        case .divide: return applyRPNBinary("÷", MathOperations.divide)
        case .power: return applyRPNBinary("^", MathOperations.power)
        case .nthRoot: return applyRPNBinary("ʸ√", { y, x in MathOperations.nthRoot(y, n: x) })
        case .modulo: return applyRPNBinary("mod", MathOperations.modulo)
        case .nCr: return applyRPNBinary("nCr", MathOperations.combinations)
        case .nPr: return applyRPNBinary("nPr", MathOperations.permutations)
        case .logBase: return applyRPNBinary("logb", { y, x in MathOperations.logBase(x, base: y) })
        case .gcd: return applyRPNBinary("gcd", MathOperations.gcd)
        case .lcm: return applyRPNBinary("lcm", MathOperations.lcm)
        case .hypot: return applyRPNBinary("hypot", MathOperations.hypot)
        case .percentChange: return applyRPNBinary("Δ%", MathOperations.percentChange)

        // Unary operations
        case .square: return applyRPNUnary("x²", MathOperations.square)
        case .cube: return applyRPNUnary("x³", MathOperations.cube)
        case .sqrt: return applyRPNUnary("√", MathOperations.sqrt)
        case .cbrt: return applyRPNUnary("∛", MathOperations.cbrt)
        case .reciprocal: return applyRPNUnary("1/x", MathOperations.reciprocal)
        case .abs: return applyRPNUnary("|x|", MathOperations.abs)
        case .factorial: return applyRPNUnary("x!", MathOperations.factorial)
        case .percent: return applyRPNUnary("%", MathOperations.percent)
        case .sin:
            let mode = angleMode
            return applyRPNUnary("sin", { MathOperations.sin($0, angleMode: mode) })
        case .cos:
            let mode = angleMode
            return applyRPNUnary("cos", { MathOperations.cos($0, angleMode: mode) })
        case .tan:
            let mode = angleMode
            return applyRPNUnary("tan", { MathOperations.tan($0, angleMode: mode) })
        case .asin:
            let mode = angleMode
            return applyRPNUnary("asin", { MathOperations.asin($0, angleMode: mode) })
        case .acos:
            let mode = angleMode
            return applyRPNUnary("acos", { MathOperations.acos($0, angleMode: mode) })
        case .atan:
            let mode = angleMode
            return applyRPNUnary("atan", { MathOperations.atan($0, angleMode: mode) })
        case .sinh: return applyRPNUnary("sinh", MathOperations.sinh)
        case .cosh: return applyRPNUnary("cosh", MathOperations.cosh)
        case .tanh: return applyRPNUnary("tanh", MathOperations.tanh)
        case .asinh: return applyRPNUnary("asinh", MathOperations.asinh)
        case .acosh: return applyRPNUnary("acosh", MathOperations.acosh)
        case .atanh: return applyRPNUnary("atanh", MathOperations.atanh)
        case .ln: return applyRPNUnary("ln", MathOperations.ln)
        case .log10: return applyRPNUnary("log", MathOperations.log10)
        case .log2: return applyRPNUnary("log₂", MathOperations.log2)
        case .exp: return applyRPNUnary("eˣ", MathOperations.exp)
        case .pow10: return applyRPNUnary("10ˣ", MathOperations.pow10)
        case .pow2: return applyRPNUnary("2ˣ", MathOperations.pow2)
        case .fibonacci: return applyRPNUnary("fib", MathOperations.fibonacci)
        case .nextPrime: return applyRPNUnary("nextP", MathOperations.nextPrime)
        case .floor: return applyRPNUnary("⌊x⌋", MathOperations.floor)
        case .ceil: return applyRPNUnary("⌈x⌉", MathOperations.ceil)
        case .fracPart: return applyRPNUnary("FP", MathOperations.fracPart)
        case .intPart: return applyRPNUnary("IP", MathOperations.intPart)
        case .round: return applyRPNUnary("rnd", MathOperations.round)
        case .random:
            rpn.pushValue(MathOperations.randomUnit())
            return nil

        case .evaluate, .leftParen, .rightParen, .comma, .cursorLeft, .cursorRight:
            return nil
        }
    }

    private mutating func applyRPNBinary(_ symbol: String, _ op: (CalcValue, CalcValue) -> CalcValue) -> CalcHistoryRecord? {
        rpn.commitEntryIfNeeded()
        let yStr = format(rpn.y)
        let xStr = format(rpn.x)
        let res = rpn.applyBinary(op)
        return recordHistory(expression: "\(yStr) \(symbol) \(xStr)", result: res)
    }

    private mutating func applyRPNUnary(_ symbol: String, _ op: (CalcValue) -> CalcValue) -> CalcHistoryRecord? {
        rpn.commitEntryIfNeeded()
        let xStr = format(rpn.x)
        let res = rpn.applyUnary(op)
        return recordHistory(expression: "\(symbol)(\(xStr))", result: res)
    }

    // MARK: - Algebraic Dispatch

    private mutating func performAlgebraic(_ action: CalcAction) -> CalcHistoryRecord? {
        switch action {
        case .digit(let d):
            algebraic.insertDigit(d, base: numberBase); return nil
        case .exponent:
            algebraic.insertDigit("e"); return nil
        case .toggleSign:
            algebraic.toggleSignAtCursor(); return nil
        case .backspace:
            algebraic.backspace()
            if algebraic.ans.isError { algebraic.setAns(.zero) }
            return nil
        case .clearEntry:
            algebraic.clear()
            if algebraic.ans.isError { algebraic.setAns(.zero) }
            return nil
        case .clearAll:
            algebraic.clear()
            algebraic.setAns(.zero)
            return nil
        case .leftParen:
            algebraic.insertToken(.leftParen); return nil
        case .rightParen:
            algebraic.insertToken(.rightParen); return nil
        case .comma:
            algebraic.insertToken(.comma); return nil
        case .cursorLeft:
            algebraic.moveCursorLeft(); return nil
        case .cursorRight:
            algebraic.moveCursorRight(); return nil

        case .evaluate, .enter:
            let expr = algebraic.expressionText
            guard !expr.isEmpty else { return nil }
            let res = algebraic.evaluate(angleMode: angleMode, variables: variables, userFunction: resolveUserFunction)
            return recordHistory(expression: expr, result: res)

        case .add: algebraic.insertToken(.binaryOp("+")); return nil
        case .subtract: algebraic.insertToken(.binaryOp("−")); return nil
        case .multiply: algebraic.insertToken(.binaryOp("×")); return nil
        case .divide: algebraic.insertToken(.binaryOp("÷")); return nil
        case .power: algebraic.insertToken(.binaryOp("^")); return nil
        case .nthRoot: algebraic.insertToken(.binaryOp("ʸ√")); return nil
        case .modulo: algebraic.insertToken(.binaryOp("mod")); return nil
        case .nCr: algebraic.insertToken(.binaryOp("nCr")); return nil
        case .nPr: algebraic.insertToken(.binaryOp("nPr")); return nil
        case .gcd: algebraic.insertFunction("gcd"); return nil
        case .logBase: algebraic.insertFunction("logb"); return nil
        case .lcm: algebraic.insertFunction("lcm"); return nil
        case .hypot: algebraic.insertFunction("hypot"); return nil
        case .percentChange: algebraic.insertFunction("chg"); return nil

        case .square: algebraic.insertToken(.postfixOp("²")); return nil
        case .cube: algebraic.insertToken(.postfixOp("³")); return nil
        case .factorial: algebraic.insertToken(.postfixOp("!")); return nil
        case .percent: algebraic.insertToken(.postfixOp("%")); return nil
        case .reciprocal:
            algebraic.insertToken(.binaryOp("^"))
            algebraic.insertToken(.leftParen)
            algebraic.insertToken(.binaryOp("−"))
            algebraic.insertDigit("1")
            algebraic.insertToken(.rightParen)
            return nil

        case .sqrt: algebraic.insertFunction("√"); return nil
        case .cbrt: algebraic.insertFunction("∛"); return nil
        case .abs: algebraic.insertFunction("abs"); return nil
        case .sin: algebraic.insertFunction("sin"); return nil
        case .cos: algebraic.insertFunction("cos"); return nil
        case .tan: algebraic.insertFunction("tan"); return nil
        case .asin: algebraic.insertFunction("asin"); return nil
        case .acos: algebraic.insertFunction("acos"); return nil
        case .atan: algebraic.insertFunction("atan"); return nil
        case .sinh: algebraic.insertFunction("sinh"); return nil
        case .cosh: algebraic.insertFunction("cosh"); return nil
        case .tanh: algebraic.insertFunction("tanh"); return nil
        case .asinh: algebraic.insertFunction("asinh"); return nil
        case .acosh: algebraic.insertFunction("acosh"); return nil
        case .atanh: algebraic.insertFunction("atanh"); return nil
        case .ln: algebraic.insertFunction("ln"); return nil
        case .log10: algebraic.insertFunction("log"); return nil
        case .log2: algebraic.insertFunction("log2"); return nil
        case .exp: algebraic.insertFunction("exp"); return nil
        case .pow10:
            algebraic.insertDigit("1"); algebraic.insertDigit("0")
            algebraic.insertToken(.binaryOp("^"))
            return nil
        case .pow2:
            algebraic.insertDigit("2")
            algebraic.insertToken(.binaryOp("^"))
            return nil
        case .fibonacci: algebraic.insertFunction("fib"); return nil
        case .nextPrime: algebraic.insertFunction("nextp"); return nil
        case .floor: algebraic.insertFunction("floor"); return nil
        case .ceil: algebraic.insertFunction("ceil"); return nil
        case .fracPart: algebraic.insertFunction("fp"); return nil
        case .intPart: algebraic.insertFunction("ip"); return nil
        case .round: algebraic.insertFunction("rnd"); return nil
        case .random:
            let val = MathOperations.randomUnit()
            algebraic.insertToken(.number(val.decimalValue?.description ?? "0"))
            return nil

        case .constant(let name):
            algebraic.insertToken(.constant(name)); return nil

        case .pushValue(let val):
            algebraic.insertToken(.number(val.decimalValue?.description ?? "0")); return nil

        case .storeVariable(let name):
            variables[name] = currentValue; return nil

        case .recallVariable(let name):
            algebraic.insertToken(.variable(name)); return nil

        case .memoryAdd(let name):
            let cur = variables[name] ?? .zero
            variables[name] = MathOperations.add(cur, currentValue)
            return nil

        case .memorySubtract(let name):
            let cur = variables[name] ?? .zero
            variables[name] = MathOperations.subtract(cur, currentValue)
            return nil

        case .memoryClear(let name):
            variables.removeValue(forKey: name); return nil

        case .swapXY, .rollDown, .rollUp, .drop, .lastX:
            return nil
        case .conjugate: algebraic.insertFunction("conj"); return nil
        case .realPart: algebraic.insertFunction("re"); return nil
        case .imagPart: algebraic.insertFunction("im"); return nil
        case .argument: algebraic.insertFunction("arg"); return nil
        case .togglePolarRect:
            algebraic.setAns(MathOperations.toggleComplexForm(algebraic.ans)); return nil
        case .bitwiseAnd: algebraic.insertToken(.binaryOp("AND")); return nil
        case .bitwiseOr: algebraic.insertToken(.binaryOp("OR")); return nil
        case .bitwiseXor: algebraic.insertToken(.binaryOp("XOR")); return nil
        case .bitwiseNot: algebraic.insertFunction("NOT"); return nil
        case .shiftLeft, .shiftRight: return nil
        case .convertBase(let base):
            if base == .dec {
                rpn.numberBase = .dec
                if case .integer(let b) = currentValue {
                    algebraic.setAns(.real(ExactReal(BigDecimal(BigInt(b.signedValue)))))
                }
                return nil
            }
            let converted = MathOperations.convertToBase(currentValue, base: base, wordSize: wordSize, isSigned: isSignedBaseN)
            if case .error(let err) = converted {
                lastErrorMessage = err.description
                return nil
            }
            rpn.numberBase = base
            algebraic.setAns(converted)
            return nil
        case .applyUnit(let sym):
            guard let def = UnitCatalog.unit(symbol: sym) else { return nil }
            let res = MathOperations.attachUnit(currentValue, unit: def)
            if case .error(let err) = res { lastErrorMessage = err.description; return nil }
            algebraic.setAns(res)
            return nil
        }
    }
}

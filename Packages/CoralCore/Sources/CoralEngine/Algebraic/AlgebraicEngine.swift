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

/// Tokens in an algebraic expression buffer.
public enum ExprToken: Sendable, Hashable, Codable, CustomStringConvertible {
    case number(String)
    case constant(String)       // "π", "e", "φ", "ANS"
    case variable(String)       // Named variables e.g. "x", "mass"
    case binaryOp(String)       // "+", "−", "×", "÷", "^", "mod", "nCr", "nPr", "ʸ√"
    case postfixOp(String)      // "!", "%", "²", "³"
    case function(String)       // "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh", "asinh", "acosh", "atanh", "ln", "log", "log2", "√", "∛", "abs", "exp"
    case leftParen
    case rightParen
    case comma

    public var description: String {
        switch self {
        case .number(let s): return s
        case .constant(let c): return c
        case .variable(let v): return v
        case .binaryOp(let op): return op
        case .postfixOp(let op): return op
        case .function(let fn): return "\(fn)("
        case .leftParen: return "("
        case .rightParen: return ")"
        case .comma: return ","
        }
    }
}

/// Editable algebraic expression engine with cursor navigation, implicit multiplication,
/// operator precedence, auto-closing parens for live preview, and ANS memory.
public struct AlgebraicEngine: Sendable {
    public private(set) var tokens: [ExprToken] = []
    public private(set) var cursorIndex: Int = 0
    public private(set) var ans: CalcValue = .zero
    public private(set) var lastExpression: String = ""
    public private(set) var lastError: CalcError? = nil

    public init() {}

    /// Restores ANS and the last evaluated expression, e.g. after the app restarts.
    public init(ans: CalcValue, lastExpression: String) {
        self.ans = ans
        self.lastExpression = lastExpression
    }

    public var isEmpty: Bool { tokens.isEmpty }

    /// Plain text rendering of the expression buffer.
    public var expressionText: String {
        tokens.map(\.description).joined()
    }

    /// Split expression text around the cursor for rendering a blinking caret in SwiftUI.
    public var textAroundCursor: (before: String, after: String) {
        let clamped = max(0, min(cursorIndex, tokens.count))
        let before = tokens[0..<clamped].map(\.description).joined()
        let after = tokens[clamped..<tokens.count].map(\.description).joined()
        return (before, after)
    }

    public mutating func setAns(_ value: CalcValue) {
        self.ans = value
    }

    // MARK: - Editing

    public mutating func clear() {
        tokens = []
        cursorIndex = 0
        lastError = nil
    }

    public mutating func moveCursorLeft() {
        if cursorIndex > 0 { cursorIndex -= 1 }
    }

    public mutating func moveCursorRight() {
        if cursorIndex < tokens.count { cursorIndex += 1 }
    }

    public mutating func moveCursor(to index: Int) {
        cursorIndex = max(0, min(index, tokens.count))
    }

    public mutating func insertDigit(_ rawDigit: String, base: NumberBase = .dec) {
        lastError = nil
        let digit = (rawDigit == "e" && base == .dec) ? "e" : rawDigit.uppercased()
        if base != .dec {
            let valid: Bool
            switch base {
            case .bin: valid = (digit == "0" || digit == "1")
            case .oct: valid = (digit.count == 1 && ("0"..."7").contains(digit))
            case .hex: valid = (digit.count == 1 && (("0"..."9").contains(digit) || ("A"..."F").contains(digit)))
            case .dec: valid = true
            }
            guard valid else { return }
            let prefix = base.prefix
            if cursorIndex > 0, case .number(var num) = tokens[cursorIndex - 1], num.hasPrefix(prefix) {
                num += digit
                tokens[cursorIndex - 1] = .number(num)
                return
            }
            tokens.insert(.number(prefix + digit), at: cursorIndex)
            cursorIndex += 1
            return
        }
        // Merge into adjacent number token immediately before cursor if present
        if cursorIndex > 0, case .number(var num) = tokens[cursorIndex - 1] {
            if digit == "." && (num.contains(".") || num.contains("e")) { return }
            if digit == "e" && num.contains("e") { return }
            num += digit
            tokens[cursorIndex - 1] = .number(num)
            return
        }
        let initial = (digit == ".") ? "0." : (digit == "e" ? "1e" : digit)
        tokens.insert(.number(initial), at: cursorIndex)
        cursorIndex += 1
    }

    public mutating func insertToken(_ token: ExprToken) {
        lastError = nil
        // Convenience: if expression is empty and user presses a binary op, prepend ANS
        if tokens.isEmpty, case .binaryOp(let op) = token, op != "−" {
            tokens.append(.constant("ANS"))
            cursorIndex = 1
        }
        tokens.insert(token, at: cursorIndex)
        cursorIndex += 1
    }

    public mutating func insertFunction(_ name: String) {
        insertToken(.function(name))
    }

    public mutating func toggleSignAtCursor() {
        if cursorIndex > 0, case .number(var num) = tokens[cursorIndex - 1] {
            if let eIdx = num.firstIndex(of: "e") {
                let after = num.index(after: eIdx)
                if after < num.endIndex && num[after] == "-" {
                    num.remove(at: after)
                } else {
                    num.insert("-", at: after)
                }
            } else if num.hasPrefix("-") {
                num.removeFirst()
            } else {
                num.insert("-", at: num.startIndex)
            }
            tokens[cursorIndex - 1] = .number(num)
        } else {
            insertToken(.binaryOp("−"))
        }
    }

    public mutating func backspace() {
        lastError = nil
        guard cursorIndex > 0 else { return }
        if case .number(var num) = tokens[cursorIndex - 1], num.count > 1 {
            num.removeLast()
            if num == "-" {
                tokens.remove(at: cursorIndex - 1)
                cursorIndex -= 1
            } else {
                tokens[cursorIndex - 1] = .number(num)
            }
        } else {
            tokens.remove(at: cursorIndex - 1)
            cursorIndex -= 1
        }
    }

    // MARK: - Evaluation

    public func livePreview(
        angleMode: AngleMode,
        variables: [String: CalcValue] = [:],
        userFunction: ((String, [CalcValue]) -> CalcValue?)? = nil
    ) -> CalcValue? {
        guard !tokens.isEmpty else { return nil }
        let res = AlgebraicEvaluator.evaluate(
            tokens: tokens,
            angleMode: angleMode,
            ans: ans,
            variables: variables,
            userFunction: userFunction,
            autoCloseParens: true
        )
        if case .error = res { return nil }
        return res
    }

    @discardableResult
    public mutating func evaluate(
        angleMode: AngleMode,
        variables: [String: CalcValue] = [:],
        userFunction: ((String, [CalcValue]) -> CalcValue?)? = nil
    ) -> CalcValue {
        if tokens.isEmpty { return ans }
        let expr = expressionText
        let res = AlgebraicEvaluator.evaluate(
            tokens: tokens,
            angleMode: angleMode,
            ans: ans,
            variables: variables,
            userFunction: userFunction,
            autoCloseParens: true
        )
        if case .error(let err) = res {
            lastError = err
            return res
        }
        lastError = nil
        lastExpression = expr
        ans = res
        tokens = []
        cursorIndex = 0
        return res
    }
}

/// Recursive-descent / Pratt parser for `ExprToken` streams with implicit multiplication.
public enum AlgebraicEvaluator {

    /// Convenience helper to tokenize and evaluate a plain string expression (used in tests, scripts, and graphing).
    public static func evaluateString(
        _ input: String,
        angleMode: AngleMode = .rad,
        ans: CalcValue = .zero,
        variables: [String: CalcValue] = [:],
        userFunction: ((String, [CalcValue]) -> CalcValue?)? = nil
    ) -> CalcValue {
        let tokens = tokenize(input)
        return evaluate(
            tokens: tokens,
            angleMode: angleMode,
            ans: ans,
            variables: variables,
            userFunction: userFunction,
            autoCloseParens: true
        )
    }

    public static func tokenize(_ input: String) -> [ExprToken] {
        var result: [ExprToken] = []
        let chars = Array(input)
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if ch.isWhitespace { i += 1; continue }

            // Number literal
            if ch.isNumber || (ch == "." && i + 1 < chars.count && chars[i + 1].isNumber) {
                var s = ""
                while i < chars.count && (chars[i].isNumber || chars[i] == ".") {
                    s.append(chars[i])
                    i += 1
                }
                if i < chars.count && (chars[i] == "e" || chars[i] == "E") {
                    // Distinguish scientific notation from Euler constant 'e'
                    let nextIdx = i + 1
                    if nextIdx < chars.count && (chars[nextIdx].isNumber || ((chars[nextIdx] == "+" || chars[nextIdx] == "-") && nextIdx + 1 < chars.count && chars[nextIdx + 1].isNumber)) {
                        s.append("e")
                        i += 1
                        if chars[i] == "+" || chars[i] == "-" {
                            s.append(chars[i])
                            i += 1
                        }
                        while i < chars.count && chars[i].isNumber {
                            s.append(chars[i])
                            i += 1
                        }
                    }
                }
                result.append(.number(s))
                continue
            }

            // Single-char symbols
            switch ch {
            case "+": result.append(.binaryOp("+")); i += 1; continue
            case "-", "−": result.append(.binaryOp("−")); i += 1; continue
            case "*", "×": result.append(.binaryOp("×")); i += 1; continue
            case "/", "÷": result.append(.binaryOp("÷")); i += 1; continue
            case "^": result.append(.binaryOp("^")); i += 1; continue
            case "!": result.append(.postfixOp("!")); i += 1; continue
            case "%": result.append(.postfixOp("%")); i += 1; continue
            case "²": result.append(.postfixOp("²")); i += 1; continue
            case "³": result.append(.postfixOp("³")); i += 1; continue
            case "(": result.append(.leftParen); i += 1; continue
            case ")": result.append(.rightParen); i += 1; continue
            case ",": result.append(.comma); i += 1; continue
            case "π": result.append(.constant("π")); i += 1; continue
            case "φ": result.append(.constant("φ")); i += 1; continue
            case "√":
                if i + 1 < chars.count && chars[i + 1] == "(" {
                    result.append(.function("√")); i += 2; continue
                } else {
                    result.append(.function("√")); i += 1; continue
                }
            case "∛":
                if i + 1 < chars.count && chars[i + 1] == "(" {
                    result.append(.function("∛")); i += 2; continue
                } else {
                    result.append(.function("∛")); i += 1; continue
                }
            default: break
            }

            // Identifiers (functions, constants, variables, word ops)
            if ch.isLetter || ch == "_" {
                var ident = ""
                while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_") {
                    ident.append(chars[i])
                    i += 1
                }
                // A constant before "(" multiplies ("2pi(1 - sqrt(5))"); it is never a function call.
                if i < chars.count && chars[i] == "(" && !["pi", "e", "phi", "i", "ANS", "ans"].contains(ident) {
                    result.append(.function(ident))
                    i += 1 // consume '(' because .function includes '('
                } else {
                    switch ident {
                    case "pi": result.append(.constant("π"))
                    case "e": result.append(.constant("e"))
                    case "phi": result.append(.constant("φ"))
                    case "i": result.append(.constant("i"))
                    case "ANS", "ans": result.append(.constant("ANS"))
                    case "mod": result.append(.binaryOp("mod"))
                    case "nCr": result.append(.binaryOp("nCr"))
                    case "nPr": result.append(.binaryOp("nPr"))
                    case "AND", "and": result.append(.binaryOp("AND"))
                    case "OR", "or": result.append(.binaryOp("OR"))
                    case "XOR", "xor": result.append(.binaryOp("XOR"))
                    default: result.append(.variable(ident))
                    }
                }
                continue
            }

            i += 1
        }
        return result
    }

    public static func evaluate(
        tokens rawTokens: [ExprToken],
        angleMode: AngleMode,
        ans: CalcValue = .zero,
        variables: [String: CalcValue] = [:],
        userFunction: ((String, [CalcValue]) -> CalcValue?)? = nil,
        autoCloseParens: Bool = true
    ) -> CalcValue {
        guard !rawTokens.isEmpty else { return .zero }

        // Insert implicit multiplication tokens where appropriate
        var expanded: [ExprToken] = []
        for tok in rawTokens {
            if let prev = expanded.last, needsImplicitMultiply(prev: prev, next: tok) {
                expanded.append(.binaryOp("×"))
            }
            expanded.append(tok)
        }

        if autoCloseParens {
            var depth = 0
            for tok in expanded {
                switch tok {
                case .leftParen, .function: depth += 1
                case .rightParen: depth -= 1
                default: break
                }
            }
            if depth > 0 {
                expanded.append(contentsOf: Array(repeating: ExprToken.rightParen, count: depth))
            }
        }

        var parser = Parser(
            tokens: expanded,
            angleMode: angleMode,
            ans: ans,
            variables: variables,
            userFunction: userFunction
        )
        let val = parser.parseExpression(minPrec: 0)
        if case .error = val { return val }
        if parser.pos < parser.tokens.count {
            return .error(.syntaxError("Unexpected token '\(parser.tokens[parser.pos])'"))
        }
        return val
    }

    private static func needsImplicitMultiply(prev: ExprToken, next: ExprToken) -> Bool {
        let prevEndsValue: Bool
        switch prev {
        case .number, .constant, .variable, .rightParen, .postfixOp:
            prevEndsValue = true
        default:
            prevEndsValue = false
        }
        let nextStartsValue: Bool
        switch next {
        case .constant, .variable, .function, .leftParen:
            nextStartsValue = true
        case .number:
            if case .rightParen = prev { nextStartsValue = true }
            else if case .constant = prev { nextStartsValue = true }
            else if case .postfixOp = prev { nextStartsValue = true }
            else { nextStartsValue = false }
        default:
            nextStartsValue = false
        }
        return prevEndsValue && nextStartsValue
    }

    private struct Parser {
        let tokens: [ExprToken]
        let angleMode: AngleMode
        let ans: CalcValue
        let variables: [String: CalcValue]
        let userFunction: ((String, [CalcValue]) -> CalcValue?)?
        var pos: Int = 0

        var current: ExprToken? { pos < tokens.count ? tokens[pos] : nil }

        mutating func advance() { pos += 1 }

        mutating func parseExpression(minPrec: Int) -> CalcValue {
            var lhs = parseUnary()
            if lhs.isError { return lhs }

            while let tok = current, case .binaryOp(let op) = tok {
                let (prec, rightAssoc) = precedence(op)
                if prec < minPrec { break }
                advance()
                let nextMinPrec = rightAssoc ? prec : prec + 1
                let rhs = parseExpression(minPrec: nextMinPrec)
                if rhs.isError { return rhs }
                lhs = applyBinary(op, lhs, rhs)
                if lhs.isError { return lhs }
            }
            return lhs
        }

        mutating func parseUnary() -> CalcValue {
            if let tok = current, case .binaryOp(let op) = tok {
                if op == "−" || op == "-" {
                    advance()
                    let val = parseUnary()
                    return MathOperations.negate(val)
                } else if op == "+" {
                    advance()
                    return parseUnary()
                }
            }
            return parsePostfix()
        }

        mutating func parsePostfix() -> CalcValue {
            var val = parsePrimary()
            if val.isError { return val }
            while let tok = current, case .postfixOp(let op) = tok {
                advance()
                switch op {
                case "!": val = MathOperations.factorial(val)
                case "%": val = MathOperations.percent(val)
                case "²": val = MathOperations.square(val)
                case "³": val = MathOperations.cube(val)
                default: break
                }
                if val.isError { return val }
            }
            return val
        }

        mutating func parsePrimary() -> CalcValue {
            guard let tok = current else {
                return .error(.syntaxError("Unexpected end of expression"))
            }
            switch tok {
            case .number(let s):
                advance()
                if s.hasPrefix("0x") || s.hasPrefix("-0x") {
                    if let b = BaseNInteger(s, base: .hex, wordSize: .bits64, isSigned: true) { return .integer(b) }
                } else if s.hasPrefix("0b") || s.hasPrefix("-0b") {
                    if let b = BaseNInteger(s, base: .bin, wordSize: .bits64, isSigned: true) { return .integer(b) }
                } else if s.hasPrefix("0o") || s.hasPrefix("-0o") {
                    if let b = BaseNInteger(s, base: .oct, wordSize: .bits64, isSigned: true) { return .integer(b) }
                }
                guard let val = CalcValue(s) else {
                    return .error(.syntaxError("Invalid number '\(s)'"))
                }
                return val

            case .constant(let name):
                advance()
                if let bound = variables[name] { return bound }
                switch name {
                case "π": return .pi
                case "e": return .e
                case "φ": return .phi
                case "i": return .imaginaryUnit
                case "ANS": return ans
                default: return .error(.undefinedVariable(name))
                }

            case .variable(let name):
                advance()
                if let val = variables[name] { return val }
                return .error(.undefinedVariable(name))

            case .leftParen:
                advance()
                let inner = parseExpression(minPrec: 0)
                if inner.isError { return inner }
                guard current == .rightParen else {
                    return .error(.syntaxError("Missing ')'"))
                }
                advance()
                return inner

            case .function(let name):
                advance()
                var args: [CalcValue] = []
                if current != .rightParen {
                    while true {
                        let arg = parseExpression(minPrec: 0)
                        if arg.isError { return arg }
                        args.append(arg)
                        if current == .comma {
                            advance()
                            continue
                        }
                        break
                    }
                }
                guard current == .rightParen else {
                    return .error(.syntaxError("Missing ')' after \(name)"))
                }
                advance()
                return applyFunction(name, args)

            default:
                return .error(.syntaxError("Unexpected '\(tok)'"))
            }
        }

        private func precedence(_ op: String) -> (Int, Bool) {
            switch op {
            case "+", "−": return (10, false)
            case "×", "÷", "mod", "nCr", "nPr": return (20, false)
            case "^", "ʸ√": return (30, true)
            default: return (10, false)
            }
        }

        private func applyBinary(_ op: String, _ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
            switch op {
            case "+": return MathOperations.add(lhs, rhs)
            case "−": return MathOperations.subtract(lhs, rhs)
            case "×": return MathOperations.multiply(lhs, rhs)
            case "÷": return MathOperations.divide(lhs, rhs)
            case "^": return MathOperations.power(lhs, rhs)
            case "ʸ√": return MathOperations.nthRoot(rhs, n: lhs)
            case "mod": return MathOperations.modulo(lhs, rhs)
            case "nCr": return MathOperations.combinations(lhs, rhs)
            case "nPr": return MathOperations.permutations(lhs, rhs)
            case "AND": return MathOperations.bitwiseAnd(lhs, rhs)
            case "OR": return MathOperations.bitwiseOr(lhs, rhs)
            case "XOR": return MathOperations.bitwiseXor(lhs, rhs)
            default: return .error(.syntaxError("Unknown operator '\(op)'"))
            }
        }

        private func applyFunction(_ name: String, _ args: [CalcValue]) -> CalcValue {
            if let userFn = userFunction, let result = userFn(name, args) {
                return result
            }
            guard let x = args.first else {
                return .error(.syntaxError("\(name) requires an argument"))
            }
            switch name {
            case "sin": return MathOperations.sin(x, angleMode: angleMode)
            case "cos": return MathOperations.cos(x, angleMode: angleMode)
            case "tan": return MathOperations.tan(x, angleMode: angleMode)
            case "asin", "sin⁻¹": return MathOperations.asin(x, angleMode: angleMode)
            case "acos", "cos⁻¹": return MathOperations.acos(x, angleMode: angleMode)
            case "atan", "tan⁻¹": return MathOperations.atan(x, angleMode: angleMode)
            case "sinh": return MathOperations.sinh(x)
            case "cosh": return MathOperations.cosh(x)
            case "tanh": return MathOperations.tanh(x)
            case "asinh", "sinh⁻¹": return MathOperations.asinh(x)
            case "acosh", "cosh⁻¹": return MathOperations.acosh(x)
            case "atanh", "tanh⁻¹": return MathOperations.atanh(x)
            case "ln": return MathOperations.ln(x)
            case "log", "log10": return MathOperations.log10(x)
            case "log2": return MathOperations.log2(x)
            case "exp": return MathOperations.exp(x)
            case "√", "sqrt": return MathOperations.sqrt(x)
            case "∛", "cbrt": return MathOperations.cbrt(x)
            case "abs": return MathOperations.abs(x)
            case "fact": return MathOperations.factorial(x)
            case "conj": return MathOperations.conjugate(x)
            case "re": return MathOperations.realPart(x)
            case "im": return MathOperations.imagPart(x)
            case "arg": return MathOperations.argument(x, angleMode: angleMode)
            case "NOT", "not": return MathOperations.bitwiseNot(x)
            case "nCr":
                guard args.count == 2 else { return .error(.syntaxError("nCr requires 2 arguments")) }
                return MathOperations.combinations(args[0], args[1])
            case "logb":
                guard args.count == 2 else { return .error(.syntaxError("logb requires 2 arguments: logb(base, x)")) }
                return MathOperations.logBase(args[1], base: args[0])
            case "nPr":
                guard args.count == 2 else { return .error(.syntaxError("nPr requires 2 arguments")) }
                return MathOperations.permutations(args[0], args[1])
            case "gcd", "gcm":
                guard args.count == 2 else { return .error(.syntaxError("gcd requires 2 arguments")) }
                return MathOperations.gcd(args[0], args[1])
            case "lcm", "lcd":
                guard args.count == 2 else { return .error(.syntaxError("lcm requires 2 arguments")) }
                return MathOperations.lcm(args[0], args[1])
            case "hypot", "hyp":
                guard args.count == 2 else { return .error(.syntaxError("hypot requires 2 arguments")) }
                return MathOperations.hypot(args[0], args[1])
            case "chg", "pchg":
                guard args.count == 2 else { return .error(.syntaxError("chg requires 2 arguments")) }
                return MathOperations.percentChange(args[0], args[1])
            case "fib": return MathOperations.fibonacci(x)
            case "nextp", "nextprime": return MathOperations.nextPrime(x)
            case "floor": return MathOperations.floor(x)
            case "ceil": return MathOperations.ceil(x)
            case "fp", "frac": return MathOperations.fracPart(x)
            case "ip", "trunc": return MathOperations.intPart(x)
            case "rnd", "round": return MathOperations.round(x)
            default:
                return .error(.syntaxError("Unknown function '\(name)'"))
            }
        }
    }
}

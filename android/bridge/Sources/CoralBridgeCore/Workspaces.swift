import CoralEngine
import CoralMath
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

// Workspaces (UNIT, STAT, MAT, …) talk to the engine through two JSON shapes, so JNI stays a
// handful of functions: a Query reads data without changing anything, a Command changes the
// engine through perform (so it's undoable) and returns the display state.

public enum BridgeQuery: Decodable {
    /// The unit catalog, physical constants and X as a plain decimal, for the UNIT screen.
    case units
    /// A quick conversion preview: the formatted result, or null if the units don't match.
    case convert(value: String, from: String, to: String)
    /** STAT "Data & Fit": lists as typed (comma, space or newline separated) and a regression model. */
    case stats(xs: String, ys: String, model: String)
    /** STAT "Distributions": kind 0 normal (x, μ, σ), 1 binomial (k, n, p), 2 Poisson (k, λ). */
    case distribution(kind: Int, x: String, p1: String, p2: String)
    /** MAT: an operation (det, inv, rref, transpose, norm, trace, add, sub, mul, solve, dot, cross) on cell text. */
    case matrix(op: String, a: [[String]], b: [[String]])
    /** FIN TVM: solve one field (n, iy, pv, pmt, fv) from the others as typed. */
    case tvm(unknown: TVMSolver.Unknown, n: String, iy: String, pv: String, pmt: String, fv: String, periodsPerYear: Int, begin: Bool)
    /** POLY roots, formatted, or the error message. */
    case polynomial(degree: Int, a: String, b: String, c: String, d: String)
    /** POLY → GRAPH: the polynomial as a graph expression, or null if a coefficient is invalid. */
    case polynomialGraph(degree: Int, a: String, b: String, c: String, d: String)
    /** GRAPH: samples + 1 values of each expression over [xMin, xMax] (null where undefined), in one call per redraw. */
    case plot(expressions: [String], xMin: Double, xMax: Double, samples: Int)
    /** GRAPH trace: f(x) at one point, null where undefined. */
    case evaluate(expression: String, x: Double)
    /** GRAPH numerical solver tab: roots, integral or derivative. */
    case graphSolve(op: GraphMath.SolverOperation, expression: String, a: String, b: String, x0: String)
    /** GRAPH numerical solver tab: its plot's window, framing a, b and x₀ (or [xMin, xMax], the visible range). */
    case solverWindow(expression: String, a: String, b: String, x0: String, xMin: Double, xMax: Double, roots: [Double]?)
    /** GRAPH numerical solver tab: a visible-range edge as a and b field text. */
    case rangeText(x: Double)
    /** PROG: saved formulas and keystroke programs. */
    case programs
    /** PROG: a formula drafted from a description (template, or the starter formula). */
    case formulaTemplate(description: String)
    /** PROG: formulas and programs as a CoralBackup file, the format iOS shares. */
    case backupExport
    /** AI: answer a plain-English question with the shared NaturalLanguageSolver. */
    case solve(prompt: String)
    /** Variables & Memory: the current value (what Store saves) and stored variables by name. */
    case variables
    /// The scanner: OCR lines (boxes normalized 0...1, origin bottom left) as calculator syntax.
    case scan(lines: [ScanLine])
    /// The scanner's live result for its (editable) expression; no result when it doesn't evaluate.
    case scanPreview(expression: String)
    /// The scanner: Gemini Nano's transcription (LaTeX) as calculator syntax.
    case scanModel(text: String)
    /// Model prose with stray LaTeX made readable (iOS's LaTeXText.readable), for History's Explain.
    case readable(text: String)
}

public enum BridgeCommand: Decodable {
    case pushConversion(value: String, from: String, to: String)
    case pushConstant(symbol: String)
    /** A STAT result, pushed as iOS does: the Double converted to an exact decimal. */
    case pushNumber(value: Double, exact: Bool?)
    case pushMatrix(op: String, a: [[String]], b: [[String]])
    case pushRoot(degree: Int, a: String, b: String, c: String, d: String, index: Int)
    // PROG (see Programs.swift)
    case runFormula(id: String)
    case runProgram(id: String)
    case saveFormula(name: String, parameters: String, body: String)
    case deleteFormula(id: String)
    case deleteProgram(id: String)
    case startRecording(name: String)
    case finishRecording
    case cancelRecording
    case addTemplate(description: String)
    case importBackup(json: String)
    /** AI: push a question's verified answer (solved again, so the value never crosses JNI as text). */
    case pushAnswer(prompt: String)
    /// The scanner's Push Result to X and Load in ALG.
    case pushExpression(expression: String)
    case loadExpression(expression: String)
    /// The display's clipboard and register actions, as iOS: paste text, pull a stack register (Y, Z, T,
    /// L2…) to X, store a register (or ANS) to a variable, and show a banner (COPIED: Android copies).
    case paste(text: String)
    case pullRegister(label: String)
    case storeRegister(label: String, name: String)
    case flash(text: String)
    /// Settings ▸ Reset to Defaults, as iOS's resetToDefaults: RPN, classic stack, DEG, DEC 64-bit
    /// signed, NORM, exact, separators and SI prefixes. Stack, variables and history are kept.
    case resetSettings
}

extension BridgeSession {
    public func queryJSON(_ json: String) -> String {
        guard let query = try? JSONDecoder().decode(BridgeQuery.self, from: Data(json.utf8)) else {
            return #"{"bridgeError":"unknown query"}"#
        }
        switch query {
        case .units:
            return Self.encode(UnitsReply(engine: engine))
        case .convert(let value, let from, let to):
            return Self.encode(["result": Self.conversion(value, from, to).map { engine.format(.quantity($0)) }])
        case .stats(let xs, let ys, let model):
            return Self.encode(StatsReply(xs: StatsReply.list(xs), ys: StatsReply.list(ys), model: model))
        case .distribution(let kind, let x, let p1, let p2):
            return Self.encode(["rows": StatsReply.distribution(kind, x, p1, p2)])
        case .matrix(let op, let a, let b):
            return Self.encode(["result": Self.matrixResult(op, a, b).map(engine.format)])
        case .tvm(let u, let n, let iy, let pv, let pmt, let fv, let ppy, let begin):
            let answer = TVMSolver.solve(u, n: n, iy: iy, pv: pv, pmt: pmt, fv: fv, periodsPerYear: ppy, begin: begin)
            return Self.encode(["text": answer.text, "status": answer.status])
        case .polynomial(let degree, let a, let b, let c, let d):
            switch PolynomialSolver.roots(degree: degree, a: a, b: b, c: c, d: d) {
            case .success(let roots): return Self.encode(["roots": roots.map(engine.format)])
            case .failure(let error): return Self.encode(["error": error.message])
            }
        case .polynomialGraph(let degree, let a, let b, let c, let d):
            return Self.encode(["expression": PolynomialSolver.graphExpression(degree: degree, a: a, b: b, c: c, d: d)])
        case .plot(let expressions, let xMin, let xMax, let samples):
            let finite = { (v: Double) -> Double? in v.isFinite ? v : nil }
            let n = min(max(samples, 1), 2000)
            return Self.encode(["ys": expressions.map { GraphMath.sample($0, xMin: xMin, xMax: xMax, samples: n).map(finite) }])
        case .evaluate(let expression, let x):
            let y = GraphMath.evaluate(expression, at: x)
            return Self.encode(["y": y.isFinite ? y : nil])
        case .graphSolve(let op, let expression, let a, let b, let x0):
            guard let r = GraphMath.solveWithExact(op, expression: expression, a: a, b: b, x0: x0) else { return #"{"output":null}"# }
            return Self.encode(GraphSolveReply(output: r.output, exactOutput: r.exactOutput,
                                               value: r.value.flatMap { $0.isFinite ? $0 : nil }, roots: r.roots))
        case .solverWindow(let expression, let a, let b, let x0, let xMin, let xMax, let roots):
            let w = GraphMath.solverWindow(expression: expression, a: a, b: b, x0: x0, fallback: (xMin, xMax), roots: roots ?? [])
            return Self.encode(["xMin": w.xMin, "xMax": w.xMax, "yMin": w.yMin, "yMax": w.yMax])
        case .rangeText(let x):
            return Self.encode(["text": GraphMath.rangeText(x)])
        case .programs: return Self.encode(ProgramsReply(engine))
        case .formulaTemplate(let description): return Self.encode(TemplateReply(description))
        case .backupExport:
            let data = (try? CoralBackup(formulas: engine.userFormulas, programs: engine.keystrokePrograms).encoded()) ?? Data()
            return Self.encode(["json": String(decoding: data, as: UTF8.self)])
        case .solve(let prompt): return Self.encode(AnswerReply(prompt, engine: engine))
        case .scan(let lines):
            return Self.encode(["expression": ScannedMath.expression(from: lines.map {
                ScannedMath.Line(text: $0.text, minX: $0.minX, maxX: $0.maxX, minY: $0.minY, maxY: $0.maxY)
            })])
        case .readable(let text):
            return Self.encode(["text": LaTeXText.readable(text)])
        case .scanModel(let text):
            return Self.encode(["expression": ScannedMath.cleanModelOutput(text)])
        case .scanPreview(let expression):
            return Self.encode(["result": scannedValue(expression).map(engine.format)])
        case .variables:
            struct Item: Encodable { let name, value: String }
            struct Reply: Encodable { let current: String; let items: [Item] }
            return Self.encode(Reply(current: engine.format(engine.currentValue),
                                     items: engine.variables.keys.sorted().map { Item(name: $0, value: engine.format(engine.variables[$0]!)) }))
        }
    }

    /// Runs a command; false if it doesn't decode as one (the caller then tries a CalcAction).
    mutating func performCommand(_ json: String) -> Bool {
        guard let command = try? JSONDecoder().decode(BridgeCommand.self, from: Data(json.utf8)) else { return false }
        switch command {
        case .pushConversion(let value, let from, let to):
            if let q = Self.conversion(value, from, to) { perform(.pushValue(.quantity(q))) }
        case .pushConstant(let symbol):
            if let c = UnitCatalog.physicalConstants.first(where: { $0.symbol == symbol }) {
                perform(.pushValue(.quantity(c.quantity)))
            }
        case .pushNumber(let value, let exact):
            if value.isFinite { perform(.pushValue(.real(GraphMath.pushValue(value, exact: exact ?? false)))) }
        case .pushMatrix(let op, let a, let b):
            if let v = Self.matrixResult(op, a, b) { perform(.pushValue(v)) }
        case .pushRoot(let degree, let a, let b, let c, let d, let index):
            if case .success(let roots) = PolynomialSolver.roots(degree: degree, a: a, b: b, c: c, d: d),
               roots.indices.contains(index) {
                perform(.pushValue(roots[index]))
            }
        case .runFormula(let id): runFormula(id)
        case .runProgram(let id): runProgram(id)
        case .saveFormula(let name, let parameters, let body): saveFormula(name, parameters, body)
        case .deleteFormula(let id): engine.userFormulas.removeAll { $0.id.uuidString == id }
        case .deleteProgram(let id): engine.keystrokePrograms.removeAll { $0.id.uuidString == id }
        case .startRecording(let name): macro.start(name: name, existingProgramCount: engine.keystrokePrograms.count)
        case .finishRecording: finishRecording()
        case .cancelRecording:
            macro.cancel()
            message = "REC CANCELLED"
        case .addTemplate(let description): addTemplate(description)
        case .importBackup(let json): importBackup(json)
        case .pushAnswer(let prompt):
            let q = prompt.trimmed()
            if let v = NaturalLanguageSolver.solve(q, engine: engine)?.verifiedValue { perform(.pushValue(v)) }
        case .pushExpression(let expression):
            if let v = scannedValue(expression) { perform(.pushValue(v)) }
        case .paste(let text):
            if text.trimmed().isEmpty { message = "CLIPBOARD EMPTY" }
            else if let v = engine.valueFromPaste(text) { perform(.pushValue(v)); message = "PASTED" }
            else { message = "INVALID PASTE" }
        case .pullRegister(let label):
            if let v = register(label) { perform(.pushValue(v)); message = "PULLED \(label) → X" }
        case .storeRegister(let label, let name):
            if let v = register(label) { engine.variables[name] = v; message = "STORED → \(name)" }
        case .flash(let text): message = text
        case .resetSettings:
            engine.switchMode(to: .rpn)
            engine.rpn.mode = .classic4
            engine.angleMode = .deg
            engine.numberBase = .dec
            engine.wordSize = .bits64
            engine.isSignedBaseN = true
            engine.displayFormat = .normal
            engine.preferExact = true
            engine.useThousandsSeparator = true
            engine.useSIPrefixes = true
            message = "DEFAULTS RESTORED"
        case .loadExpression(let expression):
            // As iOS's Load in ALG: switch to ALG and type the expression in.
            undoHistory.record(engine)
            engine.switchMode(to: .algebraic)
            engine.algebraic.clear()
            for token in AlgebraicEvaluator.tokenize(expression) { engine.algebraic.insertToken(token) }
        }
        return true
    }

    /// A register by its display label (X, Y, Z, T, L1…), or ANS / the current value.
    func register(_ label: String) -> CalcValue? {
        if label == "ANS" { return engine.currentValue }
        return engine.rpn.displayLevelsTopToBottom.first { $0.label == label }?.value
    }

    /// The scanner's expression evaluated as iOS's MathScannerView does; nil when it doesn't.
    func scannedValue(_ expression: String) -> CalcValue? {
        let text = expression.trimmed()
        guard !text.isEmpty else { return nil }
        let v = AlgebraicEvaluator.evaluateString(text, angleMode: engine.angleMode, ans: engine.currentValue, variables: engine.variables)
        if case .error = v { return nil }
        return v
    }

    /// The MAT screen's operations, as MatrixView computes them; nil for a mismatch or singular matrix.
    static func matrixResult(_ op: String, _ a: [[String]], _ b: [[String]]) -> CalcValue? {
        func parse(_ g: [[String]]) -> MatrixValue? {
            MatrixValue(elements: g.map { $0.map { BigDecimal($0.trimmed(newlines: false)) ?? .zero } })
        }
        guard let ma = parse(a) else { return nil }
        let mb = parse(b)
        let real = { (d: BigDecimal?) in d.map { CalcValue.real(ExactReal($0)) } }
        let matrix = { (m: MatrixValue?) in m.map { CalcValue.matrix($0) } }
        switch op {
        case "det": return real(ma.determinant())
        case "inv": return matrix(ma.inverse())
        case "rref": return .matrix(ma.rref())
        case "transpose": return .matrix(ma.transposed())
        case "norm": return .real(ExactReal(ma.norm()))
        case "trace": return real(ma.trace())
        default: break
        }
        guard let mb else { return nil }
        switch op {
        case "add": return matrix(ma + mb)
        case "sub": return matrix(ma - mb)
        case "mul": return matrix(ma * mb)
        case "solve": return matrix(ma.solve(b: mb))
        case "dot": return real(MatrixValue.dot(ma, mb))
        case "cross": return matrix(MatrixValue.cross(ma, mb))
        default: return nil
        }
    }

    static func conversion(_ value: String, _ from: String, _ to: String) -> UnitQuantity? {
        guard let v = BigDecimal(value.trimmed(newlines: false)),
              let f = UnitCatalog.unit(symbol: from), let t = UnitCatalog.unit(symbol: to) else { return nil }
        return UnitQuantity(value: v, unit: f).converted(to: t)
    }
}

struct UnitsReply: Encodable {
    struct Unit: Encodable { var symbol, name, category: String }
    struct Constant: Encodable { var symbol, name, value: String }
    var categories = UnitCategory.allCases.map(\.rawValue)
    var units = UnitCatalog.allUnits.map { Unit(symbol: $0.symbol, name: $0.name, category: $0.category.rawValue) }
    var constants = UnitCatalog.physicalConstants.map { Constant(symbol: $0.symbol, name: $0.name, value: $0.quantity.description) }
    /// X as a plain decimal to start the converter with, as iOS does; empty when X is zero or not a number.
    var x: String

    init(engine: CalculatorEngine) {
        if let d = engine.currentValue.decimalValue, !d.isZero { x = d.description } else { x = "" }
    }
}

/// STAT rows as iOS shows them: label, value formatted %.6g, and the number to push (if any).
struct StatsReply: Encodable {
    struct Row: Encodable {
        var label: String, value: String, push: Double?
        init(_ label: String, _ value: String, push: Double? = nil) {
            self.label = label; self.value = value; self.push = push.flatMap { $0.isFinite ? $0 : nil }
        }
        init(_ label: String, number: Double) { self.init(label, StatsReply.fmt(number), push: number) }
    }
    var models = RegressionKind.allCases.map(\.rawValue)
    var summary: [Row]?
    var regression: [Row]?

    init(xs: [Double], ys: [Double], model: String) {
        let f = Self.fmt
        if let s = StatisticsEngine.oneVar(xs) {
            summary = [
                Row("n", "\(s.count)"),
                Row("Mean (x̄)", number: s.mean),
                Row("Sample σ (sₓ)", number: s.sampleStdDev),
                Row("Pop σ (σₓ)", number: s.populationStdDev),
                Row("Min / Median / Max", "\(f(s.min)) / \(f(s.median)) / \(f(s.max))"),
                Row("Q1 / Q3 / IQR", "\(f(s.q1)) / \(f(s.q3)) / \(f(s.iqr))"),
            ]
        }
        if let kind = RegressionKind(rawValue: model), let r = StatisticsEngine.regression(kind, xs: xs, ys: ys) {
            regression = [Row("Equation", r.equation), Row("R²", number: r.rSquared)]
        }
    }

    static func fmt(_ d: Double) -> String { cFormat("%.6g", d) }

    static func list(_ s: String) -> [Double] {
        s.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\n" }).compactMap { Double($0.trimmed(newlines: false)) }
    }

    static func distribution(_ kind: Int, _ x: String, _ p1: String, _ p2: String) -> [Row]? {
        switch kind {
        case 0:
            guard let x = Double(x), let mu = Double(p1), let sig = Double(p2), sig > 0 else { return nil }
            let cdf = StatisticsEngine.normalCDF(x: x, mean: mu, stdDev: sig)
            return [Row("PDF f(x)", number: StatisticsEngine.normalPDF(x: x, mean: mu, stdDev: sig)),
                    Row("CDF P(X ≤ x)", number: cdf), Row("Upper Tail P(X > x)", number: 1 - cdf)]
        case 1:
            guard let k = Int(x), let n = Int(p1), let p = Double(p2) else { return nil }
            return [Row("PMF P(X = k)", number: StatisticsEngine.binomialPMF(k: k, n: n, p: p)),
                    Row("CDF P(X ≤ k)", number: StatisticsEngine.binomialCDF(k: k, n: n, p: p))]
        case 2:
            guard let k = Int(x), let lam = Double(p1), lam > 0 else { return nil }
            return [Row("PMF P(X = k)", number: StatisticsEngine.poissonPMF(k: k, lambda: lam)),
                    Row("CDF P(X ≤ k)", number: StatisticsEngine.poissonCDF(k: k, lambda: lam))]
        default:
            return nil
        }
    }
}

struct GraphSolveReply: Encodable { var output: String; var exactOutput: String?; var value: Double?; var roots: [Double] }

/// The AI screen's card for one question, as iOS's CoralAIService builds it (without Apple Intelligence).
struct AnswerReply: Encodable {
    var prompt: String
    var expression: String?
    var result: String?
    var rpnSteps: [String]
    var explanation: String
    var canPush: Bool

    init(_ prompt: String, engine: CalculatorEngine) {
        let q = prompt.trimmed()
        self.prompt = q
        guard !q.isEmpty else { rpnSteps = []; explanation = NaturalLanguageSolver.emptyQuestion; canPush = false; return }
        guard let a = NaturalLanguageSolver.solve(q, engine: engine) else {
            rpnSteps = []; explanation = NaturalLanguageSolver.notUnderstood; canPush = false; return
        }
        self.prompt = a.prompt
        expression = a.expression
        result = a.formattedResult
        rpnSteps = a.rpnSteps
        explanation = a.explanation
        canPush = a.verifiedValue != nil
    }
}

/// One OCR line from the Android scanner (ML Kit), in ScannedMath's coordinates.
public struct ScanLine: Codable, Sendable {
    public var text: String
    public var minX, maxX, minY, maxY: Double
}

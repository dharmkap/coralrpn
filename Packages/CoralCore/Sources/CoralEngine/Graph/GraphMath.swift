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

/// The GRAPH workspace's math, shared by the iOS and Android apps: f(x) as a Double (radians, as
/// the graph always uses), samples for plotting, and the numerical solver tab's results.
public enum GraphMath {
    /// f(x) for an expression already tokenized; NaN where it's undefined.
    public static func evaluate(_ tokens: [ExprToken], at x: Double) -> Double {
        let vars: [String: CalcValue] = ["x": CalcValue(BigDecimal(x))]
        let res = AlgebraicEvaluator.evaluate(tokens: tokens, angleMode: .rad, variables: vars)
        return res.decimalValue?.doubleValue ?? .nan
    }

    public static func evaluate(_ expression: String, at x: Double) -> Double {
        evaluate(AlgebraicEvaluator.tokenize(expression), at: x)
    }

    /// `samples + 1` evenly spaced values of f over [xMin, xMax].
    public static func sample(_ expression: String, xMin: Double, xMax: Double, samples: Int) -> [Double] {
        let tokens = AlgebraicEvaluator.tokenize(expression)
        let n = max(samples, 1)
        return (0...n).map { evaluate(tokens, at: xMin + (xMax - xMin) * Double($0) / Double(n)) }
    }

    public enum SolverOperation: String, Sendable, Codable { case roots, integral, derivative }

    /// The solver tab's output text, the value Push sends, and every root found (for marking on the plot);
    /// nil when the inputs don't parse (the button then does nothing).
    public static func solve(_ op: SolverOperation, expression: String, a aText: String, b bText: String, x0 x0Text: String)
        -> (output: String, value: Double?, roots: [Double])? {
        solveWithExact(op, expression: expression, a: aText, b: bText, x0: x0Text).map { ($0.output, $0.value, $0.roots) }
    }

    /// `solve`, plus the output with each result in its exact form (π/2, √2, 1/3) where `ExactReal.recognize`
    /// finds one: nil when none has a form other than its decimal, so there's nothing to switch to.
    public static func solveWithExact(_ op: SolverOperation, expression: String, a aText: String, b bText: String, x0 x0Text: String)
        -> (output: String, exactOutput: String?, value: Double?, roots: [Double])? {
        guard let r = solveDecimal(op, expression: expression, a: aText, b: bText, x0: x0Text) else { return nil }
        let values = op == .roots ? r.roots : r.value.map { [$0] } ?? []
        let exact = values.map { ExactReal.recognize($0) }
        guard exact.contains(where: { $0?.hasExactSymbolicForm == true }) else { return (r.output, nil, r.value, r.roots) }
        let lines = r.output.split(separator: "\n").map(String.init)
        let exactLines = zip(lines, exact).map { line, e -> String in
            guard let e, let eq = line.lastIndex(of: "=") else { return line }  // stdlib only: Android lacks range(of:)
            return line[...eq] + " " + e.description
        }
        return (r.output, exactLines.joined(separator: "\n"), r.value, r.roots)
    }

    /// The value Push sends: in exact mode the recognized exact form (pushes π/2 rather than 1.5707963…).
    public static func pushValue(_ v: Double, exact: Bool) -> ExactReal {
        (exact ? ExactReal.recognize(v) : nil) ?? ExactReal(BigDecimal(v))
    }

    private static func solveDecimal(_ op: SolverOperation, expression: String, a aText: String, b bText: String, x0 x0Text: String)
        -> (output: String, value: Double?, roots: [Double])? {
        let tokens = AlgebraicEvaluator.tokenize(expression)
        let f = { (x: Double) in evaluate(tokens, at: x) }
        switch op {
        case .roots:
            guard let a = Double(aText), let b = Double(bText), a < b else { return nil }
            let roots = NumericalCalculus.findRoots(f, in: a...b)
            if roots.isEmpty { return ("No roots found in [\(a), \(b)]", nil, []) }
            return (roots.map { cFormat("x = %.8g", $0) }.joined(separator: "\n"), roots.first, roots)
        case .integral:
            guard let a = Double(aText), let b = Double(bText) else { return nil }
            let v = NumericalCalculus.integrate(f, from: a, to: b)
            return (cFormat("∫ f(x) dx = %.10g", v), v, [])
        case .derivative:
            guard let x0 = Double(x0Text) else { return nil }
            let v = NumericalCalculus.derivative(f, at: x0)
            return (cFormat("f'(\(x0)) = %.10g", v), v, [])
        }
    }

    /// The solver tab's plot window: a, b and x₀ (whichever parse) with a 10% margin, or `fallback` when none do;
    /// y from the middle 96% of the curve's values, so an asymptote doesn't flatten it, always including y = 0.
    /// With `roots` (the last Find Roots result) it zooms to them, half their spread (at least 1) either side,
    /// so roots close together aren't drawn on top of each other; never wider than the a-b window.
    public static func solverWindow(expression: String, a: String, b: String, x0: String, fallback: (Double, Double),
                                    roots: [Double] = []) -> (xMin: Double, xMax: Double, yMin: Double, yMax: Double) {
        let xs = [a, b, x0].compactMap { Double($0.filter { !$0.isWhitespace }) }.filter(\.isFinite)
        var lo = xs.min() ?? fallback.0, hi = xs.max() ?? fallback.1
        if hi - lo < 1e-9 { lo -= 1; hi += 1 }
        let padX = (hi - lo) * 0.1
        lo -= padX; hi += padX
        if let first = roots.min(), let last = roots.max() {
            let pad = max((last - first) * 0.5, 1)
            (lo, hi) = (max(first - pad, lo), min(last + pad, hi))
        }
        let ys = sample(expression, xMin: lo, xMax: hi, samples: 200).filter(\.isFinite).sorted()
        var yLo = 0.0, yHi = 0.0
        if !ys.isEmpty {
            yLo = min(ys[Int(Double(ys.count - 1) * 0.02)], 0)
            yHi = max(ys[Int(Double(ys.count - 1) * 0.98)], 0)
        }
        if yHi - yLo < 1e-9 { yLo -= 1; yHi += 1 }
        let padY = (yHi - yLo) * 0.1
        return (lo, hi, yLo - padY, yHi + padY)
    }

    /// A visible-range edge as text for the solver's a and b fields: 4 significant digits, e.g. -8, 2.346.
    public static func rangeText(_ x: Double) -> String {
        let text = cFormat("%.4g", abs(x) < 1e-12 ? 0 : x)
        return text.contains("e") ? "\(x)" : text
    }
}

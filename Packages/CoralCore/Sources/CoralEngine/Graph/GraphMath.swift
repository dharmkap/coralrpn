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

    /// The solver tab's output text and the value Push sends; nil when the inputs don't parse
    /// (the button then does nothing, as on iOS).
    public static func solve(_ op: SolverOperation, expression: String, a aText: String, b bText: String, x0 x0Text: String)
        -> (output: String, value: Double?)? {
        let tokens = AlgebraicEvaluator.tokenize(expression)
        let f = { (x: Double) in evaluate(tokens, at: x) }
        switch op {
        case .roots:
            guard let a = Double(aText), let b = Double(bText), a < b else { return nil }
            let roots = NumericalCalculus.findRoots(f, in: a...b)
            if roots.isEmpty { return ("No roots found in [\(a), \(b)]", nil) }
            return (roots.map { cFormat("x = %.8g", $0) }.joined(separator: "\n"), roots.first)
        case .integral:
            guard let a = Double(aText), let b = Double(bText) else { return nil }
            let v = NumericalCalculus.integrate(f, from: a, to: b)
            return (cFormat("∫ f(x) dx = %.10g", v), v)
        case .derivative:
            guard let x0 = Double(x0Text) else { return nil }
            let v = NumericalCalculus.derivative(f, at: x0)
            return (cFormat("f'(\(x0)) = %.10g", v), v)
        }
    }
}

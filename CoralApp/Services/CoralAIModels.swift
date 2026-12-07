#if canImport(FoundationModels)
import Foundation
import FoundationModels
import CoralMath
import CoralEngine

/// Structured output and tools for Apple's on-device model. The model translates and explains;
/// every number it reports comes from CoralCore, either through `CoralCalculateTool` or by Coral
/// re-evaluating the final expression before showing it.

@available(iOS 26.0, *)
@Generable(description: "An answer to a calculator question")
struct SolverAnswer {
    @Guide(description: "One Coral expression for the whole calculation, using only numbers from the question, never results returned by calculate, so the user can check the method. Use +, -, *, /, ^, sqrt(), sin(), cos(), tan(), ln(), log(), gcd(a,b), lcm(a,b), hypot(a,b), fib(n), pi, e. Empty if the question has no numeric answer.")
    var expression: String

    @Guide(description: "RPN keystrokes for the final expression, e.g. 48, ENTER, 18, GCD. Empty if none.", .maximumCount(24))
    var rpnKeys: [String]

    @Guide(description: "One to three short sentences explaining the steps.")
    var explanation: String
}

@available(iOS 26.0, *)
@Generable(description: "A reusable calculator formula")
struct GeneratedFormula {
    @Guide(description: "Short camelCase identifier, e.g. cylinderVolume")
    var name: String

    @Guide(description: "Parameter names used in the body, e.g. r, h", .count(1...6))
    var parameters: [String]

    @Guide(description: "Math expression using only the parameters, numbers, +, -, *, /, ^, sqrt(), sin(), cos(), pi, e")
    var body: String

    @Guide(description: "One concise sentence describing the formula")
    var summary: String
}

/// Lets the model compute intermediate steps exactly ("payment on 400k at 6%, then total interest").
@available(iOS 26.0, *)
struct CoralCalculateTool: Tool {
    let name = "calculate"
    let description = "Evaluates a math expression exactly with Coral's engine and returns the result. Use it for every number; never do arithmetic yourself."

    /// Snapshot of the user's engine: angle mode, variables, and Ans carry into the model's calculations.
    let engine: CalculatorEngine

    init(engine: CalculatorEngine) {
        var plain = engine
        plain.useThousandsSeparator = false // "2,398.2" copied into an expression is a syntax error
        self.engine = plain
    }

    @Generable
    struct Arguments {
        @Guide(description: "A Coral expression, e.g. 400000*(0.06/12)/(1-(1+0.06/12)^-360)")
        var expression: String
    }

    func call(arguments: Arguments) async throws -> String {
        Self.evaluate(arguments.expression, engine: engine)
    }

    static func evaluate(_ expression: String, engine: CalculatorEngine) -> String {
        let value = AlgebraicEvaluator.evaluateString(expression, angleMode: engine.angleMode,
                                                      ans: engine.currentValue, variables: engine.variables)
        if case .error(let e) = value { return "Error: \(e)" }
        return engine.format(value)
    }
}
#endif

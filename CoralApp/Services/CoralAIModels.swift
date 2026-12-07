#if canImport(FoundationModels)
import Foundation
import FoundationModels

/// Structured output for Apple's on-device model, used to draft formulas (checked by
/// CoralAIService.isEvaluable before they're offered).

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

#endif

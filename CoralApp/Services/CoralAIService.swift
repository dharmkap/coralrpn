import Foundation
import CoralMath
import CoralEngine
#if canImport(FoundationModels)
import FoundationModels
#endif

struct AIQueryResponse: Identifiable {
    let id = UUID()
    let prompt: String
    let expression: String?
    let verifiedValue: CalcValue?
    let formattedResult: String?
    let rpnSteps: [String]
    let explanation: String
    let usedAppleIntelligence: Bool
}

struct AIGeneratedProgram {
    let name: String
    let parameters: [String]
    let formulaBody: String
    let rpnSteps: [KeystrokeStep]
    let summary: String
    let usedAppleIntelligence: Bool
    /// True for the generic fallback (nothing matched, no usable AI result): not a real answer to the prompt.
    var isStarterTemplate: Bool = false
}

@MainActor
final class CoralAIService {
    static let shared = CoralAIService()


    // MARK: - 1. Natural-Language Math Solver & RPN Coach

    func solveNaturalLanguage(_ query: String, engine: CalculatorEngine) async -> AIQueryResponse {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AIQueryResponse(
                prompt: query,
                expression: nil,
                verifiedValue: nil,
                formattedResult: nil,
                rpnSteps: [],
                explanation: "Enter a math question, unit conversion, loan calculation, or RPN question.",
                usedAppleIntelligence: false
            )
        }

        // First try deterministic exact parsing (fast, computed by CoralCore)
        if let a = NaturalLanguageSolver.solve(trimmed, engine: engine) {
            return AIQueryResponse(prompt: a.prompt, expression: a.expression, verifiedValue: a.verifiedValue,
                                   formattedResult: a.formattedResult, rpnSteps: a.rpnSteps,
                                   explanation: a.explanation, usedAppleIntelligence: false)
        }

        // Questions are answered only by Coral's own solver. Apple Intelligence was tried here (with
        // CoralCore as a tool for arithmetic) and often chose the wrong method on multi-step questions,
        // which a precision calculator can't present as an answer. It still writes History explanations
        // and drafts formulas, both of which Coral checks.

        return AIQueryResponse(
            prompt: trimmed,
            expression: nil,
            verifiedValue: nil,
            formattedResult: nil,
            rpnSteps: [],
            explanation: "Try phrasing as an expression (e.g. \"3*pi/2 + 4/5\"), a unit conversion (\"convert 100 km to mi\"), a loan (\"monthly payment on 400000 at 6.5% for 30 years\"), or a function (\"gcd of 48 and 18\", \"factorial of 7\").",
            usedAppleIntelligence: false
        )
    }

    // MARK: - 2. Natural-Language Formula & Keystroke Macro Generator

    func generateFormulaOrMacro(from description: String) async -> AIGeneratedProgram {
        if let t = NaturalLanguageSolver.formulaTemplate(for: description) {
            return AIGeneratedProgram(name: t.name, parameters: t.parameters, formulaBody: t.formulaBody,
                                      rpnSteps: t.rpnSteps, summary: t.summary, usedAppleIntelligence: false)
        }

        var rejectedAIBody: String? = nil

        // On-device Apple Intelligence generation when available
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(instructions: "Generate a single mathematical formula for a scientific calculator.")
                let f = try await session.respond(to: description, generating: GeneratedFormula.self).content
                let name = f.name.trimmingCharacters(in: .whitespaces)
                let params = f.parameters.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                let body = Self.normalizeModelMath(f.body)
                let summary = f.summary
                let generated = UserFormula(name: name.isEmpty ? "customFn" : name,
                                            parameters: params.isEmpty ? ["x"] : params,
                                            body: body)
                if Self.isEvaluable(generated) {
                    return AIGeneratedProgram(
                        name: generated.name,
                        parameters: generated.parameters,
                        formulaBody: generated.body,
                        rpnSteps: [],
                        summary: summary,
                        usedAppleIntelligence: true
                    )
                }
                rejectedAIBody = body
            } catch {
                // Fall through to default template
            }
        }
        #endif

        let rejectedNote = rejectedAIBody.map { " (Apple Intelligence suggested `\($0)`, which Coral couldn't evaluate.)" } ?? ""
        return AIGeneratedProgram(
            name: "myFormula",
            parameters: ["x", "y"],
            formulaBody: "sqrt(x^2 + y^2)",
            rpnSteps: [],
            summary: "Starter formula template for \"\(description)\". You can edit the parameters and expression before saving.\(rejectedNote)",
            usedAppleIntelligence: false,
            isStarterTemplate: true
        )
    }

    nonisolated static func isEvaluable(_ formula: UserFormula) -> Bool {
        NaturalLanguageSolver.isEvaluable(formula)
    }

    // MARK: - 4. Step-by-Step Result Explainer (History)

    func explainCalculation(record: CalcHistoryRecord) async -> (explanation: String, usedAppleIntelligence: Bool) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(instructions: """
                Explain the following scientific calculator computation clearly in 2-4 short steps.
                Be accurate, concise, and helpful for an engineering/math student.
                Write plain text with Unicode math (×, ÷, √, π, x², fractions as a/b). Do not use LaTeX.
                """)
                let prompt = "Mode: \(record.mode.rawValue)\nExpression: \(record.expression)\nResult: \(record.formattedResult)"
                let reply = try await session.respond(to: prompt).content
                return (LaTeXText.readable(reply), true)  // the model writes LaTeX anyway at times
            } catch {
                // Fallback below
            }
        }
        #endif

        let modeNote = record.mode == .rpn
            ? "Evaluated in **RPN (Reverse Polish Notation)** mode using the stack registers (Y and X)."
            : "Evaluated in **Algebraic** mode respecting standard operator precedence (parentheses → exponents → multiply/divide → add/subtract)."

        var detail = "\(modeNote)\n\n"
        detail += "• **Input:** `\(record.expression)`\n"
        detail += "• **Result:** `\(record.formattedResult)`\n"

        if record.formattedResult.contains("/") {
            detail += "• **Exact Form:** Coral preserved an exact rational/symbolic fraction. Tap `S↔D` (`EXACT / DEC`) on the display to inspect its decimal approximation."
        } else if record.formattedResult.contains("i") || record.formattedResult.contains("∠") {
            detail += "• **Complex Value:** Tap `R↔P` (or `2nd` + `3`) to toggle between rectangular (`a + bi`) and polar (`r ∠ θ`) forms."
        } else {
            detail += "• **Tip:** Tap this entry in History to recall `\(record.formattedResult)` back onto your active register."
        }
        return (detail, false)
    }

    nonisolated static func normalizeModelMath(_ s: String) -> String {
        NaturalLanguageSolver.normalizeModelMath(s)
    }
}

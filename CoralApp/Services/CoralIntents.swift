import AppIntents
import Foundation
import CoralMath
import CoralEngine

/// Shortcuts & Siri. Phrases can't carry free text, so "Calculate with Coral" makes Siri ask for the expression.

@MainActor
private func loadEngine() -> CalculatorEngine {
    var engine = CalculatorEngine()
    CoralPersistenceController.shared.loadInto(engine: &engine)
    return engine
}

struct CalculateIntent: AppIntent {
    static let title: LocalizedStringResource = "Calculate"
    static let description = IntentDescription("Solves math, unit conversions, and finance questions with Coral's exact engine.")

    @Parameter(title: "Expression or question", requestValueDialog: "What should Coral calculate?")
    var query: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let reply = await CoralAIService.shared.solveNaturalLanguage(query, engine: loadEngine())
        guard let result = reply.formattedResult else {
            return .result(value: "", dialog: IntentDialog(stringLiteral: reply.explanation))
        }
        return .result(value: result, dialog: IntentDialog(stringLiteral: result))
    }
}

struct FormulaEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Formula"
    static let defaultQuery = FormulaQuery()

    let id: UUID
    let name: String
    let signature: String

    init(_ formula: UserFormula) {
        id = formula.id
        name = formula.name
        signature = formula.signature
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(signature)")
    }
}

struct FormulaQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [FormulaEntity] {
        loadEngine().userFormulas.filter { identifiers.contains($0.id) }.map(FormulaEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [FormulaEntity] {
        loadEngine().userFormulas.map(FormulaEntity.init)
    }
}

struct RunFormulaIntent: AppIntent {
    static let title: LocalizedStringResource = "Run Formula"
    static let description = IntentDescription("Runs one of your saved Coral formulas.")

    @Parameter(title: "Formula")
    var formula: FormulaEntity

    @Parameter(title: "Arguments", description: "Comma-separated values, e.g. 3, 4", requestValueDialog: "What values? Separate them with commas.")
    var arguments: String

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        var engine = loadEngine()
        guard let saved = engine.userFormulas.first(where: { $0.id == formula.id }) else {
            return .result(value: "", dialog: "That formula is no longer saved in Coral.")
        }
        let args = arguments.split(separator: ",").map {
            AlgebraicEvaluator.evaluateString($0.trimmingCharacters(in: .whitespaces), angleMode: engine.angleMode)
        }
        guard args.count == saved.parameters.count else {
            return .result(value: "", dialog: IntentDialog(stringLiteral: "\(saved.name) needs \(saved.parameters.count) value\(saved.parameters.count == 1 ? "" : "s"): \(saved.parameters.joined(separator: ", "))."))
        }
        let result = engine.format(engine.runFormula(saved, arguments: args))
        return .result(value: result, dialog: IntentDialog(stringLiteral: "\(saved.name) = \(result)"))
    }
}

struct CoralShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: CalculateIntent(),
                    phrases: ["Calculate with \(.applicationName)", "Ask \(.applicationName)"],
                    shortTitle: "Calculate",
                    systemImageName: "function")
        AppShortcut(intent: RunFormulaIntent(),
                    phrases: ["Run \(\.$formula) in \(.applicationName)", "Run a formula in \(.applicationName)"],
                    shortTitle: "Run Formula",
                    systemImageName: "f.cursive")
    }
}

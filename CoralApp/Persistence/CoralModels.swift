import Foundation
import SwiftData
import CoralMath
import CoralEngine

/// CloudKit-compatible SwiftData models (all properties have defaults, no unique constraints).

@Model
final class PersistedHistoryEntry {
    var entryId: UUID = UUID()
    var timestamp: Date = Date()
    var modeRaw: String = "RPN"
    var expression: String = ""
    var formattedResult: String = ""
    var valueJSON: Data = Data()

    init(record: CalcHistoryRecord) {
        self.entryId = record.id
        self.timestamp = record.timestamp
        self.modeRaw = record.mode.rawValue
        self.expression = record.expression
        self.formattedResult = record.formattedResult
        self.valueJSON = (try? JSONEncoder().encode(record.result)) ?? Data()
    }

    func toRecord() -> CalcHistoryRecord? {
        guard let val = try? JSONDecoder().decode(CalcValue.self, from: valueJSON) else { return nil }
        let mode = InputMode(rawValue: modeRaw) ?? .rpn
        return CalcHistoryRecord(
            id: entryId,
            timestamp: timestamp,
            mode: mode,
            expression: expression,
            result: val,
            formattedResult: formattedResult
        )
    }
}

@Model
final class PersistedVariable {
    var name: String = ""
    var valueJSON: Data = Data()
    var updatedAt: Date = Date()

    init(name: String, value: CalcValue) {
        self.name = name
        self.valueJSON = (try? JSONEncoder().encode(value)) ?? Data()
        self.updatedAt = Date()
    }

    var decodedValue: CalcValue? {
        try? JSONDecoder().decode(CalcValue.self, from: valueJSON)
    }
}

@Model
final class PersistedFormula {
    var formulaId: UUID = UUID()
    var name: String = ""
    var parametersCSV: String = ""
    var body: String = ""
    var updatedAt: Date = Date()

    init(formula: UserFormula) {
        self.formulaId = formula.id
        self.name = formula.name
        self.parametersCSV = formula.parameters.joined(separator: ",")
        self.body = formula.body
        self.updatedAt = formula.updatedAt
    }

    func toFormula() -> UserFormula {
        let params = parametersCSV.split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
        return UserFormula(id: formulaId, name: name, parameters: params, body: body, updatedAt: updatedAt)
    }
}

@Model
final class PersistedKeystrokeProgram {
    var programId: UUID = UUID()
    var name: String = ""
    var stepsJSON: Data = Data()
    var updatedAt: Date = Date()

    init(program: KeystrokeProgram) {
        self.programId = program.id
        self.name = program.name
        self.stepsJSON = (try? JSONEncoder().encode(program.steps)) ?? Data()
        self.updatedAt = program.updatedAt
    }

    func toProgram() -> KeystrokeProgram? {
        guard let steps = try? JSONDecoder().decode([KeystrokeStep].self, from: stepsJSON) else { return nil }
        return KeystrokeProgram(id: programId, name: name, steps: steps, updatedAt: updatedAt)
    }
}

/// Manages SwiftData + CloudKit private database with graceful offline/Simulator fallback.
@MainActor
final class CoralPersistenceController {
    static let shared = CoralPersistenceController()

    let container: ModelContainer
    let isCloudKitActive: Bool

    private init() {
        let schema = Schema([
            PersistedHistoryEntry.self,
            PersistedVariable.self,
            PersistedFormula.self,
            PersistedKeystrokeProgram.self
        ])

        // Try CloudKit-backed private DB first; gracefully fall back to local SwiftData when unsigned/offline
        let cloudConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .automatic)
        if let cloudContainer = try? ModelContainer(for: schema, configurations: [cloudConfig]) {
            self.container = cloudContainer
            self.isCloudKitActive = true
        } else {
            let localConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
            do {
                self.container = try ModelContainer(for: schema, configurations: [localConfig])
            } catch {
                let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
                self.container = try! ModelContainer(for: schema, configurations: [memConfig])
            }
            self.isCloudKitActive = false
        }
    }

    func loadInto(engine: inout CalculatorEngine) {
        let ctx = container.mainContext

        // History
        let histDesc = FetchDescriptor<PersistedHistoryEntry>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        if let rows = try? ctx.fetch(histDesc) {
            engine.recentHistory = rows.prefix(200).compactMap { $0.toRecord() }
        }

        // Variables
        if let varRows = try? ctx.fetch(FetchDescriptor<PersistedVariable>()) {
            var dict: [String: CalcValue] = [:]
            for row in varRows {
                if let val = row.decodedValue { dict[row.name] = val }
            }
            if !dict.isEmpty { engine.variables = dict }
        }

        // Formulas
        if let formulaRows = try? ctx.fetch(FetchDescriptor<PersistedFormula>()), !formulaRows.isEmpty {
            engine.userFormulas = formulaRows.map { $0.toFormula() }
        }

        // Keystroke Programs
        if let progRows = try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>()), !progRows.isEmpty {
            engine.keystrokePrograms = progRows.compactMap { $0.toProgram() }
        }
    }

    func saveHistoryEntry(_ record: CalcHistoryRecord) {
        let ctx = container.mainContext
        ctx.insert(PersistedHistoryEntry(record: record))
        try? ctx.save()
    }

    func saveVariable(name: String, value: CalcValue?) {
        let ctx = container.mainContext
        if let existing = try? ctx.fetch(FetchDescriptor<PersistedVariable>()).first(where: { $0.name == name }) {
            if let value {
                existing.valueJSON = (try? JSONEncoder().encode(value)) ?? Data()
                existing.updatedAt = Date()
            } else {
                ctx.delete(existing)
            }
        } else if let value {
            ctx.insert(PersistedVariable(name: name, value: value))
        }
        try? ctx.save()
    }

    func saveFormulas(_ formulas: [UserFormula]) {
        let ctx = container.mainContext
        if let old = try? ctx.fetch(FetchDescriptor<PersistedFormula>()) {
            for item in old { ctx.delete(item) }
        }
        for f in formulas { ctx.insert(PersistedFormula(formula: f)) }
        try? ctx.save()
    }

    func saveKeystrokePrograms(_ programs: [KeystrokeProgram]) {
        let ctx = container.mainContext
        if let old = try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>()) {
            for item in old { ctx.delete(item) }
        }
        for p in programs { ctx.insert(PersistedKeystrokeProgram(program: p)) }
        try? ctx.save()
    }

    func clearHistory() {
        let ctx = container.mainContext
        if let old = try? ctx.fetch(FetchDescriptor<PersistedHistoryEntry>()) {
            for item in old { ctx.delete(item) }
        }
        try? ctx.save()
    }
}

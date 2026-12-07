import Foundation
import OSLog
import SwiftData
import CoralMath
import CoralEngine

/// SwiftData models (all properties have defaults, no unique constraints, so CloudKit stays possible later).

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

/// Manages the on-device SwiftData store. No CloudKit: the privacy policy promises data never leaves the device.
@MainActor
final class CoralPersistenceController {
    static let shared = CoralPersistenceController()

    let container: ModelContainer
    /// True when the on-disk store failed to open and nothing will survive a relaunch.
    let isInMemoryOnly: Bool

    static let historyLoadLimit = 200
    static let historyStoreLimit = 500

    private let log = Logger(subsystem: "com.coralrpn.calculator", category: "persistence")

    private init() {
        let schema = Schema([
            PersistedHistoryEntry.self,
            PersistedVariable.self,
            PersistedFormula.self,
            PersistedKeystrokeProgram.self
        ])

        let localConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false, cloudKitDatabase: .none)
        do {
            self.container = try ModelContainer(for: schema, configurations: [localConfig])
            self.isInMemoryOnly = false
        } catch {
            Logger(subsystem: "com.coralrpn.calculator", category: "persistence")
                .error("On-disk store failed to open, falling back to memory: \(error.localizedDescription, privacy: .public)")
            let memConfig = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            self.container = try! ModelContainer(for: schema, configurations: [memConfig])
            self.isInMemoryOnly = true
        }
    }

    private func save(_ ctx: ModelContext, _ what: String) {
        do {
            try ctx.save()
        } catch {
            log.error("Saving \(what, privacy: .public) failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func loadInto(engine: inout CalculatorEngine) {
        let ctx = container.mainContext

        // History
        var histDesc = FetchDescriptor<PersistedHistoryEntry>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        histDesc.fetchLimit = Self.historyLoadLimit
        if let rows = try? ctx.fetch(histDesc) {
            engine.recentHistory = rows.compactMap { $0.toRecord() }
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
        Self.pruneHistory(ctx)
        save(ctx, "history entry")
    }

    /// Keeps the store at `limit` rows by deleting the oldest.
    static func pruneHistory(_ ctx: ModelContext, limit: Int = historyStoreLimit) {
        guard let count = try? ctx.fetchCount(FetchDescriptor<PersistedHistoryEntry>()),
              count > limit else { return }
        var oldest = FetchDescriptor<PersistedHistoryEntry>(sortBy: [SortDescriptor(\.timestamp, order: .forward)])
        oldest.fetchLimit = count - limit
        for row in (try? ctx.fetch(oldest)) ?? [] { ctx.delete(row) }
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
        save(ctx, "variable \(name)")
    }

    func saveFormulas(_ formulas: [UserFormula]) {
        let ctx = container.mainContext
        Self.upsertFormulas(formulas, in: ctx)
        save(ctx, "formulas")
        CoralShortcuts.updateAppShortcutParameters() // refresh the formula names Siri offers
    }

    func saveKeystrokePrograms(_ programs: [KeystrokeProgram]) {
        let ctx = container.mainContext
        Self.upsertPrograms(programs, in: ctx)
        save(ctx, "keystroke programs")
    }

    // Update rows in place by id instead of delete-all + reinsert: with iCloud sync, wholesale
    // replacement on two devices duplicates or wipes data. Extra rows with the same id (two devices
    // inserted the same item) are deleted.

    static func upsertFormulas(_ formulas: [UserFormula], in ctx: ModelContext) {
        var existing: [UUID: PersistedFormula] = [:]
        for row in (try? ctx.fetch(FetchDescriptor<PersistedFormula>())) ?? [] {
            if existing[row.formulaId] == nil { existing[row.formulaId] = row } else { ctx.delete(row) }
        }
        for f in formulas {
            if let row = existing.removeValue(forKey: f.id) {
                let params = f.parameters.joined(separator: ",")
                if row.name != f.name { row.name = f.name }
                if row.parametersCSV != params { row.parametersCSV = params }
                if row.body != f.body { row.body = f.body }
                if row.updatedAt != f.updatedAt { row.updatedAt = f.updatedAt }
            } else {
                ctx.insert(PersistedFormula(formula: f))
            }
        }
        for row in existing.values { ctx.delete(row) }
    }

    static func upsertPrograms(_ programs: [KeystrokeProgram], in ctx: ModelContext) {
        var existing: [UUID: PersistedKeystrokeProgram] = [:]
        for row in (try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>())) ?? [] {
            if existing[row.programId] == nil { existing[row.programId] = row } else { ctx.delete(row) }
        }
        for p in programs {
            if let row = existing.removeValue(forKey: p.id) {
                let steps = (try? JSONEncoder().encode(p.steps)) ?? Data()
                if row.name != p.name { row.name = p.name }
                if row.stepsJSON != steps { row.stepsJSON = steps }
                if row.updatedAt != p.updatedAt { row.updatedAt = p.updatedAt }
            } else {
                ctx.insert(PersistedKeystrokeProgram(program: p))
            }
        }
        for row in existing.values { ctx.delete(row) }
    }

    func clearHistory() {
        let ctx = container.mainContext
        if let old = try? ctx.fetch(FetchDescriptor<PersistedHistoryEntry>()) {
            for item in old { ctx.delete(item) }
        }
        save(ctx, "history clear")
    }
}

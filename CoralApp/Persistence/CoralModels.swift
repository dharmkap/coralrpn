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

/// Manages the SwiftData store: on-device only, unless the user turns on iCloud Sync in Settings
/// (their private CloudKit database; the developer can't read it).
@MainActor
final class CoralPersistenceController {
    static let shared = CoralPersistenceController()

    let container: ModelContainer
    /// True when the on-disk store failed to open and nothing will survive a relaunch.
    let isInMemoryOnly: Bool
    /// True when this launch opened the store with iCloud sync.
    let isCloudSyncActive: Bool

    /// UserDefaults key for the Settings toggle. Read once at launch: a container's sync mode is fixed when it opens.
    static let iCloudSyncKey = "coral.iCloudSync"
    static let cloudKitContainerID = "iCloud.com.coralrpn.calculator"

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

        let log = Logger(subsystem: "com.coralrpn.calculator", category: "persistence")
        func open(_ db: ModelConfiguration.CloudKitDatabase, memory: Bool = false) -> ModelContainer? {
            do {
                return try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: memory, cloudKitDatabase: db)])
            } catch {
                log.error("Store failed to open (memory: \(memory), sync: \(String(describing: db), privacy: .public)): \(error.localizedDescription, privacy: .public)")
                return nil
            }
        }

        // Fallback order: iCloud (if enabled) → local → memory, so a sync problem never costs local data.
        if UserDefaults.standard.bool(forKey: Self.iCloudSyncKey), let synced = open(.private(Self.cloudKitContainerID)) {
            (container, isCloudSyncActive, isInMemoryOnly) = (synced, true, false)
        } else if let local = open(.none) {
            (container, isCloudSyncActive, isInMemoryOnly) = (local, false, false)
        } else {
            (container, isCloudSyncActive, isInMemoryOnly) = (open(.none, memory: true)!, false, true)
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
            for row in varRows.sorted(by: { $0.updatedAt < $1.updatedAt }) { // newest duplicate wins
                if let val = row.decodedValue { dict[row.name] = val }
            }
            if !dict.isEmpty { engine.variables = dict }
        }

        // Formulas
        if let formulaRows = try? ctx.fetch(FetchDescriptor<PersistedFormula>()), !formulaRows.isEmpty {
            engine.userFormulas = Self.newestPerID(formulaRows.map { $0.toFormula() }, id: \.id, date: \.updatedAt)
        }

        // Keystroke Programs
        if let progRows = try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>()), !progRows.isEmpty {
            engine.keystrokePrograms = Self.newestPerID(progRows.compactMap { $0.toProgram() }, id: \.id, date: \.updatedAt)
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
        // Every row with this name (sync can leave duplicates); touching only one would let a cleared variable come back.
        let matches = ((try? ctx.fetch(FetchDescriptor<PersistedVariable>())) ?? []).filter { $0.name == name }
        if !matches.isEmpty {
            for row in matches {
                if let value {
                    row.valueJSON = (try? JSONEncoder().encode(value)) ?? Data()
                    row.updatedAt = Date()
                } else {
                    ctx.delete(row)
                }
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

    // Sync-safe saves. Rows are updated in place by id, never delete-all + reinsert, and saving never
    // deletes: this device's in-memory list may be missing items another device added since launch.
    // Deletes are explicit (deleteFormulas / deletePrograms). Duplicate rows with one id (two devices
    // inserted the same item) are all updated and collapsed on load, not deleted here: two devices
    // each deleting "the other" copy would remove both.

    static func upsertFormulas(_ formulas: [UserFormula], in ctx: ModelContext) {
        let rows = Dictionary(grouping: (try? ctx.fetch(FetchDescriptor<PersistedFormula>())) ?? [], by: \.formulaId)
        for f in formulas {
            guard let matches = rows[f.id] else { ctx.insert(PersistedFormula(formula: f)); continue }
            let params = f.parameters.joined(separator: ",")
            for row in matches {
                if row.name != f.name { row.name = f.name }
                if row.parametersCSV != params { row.parametersCSV = params }
                if row.body != f.body { row.body = f.body }
                if row.updatedAt != f.updatedAt { row.updatedAt = f.updatedAt }
            }
        }
    }

    static func upsertPrograms(_ programs: [KeystrokeProgram], in ctx: ModelContext) {
        let rows = Dictionary(grouping: (try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>())) ?? [], by: \.programId)
        for p in programs {
            guard let matches = rows[p.id] else { ctx.insert(PersistedKeystrokeProgram(program: p)); continue }
            let steps = (try? JSONEncoder().encode(p.steps)) ?? Data()
            for row in matches {
                if row.name != p.name { row.name = p.name }
                if row.stepsJSON != steps { row.stepsJSON = steps }
                if row.updatedAt != p.updatedAt { row.updatedAt = p.updatedAt }
            }
        }
    }

    func deleteFormulas(ids: Set<UUID>) {
        let ctx = container.mainContext
        for row in (try? ctx.fetch(FetchDescriptor<PersistedFormula>())) ?? [] where ids.contains(row.formulaId) { ctx.delete(row) }
        save(ctx, "formula delete")
        CoralShortcuts.updateAppShortcutParameters()
    }

    func deletePrograms(ids: Set<UUID>) {
        let ctx = container.mainContext
        for row in (try? ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>())) ?? [] where ids.contains(row.programId) { ctx.delete(row) }
        save(ctx, "keystroke program delete")
    }

    /// One item per id, newest `updatedAt` wins (collapses duplicate rows created by sync).
    static func newestPerID<T, ID: Hashable>(_ items: [T], id: (T) -> ID, date: (T) -> Date) -> [T] {
        var best: [ID: T] = [:]
        var order: [ID] = []
        for item in items {
            let key = id(item)
            if let cur = best[key] {
                if date(item) > date(cur) { best[key] = item }
            } else {
                best[key] = item
                order.append(key)
            }
        }
        return order.compactMap { best[$0] }
    }

    func clearHistory() {
        let ctx = container.mainContext
        if let old = try? ctx.fetch(FetchDescriptor<PersistedHistoryEntry>()) {
            for item in old { ctx.delete(item) }
        }
        save(ctx, "history clear")
    }
}

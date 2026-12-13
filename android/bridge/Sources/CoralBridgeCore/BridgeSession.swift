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

/// What the LCD needs: every value already formatted by the engine.
public struct DisplayState: Codable, Equatable {
    public struct Level: Codable, Equatable { public let label: String; public let value: String }
    public let mode: String         // "RPN" or "ALG"
    public let angle: String        // "DEG", "RAD" or "GRAD"
    public let stack: [Level]       // top to bottom, X last
    public let entry: String?       // digits being typed into X, if any
    public let expression: String   // algebraic input line
    public let beforeCursor: String // the input line split at the cursor
    public let afterCursor: String
    public let lastExpression: String
    public let ans: String          // shown when the input line is empty
    public let preview: String?     // algebraic live result
    public let error: String?
    public let canUndo: Bool
    public let settings: EngineSettings
    public let base: Int            // 2, 8, 10 or 16 (NumberBase)
    public let wordSize: Int        // 8, 16, 32 or 64 bits
    public let signed: Bool         // base-N integers signed or unsigned
    public struct Recording: Codable, Equatable { public let name: String; public let steps: Int }
    public let recording: Recording? // a live keystroke macro being recorded (PROG), if any
    public let message: String?      // one-shot status from the last call ("SAVED AREA", "Imported 2 items.")
    public let exact: Bool           // the current value has an exact symbolic form (lights iOS's EXACT chip)
}

/// The engine plus undo, driven by JSON. Same rules as the iOS view model's perform().
public struct BridgeSession {
    public internal(set) var engine = CalculatorEngine()
    var undoHistory = UndoHistory()
    var macro = MacroRecorder()
    /// Set by the call that produces it and cleared by the next call.
    var message: String?

    public init() {}

    init(engine: CalculatorEngine) { self.engine = engine }

    public var state: DisplayState {
        DisplayState(
            mode: engine.inputMode.rawValue,
            angle: engine.angleMode.rawValue,
            stack: engine.rpn.displayLevelsTopToBottom.map { .init(label: $0.label, value: engine.format($0.value)) },
            entry: engine.rpn.entryBuffer,
            expression: engine.algebraic.expressionText,
            beforeCursor: engine.algebraic.textAroundCursor.before,
            afterCursor: engine.algebraic.textAroundCursor.after,
            lastExpression: engine.algebraic.lastExpression,
            ans: engine.format(engine.algebraic.ans),
            preview: engine.algebraicLivePreviewText,
            error: engine.lastErrorMessage,
            canUndo: undoHistory.canUndo,
            settings: EngineSettings(engine),
            base: engine.numberBase.rawValue,
            wordSize: engine.wordSize.rawValue,
            signed: engine.isSignedBaseN,
            recording: macro.isRecording ? .init(name: macro.name, steps: macro.steps.count) : nil,
            message: message,
            exact: { if case .real(let v) = engine.currentValue { return v.hasExactSymbolicForm } else { return false } }()
        )
    }

    public mutating func perform(_ action: CalcAction) {
        if !action.isCursorMove { undoHistory.record(engine) }
        macro.record(action)
        _ = engine.perform(action)
    }

    /// Undoes the last change, with iOS's UNDONE banner.
    public mutating func undo() { message = undoHistory.undo(&engine) ? "UNDONE" : nil }

    /// Returns false for a value the engine doesn't know.
    public mutating func setInputMode(_ raw: String) -> Bool {
        guard let mode = InputMode(rawValue: raw) else { return false }
        engine.switchMode(to: mode)   // as iOS: X carries into ALG's ANS, and the result back into X
        return true
    }

    public mutating func setAngleMode(_ raw: String) -> Bool {
        guard let mode = AngleMode(rawValue: raw) else { return false }
        engine.angleMode = mode
        return true
    }

    /// Applies EngineSettings JSON; false (nothing changed) if it doesn't decode or isn't valid.
    public mutating func configure(_ json: String) -> Bool {
        guard let settings = try? JSONDecoder().decode(EngineSettings.self, from: Data(json.utf8)) else { return false }
        return settings.apply(to: &engine)
    }

    // MARK: History

    public struct HistoryItem: Codable, Equatable, Sendable {
        public var id: String
        public var mode: String
        public var expression: String
        public var result: String
    }

    /// Newest first, as the engine keeps it (at most 200).
    public var history: [HistoryItem] {
        engine.recentHistory.map {
            HistoryItem(id: $0.id.uuidString, mode: $0.mode.rawValue, expression: $0.expression, result: $0.formattedResult)
        }
    }

    public var historyJSON: String { Self.encode(history) }

    /// Pushes a past result, as tapping a History row does on iOS; undoable.
    @discardableResult
    public mutating func useHistory(id: String) -> Bool {
        guard let record = engine.recentHistory.first(where: { $0.id.uuidString == id }) else { return false }
        perform(.pushValue(record.result))
        return true
    }

    public mutating func clearHistory() {
        engine.recentHistory.removeAll()
    }

    // MARK: JSON in, JSON out (what JNI passes across)

    /// Keys that aren't CalcActions, keyed by the JSON the keypad sends.
    /// Undoable where iOS takes an undo snapshot first.
    static let extraActions: [String: (undoable: Bool, run: @Sendable (inout CalculatorEngine) -> Void)] = [
        #"{"toggleExactDecimal":{}}"#: (false, { $0.toggleExactDecimal() }),  // S↔D
        #"{"cycleWordSize":{}}"#: (true, { $0.cycleWordSize() }),             // BASE row: 8/16/32/64-bit
        #"{"toggleSignedBaseN":{}}"#: (true, { $0.toggleSignedBaseN() }),     // BASE row: SGN/UNS
    ]

    public mutating func performJSON(_ json: String) -> String {
        message = nil
        if let extra = Self.extraActions[json] {
            if extra.undoable { undoHistory.record(engine) }
            extra.run(&engine)
            // iOS's banners for the BASE row's word size and sign keys.
            if json == #"{"cycleWordSize":{}}"# { message = "\(engine.wordSize.rawValue)-BIT" }
            if json == #"{"toggleSignedBaseN":{}}"# { message = engine.isSignedBaseN ? "SIGNED" : "UNSIGNED" }
            return stateJSON
        }
        if performCommand(json) { return stateJSON }
        guard let action = try? JSONDecoder().decode(CalcAction.self, from: Data(json.utf8)) else {
            return #"{"bridgeError":"unknown action"}"#
        }
        perform(action)
        return stateJSON
    }

    public var stateJSON: String { Self.encode(state) }

    static func encode(_ value: some Encodable) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys  // byte-for-byte comparable across platforms
        let data = (try? encoder.encode(value)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }
}

import CoralEngine
import CoralMath
import Foundation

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
}

/// The engine plus undo, driven by JSON. Same rules as the iOS view model's perform().
public struct BridgeSession {
    public private(set) var engine = CalculatorEngine()
    private var undoHistory = UndoHistory()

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
            settings: EngineSettings(engine)
        )
    }

    public mutating func perform(_ action: CalcAction) {
        if !action.isCursorMove { undoHistory.record(engine) }
        _ = engine.perform(action)
    }

    public mutating func undo() { undoHistory.undo(&engine) }

    /// Returns false for a value the engine doesn't know.
    public mutating func setInputMode(_ raw: String) -> Bool {
        guard let mode = InputMode(rawValue: raw) else { return false }
        engine.inputMode = mode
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

    // MARK: JSON in, JSON out (what JNI passes across)

    /// Keys that aren't CalcActions, keyed by the JSON the keypad sends.
    static let extraActions: [String: @Sendable (inout CalculatorEngine) -> Void] = [
        #"{"toggleExactDecimal":{}}"#: { $0.toggleExactDecimal() },  // S↔D, as on iOS (not undoable there either)
    ]

    public mutating func performJSON(_ json: String) -> String {
        if let extra = Self.extraActions[json] {
            extra(&engine)
            return stateJSON
        }
        guard let action = try? JSONDecoder().decode(CalcAction.self, from: Data(json.utf8)) else {
            return #"{"bridgeError":"unknown action"}"#
        }
        perform(action)
        return stateJSON
    }

    public var stateJSON: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys  // byte-for-byte comparable across platforms
        let data = (try? encoder.encode(state)) ?? Data("{}".utf8)
        return String(decoding: data, as: UTF8.self)
    }
}

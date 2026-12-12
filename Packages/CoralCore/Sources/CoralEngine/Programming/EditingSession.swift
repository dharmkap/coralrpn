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

extension CalcAction {
    /// Cursor moves only reposition the algebraic caret: they are neither undoable steps nor macro keystrokes.
    public var isCursorMove: Bool {
        switch self {
        case .cursorLeft, .cursorRight: return true
        default: return false
        }
    }
}

/// The last `limit` stack/expression states, for the Undo button.
public struct UndoHistory: Sendable {
    public static let limit = 30

    private struct Snapshot: Sendable {
        let rpn: RPNEngine
        let algebraic: AlgebraicEngine
    }
    private var snapshots: [Snapshot] = []

    public init() {}

    public var canUndo: Bool { !snapshots.isEmpty }

    /// Saves the engine's current state; call before applying a change.
    public mutating func record(_ engine: CalculatorEngine) {
        snapshots.append(Snapshot(rpn: engine.rpn, algebraic: engine.algebraic))
        if snapshots.count > Self.limit {
            snapshots.removeFirst(snapshots.count - Self.limit)
        }
    }

    /// Restores the most recent saved state. Returns false when there is nothing to undo.
    @discardableResult
    public mutating func undo(_ engine: inout CalculatorEngine) -> Bool {
        guard let snap = snapshots.popLast() else { return false }
        engine.rpn = snap.rpn
        engine.algebraic = snap.algebraic
        engine.lastErrorMessage = nil
        return true
    }
}

/// Records live keystrokes into a keystroke program.
public struct MacroRecorder: Sendable {
    public private(set) var isRecording = false
    public private(set) var name = ""
    public private(set) var steps: [KeystrokeStep] = []

    public init() {}

    /// Starts a recording; a blank name becomes "Macro N" where N follows the existing programs.
    public mutating func start(name: String, existingProgramCount: Int) {
        let trimmed = name.trimmed()
        self.name = trimmed.isEmpty ? "Macro \(existingProgramCount + 1)" : trimmed
        steps = []
        isRecording = true
    }

    public mutating func record(_ action: CalcAction) {
        guard isRecording, !action.isCursorMove else { return }
        steps.append(.action(action))
    }

    /// Ends the recording. Returns the program (steps plus RTN), or nil if nothing was recorded.
    public mutating func finish() -> KeystrokeProgram? {
        guard isRecording else { return nil }
        let program = steps.isEmpty ? nil : KeystrokeProgram(name: name, steps: steps + [.rtn])
        isRecording = false
        steps = []
        return program
    }

    public mutating func cancel() {
        isRecording = false
        steps = []
    }
}

import Testing
import CoralMath
@testable import CoralEngine

@Suite("Undo history and macro recorder (shared with Android)")
struct EditingSessionTests {
    @Test("Undo restores the stack, clears errors, and keeps at most 30 steps")
    func undo() {
        var engine = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        var history = UndoHistory()
        #expect(!history.canUndo)
        let undidNothing = history.undo(&engine)
        #expect(!undidNothing)

        for d in ["1", "2", "3"] { history.record(engine); _ = engine.perform(.digit(d)) }
        history.record(engine); _ = engine.perform(.enter)
        engine.lastErrorMessage = "Error"
        let undid = history.undo(&engine)
        #expect(undid)
        #expect(engine.lastErrorMessage == nil)
        #expect(engine.format(engine.currentValue) == "123")

        var many = UndoHistory()
        for _ in 0..<40 { many.record(engine) }
        var undone = 0
        while many.undo(&engine) { undone += 1 }
        #expect(undone == UndoHistory.limit)
    }

    @Test("Recorder skips cursor moves, appends RTN, names blank macros, saves nothing when empty")
    func recorder() {
        var rec = MacroRecorder()
        rec.record(.digit("1"))                       // not recording: ignored
        rec.start(name: "  ", existingProgramCount: 2)
        #expect(rec.isRecording && rec.name == "Macro 3")
        rec.record(.digit("2")); rec.record(.cursorLeft); rec.record(.square)
        let prog = rec.finish()
        #expect(prog?.name == "Macro 3")
        #expect(prog?.steps == [.action(.digit("2")), .action(.square), .rtn])
        #expect(!rec.isRecording && rec.steps.isEmpty)

        rec.start(name: "Empty", existingProgramCount: 0)
        let empty = rec.finish()
        #expect(empty == nil)
        rec.start(name: "Cancelled", existingProgramCount: 0)
        rec.record(.digit("9")); rec.cancel()
        let afterCancel = rec.finish()
        #expect(!rec.isRecording && rec.steps.isEmpty && afterCancel == nil)
    }
}

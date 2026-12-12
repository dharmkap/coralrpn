@testable import CoralBridgeCore
import Foundation
import Testing

private func digit(_ d: String) -> String { #"{"digit":{"_0":"\#(d)"}}"# }
private func op(_ name: String) -> String { #"{"\#(name)":{}}"# }

private func run(_ actions: String...) -> (BridgeSession, DisplayState) {
    var s = BridgeSession()
    for a in actions { _ = s.performJSON(a) }
    return (s, s.state)
}

@Test("JSON actions give exact results")
func exactResults() {
    #expect(run(digit("1"), op("enter"), digit("3"), op("divide")).1.stack.last?.value == "1/3")
    #expect(run(digit("2"), op("sqrt")).1.stack.last?.value == "√2")
    #expect(run(digit("4"), digit("5"), op("sin")).1.stack.last?.value == "√2/2")
}

@Test("Errors keep the stack; bad actions are refused")
func errors() {
    let st = run(digit("1"), op("enter"), digit("0"), op("divide")).1
    #expect(st.error == "Division by zero")
    #expect(st.stack.map(\.value).suffix(2) == ["1", "0"])
    var s = BridgeSession()
    let reply = s.performJSON(op("nope"))
    #expect(reply == #"{"bridgeError":"unknown action"}"#)
}

@Test("Undo restores the previous stack")
func undo() {
    var (s, st) = run(digit("2"), op("enter"), digit("3"), op("add"))
    #expect(st.stack.last?.value == "5")
    #expect(st.canUndo)
    s.undo()
    #expect(s.state.stack.suffix(2).map(\.value) == ["2", "3"])
}

@Test("Modes switch and unknown values are refused")
func modes() {
    var s = BridgeSession()
    let alg = s.setInputMode("ALG"), turns = s.setAngleMode("TURNS"), rad = s.setAngleMode("RAD")
    #expect(alg && !turns && rad)
    #expect(s.state.mode == "ALG")
    #expect(s.state.angle == "RAD")
}

@Test("Algebraic mode keeps ANS and the last expression after =")
func algebraic() {
    var s = BridgeSession()
    _ = s.setInputMode("ALG")
    for a in [digit("1"), op("divide"), digit("3"), op("add"), digit("2"), op("divide"), digit("3")] { _ = s.performJSON(a) }
    #expect(s.state.preview == "1")
    _ = s.performJSON(op("cursorLeft"))
    #expect(s.state.afterCursor == "3")
    _ = s.performJSON(op("evaluate"))
    #expect(s.state.expression.isEmpty)
    #expect(s.state.ans == "1")
    #expect(!s.state.lastExpression.isEmpty)
}

@Test("A snapshot restores the stack, settings, ANS, variables and history exactly")
func snapshotRoundTrip() {
    var s = BridgeSession()
    for a in [digit("1"), op("enter"), digit("3"), op("divide"), digit("2"), op("sqrt"),
              #"{"storeVariable":{"_0":"A"}}"#] { _ = s.performJSON(a) }
    _ = s.setAngleMode("RAD")
    _ = s.setInputMode("ALG")
    for a in [digit("2"), op("add"), digit("2"), op("evaluate")] { _ = s.performJSON(a) }
    let json = s.snapshotJSON

    var restored = BridgeSession()
    let ok = restored.restore(snapshotJSON: json)
    #expect(ok)
    #expect(restored.state == s.state.withoutUndo)
    #expect(restored.snapshotJSON == json)
    #expect(restored.engine.variables["A"] != nil)
    #expect(!restored.engine.recentHistory.isEmpty)
}

@Test("Unreadable or newer snapshots are refused and change nothing")
func snapshotRefused() {
    var s = BridgeSession()
    _ = s.performJSON(digit("7"))
    let before = s.state
    let garbage = s.restore(snapshotJSON: "not json")
    var newer = s.snapshotJSON
    newer = newer.replacingOccurrences(of: #""version":1"#, with: #""version":99"#)
    let future = s.restore(snapshotJSON: newer)
    #expect(!garbage && !future)
    #expect(s.state == before)
}

extension DisplayState {
    /// Undo history isn't saved, so a restored session can't undo yet.
    var withoutUndo: DisplayState {
        DisplayState(mode: mode, angle: angle, stack: stack, entry: entry, expression: expression,
                     beforeCursor: beforeCursor, afterCursor: afterCursor, lastExpression: lastExpression,
                     ans: ans, preview: preview, error: error, canUndo: false, settings: settings,
                     base: base, wordSize: wordSize, signed: signed)
    }
}

@Test("Settings change the display format and are refused when invalid")
func settings() {
    var s = BridgeSession()
    _ = s.performJSON(digit("2"))
    _ = s.performJSON(op("sqrt"))
    #expect(s.state.stack.last?.value == "√2")
    var fix = s.state.settings
    fix.format = "FIX"; fix.places = 3; fix.preferExact = false
    let json = String(decoding: try! JSONEncoder().encode(fix), as: UTF8.self)
    let applied = s.configure(json)
    #expect(applied)
    #expect(s.state.stack.last?.value == "1.414")
    var bad = s.state.settings
    bad.places = 40
    let refused = s.configure(String(decoding: try! JSONEncoder().encode(bad), as: UTF8.self))
    let garbage = s.configure("{}")
    #expect(!refused && !garbage)
    #expect(s.state.settings == fix)
}

@Test("S↔D switches between exact and decimal display")
func exactDecimal() {
    var s = BridgeSession()
    _ = s.performJSON(digit("2"))
    _ = s.performJSON(op("sqrt"))
    _ = s.performJSON(op("toggleExactDecimal"))
    #expect(s.state.stack.last?.value != "√2")
    _ = s.performJSON(op("toggleExactDecimal"))
    #expect(s.state.stack.last?.value == "√2")
}

@Test("History lists results newest first; using one pushes it, undoably; clear empties it")
func history() {
    var s = BridgeSession()
    for json in [digit("2"), op("enter"), digit("3"), op("add"), digit("4"), op("enter"), digit("5"), op("multiply")] {
        _ = s.performJSON(json)
    }
    #expect(s.history.map(\.result) == ["20", "5"])
    let five = s.history[1]
    let used = s.useHistory(id: five.id)
    #expect(used)
    #expect(s.state.stack.last?.value == "5")
    s.undo()
    #expect(s.state.stack.last?.value == "20")
    let missing = s.useHistory(id: "nope")
    #expect(!missing)
    s.clearHistory()
    #expect(s.history.isEmpty)
}

@Test("UNIT: catalog, conversion preview, push conversion and constant (undoable)")
func units() {
    var s = BridgeSession()
    let catalog = s.queryJSON(#"{"units":{}}"#)
    #expect(catalog.contains(#""symbol":"km""#) && catalog.contains(#""name":"Speed of light""#))
    #expect(s.queryJSON(#"{"convert":{"value":"1","from":"km","to":"m"}}"#) == #"{"result":"1,000 m"}"#)
    #expect(s.queryJSON(#"{"convert":{"value":"1","from":"km","to":"s"}}"#) == #"{"result":null}"#)
    _ = s.performJSON(#"{"pushConversion":{"value":"2","from":"km","to":"m"}}"#)
    #expect(s.state.stack.last?.value == "2,000 m")
    _ = s.performJSON(#"{"pushConstant":{"symbol":"c"}}"#)
    #expect(s.state.stack.last?.value.contains("299") == true)
    s.undo()
    #expect(s.state.stack.last?.value == "2,000 m")
    #expect(s.queryJSON("{}").contains("bridgeError"))
}

@Test("STAT: summary, regression, distributions, push a result")
func stats() {
    var s = BridgeSession()
    let r = s.queryJSON(#"{"stats":{"xs":"1, 2, 3, 4, 5","ys":"2 4 6 8 10","model":"Linear (a + bx)"}}"#)
    #expect(r.contains(#"{"label":"Mean (x̄)","push":3,"value":"3"}"#))
    #expect(r.contains(#""label":"R²","push":1"#))
    #expect(s.queryJSON(#"{"stats":{"xs":"","ys":"","model":"x"}}"#).contains(#""summary""#) == false)
    let d = s.queryJSON(#"{"distribution":{"kind":0,"x":"0","p1":"0","p2":"1"}}"#)
    #expect(d.contains(#""label":"CDF P(X ≤ x)","push":0.5,"value":"0.5""#))
    #expect(s.queryJSON(#"{"distribution":{"kind":0,"x":"0","p1":"0","p2":"0"}}"#) == #"{"rows":null}"#)
    _ = s.performJSON(#"{"pushNumber":{"value":0.5}}"#)
    #expect(s.state.stack.last?.value == "1/2" || s.state.stack.last?.value == "0.5")
}

@Test("MAT: operations, mismatch, push")
func matrix() {
    var s = BridgeSession()
    let ab = #""a":[["1","2"],["3","4"]],"b":[["5","6"],["7","8"]]"#
    #expect(s.queryJSON(#"{"matrix":{"op":"det",\#(ab)}}"#) == #"{"result":"-2"}"#)
    #expect(s.queryJSON(#"{"matrix":{"op":"trace",\#(ab)}}"#) == #"{"result":"5"}"#)
    #expect(s.queryJSON(#"{"matrix":{"op":"cross",\#(ab)}}"#) == #"{"result":null}"#)
    #expect(s.queryJSON(#"{"matrix":{"op":"det","a":[["1","2"],["2","4"]],"b":[]}}"#) == #"{"result":"0"}"#)
    #expect(s.queryJSON(#"{"matrix":{"op":"inv","a":[["1","2"],["2","4"]],"b":[]}}"#) == #"{"result":null}"#)
    _ = s.performJSON(#"{"pushMatrix":{"op":"det",\#(ab)}}"#)
    #expect(s.state.stack.last?.value == "-2")
}

@Test("BASE: convert, word size and sign show in the state; word size is undoable")
func baseN() {
    var s = BridgeSession()
    _ = s.performJSON(digit("2")); _ = s.performJSON(digit("5")); _ = s.performJSON(digit("5"))
    _ = s.performJSON(#"{"convertBase":{"_0":16}}"#)
    #expect(s.state.base == 16)
    #expect(s.state.stack.last?.value.contains("FF") == true)
    let before = s.state.wordSize
    _ = s.performJSON(op("cycleWordSize"))
    #expect(s.state.wordSize != before)
    s.undo()
    #expect(s.state.wordSize == before)
    let signed = s.state.signed
    _ = s.performJSON(op("toggleSignedBaseN"))
    #expect(s.state.signed != signed)
}

@Test("FIN: TVM solve, polynomial roots, push a root")
func finance() {
    var s = BridgeSession()
    let pmt = s.queryJSON(#"{"tvm":{"unknown":"pmt","n":"360","iy":"6.5","pv":"400000","pmt":"0","fv":"0","periodsPerYear":12,"begin":false}}"#)
    #expect(pmt == #"{"status":"PMT = -2528.27","text":"-2528.27"}"#)
    let bad = s.queryJSON(#"{"tvm":{"unknown":"pmt","n":"0","iy":"6.5","pv":"1","pmt":"0","fv":"0","periodsPerYear":12,"begin":false}}"#)
    #expect(bad == #"{"status":"N must be > 0","text":null}"#)
    #expect(s.queryJSON(#"{"polynomial":{"degree":2,"a":"1","b":"-3","c":"2","d":"0"}}"#) == #"{"roots":["2","1"]}"#)
    #expect(s.queryJSON(#"{"polynomial":{"degree":2,"a":"0","b":"-3","c":"2","d":"0"}}"#).contains("must be non-zero"))
    _ = s.performJSON(#"{"pushRoot":{"degree":2,"a":"1","b":"-3","c":"2","d":"0","index":1}}"#)
    #expect(s.state.stack.last?.value == "1")
}

@Test("GRAPH: plot samples with gaps, trace, solver")
func graph() {
    let s = BridgeSession()
    #expect(s.queryJSON(#"{"plot":{"expressions":["2*x","1/x"],"xMin":-1,"xMax":1,"samples":2}}"#) == #"{"ys":[[-2,0,2],[-1,null,1]]}"#)
    #expect(s.queryJSON(#"{"evaluate":{"expression":"x^2","x":3}}"#) == #"{"y":9}"#)
    #expect(s.queryJSON(#"{"graphSolve":{"op":"roots","expression":"x^2 - 2","a":"0","b":"3","x0":"1"}}"#) .hasPrefix(#"{"output":"x = 1.4142136","value":1.41421356"#))
    #expect(s.queryJSON(#"{"graphSolve":{"op":"roots","expression":"x","a":"3","b":"0","x0":"1"}}"#) == #"{"output":null}"#)
}

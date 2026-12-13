@testable import CoralBridgeCore
import CoralEngine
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
                     base: base, wordSize: wordSize, signed: signed, recording: recording, message: message, exact: exact)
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
    #expect(s.state.stack.last?.value == "5", "\(s.state.stack)")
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

@Test("FIN TVM solve; POLY roots, graph expression, push a root")
func finance() {
    var s = BridgeSession()
    let pmt = s.queryJSON(#"{"tvm":{"unknown":"pmt","n":"360","iy":"6.5","pv":"400000","pmt":"0","fv":"0","periodsPerYear":12,"begin":false}}"#)
    #expect(pmt == #"{"status":"PMT = -2528.27","text":"-2528.27"}"#)
    let bad = s.queryJSON(#"{"tvm":{"unknown":"pmt","n":"0","iy":"6.5","pv":"1","pmt":"0","fv":"0","periodsPerYear":12,"begin":false}}"#)
    #expect(bad == #"{"status":"N must be > 0","text":null}"#)
    #expect(s.queryJSON(#"{"polynomial":{"degree":2,"a":"1","b":"-3","c":"2","d":"0"}}"#) == #"{"roots":["2","1"]}"#)
    #expect(s.queryJSON(#"{"polynomial":{"degree":2,"a":"0","b":"-3","c":"2","d":"0"}}"#).contains("must be non-zero"))
    #expect(s.queryJSON(#"{"polynomialGraph":{"degree":2,"a":"1","b":"-3","c":"2","d":"0"}}"#) == #"{"expression":"x^2 - 3*x + 2"}"#)
    #expect(s.queryJSON(#"{"polynomialGraph":{"degree":2,"a":"0","b":"-3","c":"2","d":"0"}}"#) == #"{"expression":null}"#)
    _ = s.performJSON(#"{"pushRoot":{"degree":2,"a":"1","b":"-3","c":"2","d":"0","index":1}}"#)
    #expect(s.state.stack.last?.value == "1")
}

@Test("GRAPH: plot samples with gaps, trace, solver")
func graph() {
    let s = BridgeSession()
    #expect(s.queryJSON(#"{"plot":{"expressions":["2*x","1/x"],"xMin":-1,"xMax":1,"samples":2}}"#) == #"{"ys":[[-2,0,2],[-1,null,1]]}"#)
    #expect(s.queryJSON(#"{"evaluate":{"expression":"x^2","x":3}}"#) == #"{"y":9}"#)
    #expect(s.queryJSON(#"{"graphSolve":{"op":"roots","expression":"x^2 - 2","a":"0","b":"3","x0":"1"}}"#) .hasPrefix(#"{"exactOutput":"x = √2","output":"x = 1.4142136","roots":[1.41421356"#))
    // Exact push: the stack gets √2 itself, not its decimal.
    var pushed = BridgeSession()
    _ = pushed.performJSON(#"{"pushNumber":{"value":1.4142135623730951,"exact":true}}"#)
    #expect(pushed.state.stack.last?.value == "√2")
    #expect(s.queryJSON(#"{"solverWindow":{"expression":"x","a":"","b":"","x0":"","xMin":-1,"xMax":1}}"#) .hasPrefix(#"{"xMax":1.2,"xMin":-1.2,"yMax":1."#))
    #expect(s.queryJSON(#"{"rangeText":{"x":-8}}"#) == #"{"text":"-8"}"#)
    #expect(s.queryJSON(#"{"solverWindow":{"expression":"x^3 - 6*x^2 + 11*x - 6","a":"-8","b":"8","x0":"1","xMin":-8,"xMax":8,"roots":[3,1,2]}}"#).hasPrefix(#"{"xMax":4,"xMin":0,"#))
    #expect(s.queryJSON(#"{"graphSolve":{"op":"roots","expression":"x","a":"3","b":"0","x0":"1"}}"#) == #"{"output":null}"#)
}

@Test("PROG: run, save, delete, record, templates, backup round trip")
func programs() throws {
    var s = BridgeSession()
    struct Reply: Decodable {
        struct F: Decodable { var id, name, signature: String }
        struct P: Decodable { var id, name, steps: String }
        var formulas: [F]; var programs: [P]
    }
    func list() throws -> Reply { try JSONDecoder().decode(Reply.self, from: Data(s.queryJSON(#"{"programs":{}}"#).utf8)) }

    let hyp = try #require(try list().formulas.first { $0.name == "hyp" })
    #expect(hyp.signature == "hyp(a, b)")
    _ = s.performJSON(#"{"pushNumber":{"value":3}}"#)
    _ = s.performJSON(#"{"pushNumber":{"value":4}}"#)
    _ = s.performJSON(#"{"runFormula":{"id":"\#(hyp.id)"}}"#)
    #expect(s.state.message == "hyp → 5")
    #expect(s.state.stack.last?.value == "5", "\(s.state.stack)")
    s.undo()
    #expect(s.state.stack.last?.value == "4")

    _ = s.performJSON(#"{"saveFormula":{"name":"dbl","parameters":"x","body":"2*x"}}"#)
    #expect(s.state.message == "SAVED DBL")
    let dbl = try #require(try list().formulas.first { $0.name == "dbl" })
    _ = s.performJSON(#"{"deleteFormula":{"id":"\#(dbl.id)"}}"#)
    #expect(try list().formulas.contains { $0.name == "dbl" } == false)
    #expect(s.state.message == nil)

    // Record: keys pressed while recording become a program.
    _ = s.performJSON(#"{"startRecording":{"name":"twice"}}"#)
    #expect(s.state.recording == .init(name: "twice", steps: 0))
    _ = s.performJSON(#"{"pushNumber":{"value":2}}"#)
    _ = s.performJSON(#"{"multiply":{}}"#)
    #expect(s.state.recording?.steps == 2)
    _ = s.performJSON(#"{"finishRecording":{}}"#)
    #expect(s.state.message == "SAVED TWICE" && s.state.recording == nil)
    let twice = try #require(try list().programs.first { $0.name == "twice" })
    #expect(twice.steps.hasSuffix("RTN"))
    _ = s.performJSON(#"{"startRecording":{"name":""}}"#)
    _ = s.performJSON(#"{"finishRecording":{}}"#)
    #expect(s.state.message == "NO STEPS RECORDED")

    // Templates
    #expect(s.queryJSON(#"{"formulaTemplate":{"description":"zzz"}}"#).contains(#""starter":true"#))
    _ = s.performJSON(#"{"addTemplate":{"description":"zzz"}}"#)
    #expect(s.state.message?.hasPrefix("No macro template matches") == true)

    // Backup: export, then import into a fresh session merges only what's new.
    let exported = try JSONDecoder().decode([String: String].self, from: Data(s.queryJSON(#"{"backupExport":{}}"#).utf8))["json"]!
    var fresh = BridgeSession()
    let escaped = String(decoding: try JSONEncoder().encode(exported), as: UTF8.self)
    _ = fresh.performJSON(#"{"importBackup":{"json":\#(escaped)}}"#)
    #expect(fresh.state.message == "Imported 1, skipped 4 already in Coral.")
    _ = fresh.performJSON(#"{"importBackup":{"json":"nope"}}"#)
    #expect(fresh.state.message == "That file isn't a Coral formulas & programs backup.")
}

@Test("AI: answer card, not understood, push")
func aiSolver() {
    var s = BridgeSession()
    let gcd = s.queryJSON(#"{"solve":{"prompt":"GCD of 48 and 18"}}"#)
    #expect(gcd.contains(#""result":"6""#) && gcd.contains(#""canPush":true"#))
    let log = s.queryJSON(#"{"solve":{"prompt":"log base 3 of 81"}}"#)
    #expect(log.contains(#""rpnSteps":["3","ENTER","81","2nd → 9 (logᵧx)"]"#))
    let joke = s.queryJSON(#"{"solve":{"prompt":"tell me a joke"}}"#)
    #expect(joke.contains("Try phrasing as") && joke.contains(#""canPush":false"#))
    #expect(s.queryJSON(#"{"solve":{"prompt":"  "}}"#).contains("Enter a math question"))
    _ = s.performJSON(#"{"pushAnswer":{"prompt":"15% of 240"}}"#)
    #expect(s.state.stack.last?.value == "36")
}

@Test("Variables: list, store, recall, clear")
func variables() {
    var s = BridgeSession()
    #expect(s.queryJSON(#"{"variables":{}}"#) == #"{"current":"0","items":[]}"#)
    _ = s.performJSON(#"{"pushNumber":{"value":9.81}}"#)
    _ = s.performJSON(#"{"storeVariable":{"_0":"g"}}"#)
    _ = s.performJSON(#"{"pushNumber":{"value":2}}"#)
    _ = s.performJSON(#"{"storeVariable":{"_0":"M"}}"#)
    #expect(s.queryJSON(#"{"variables":{}}"#) == #"{"current":"2","items":[{"name":"M","value":"2"},{"name":"g","value":"9.81"}]}"#)
    _ = s.performJSON(#"{"recallVariable":{"_0":"g"}}"#)
    #expect(s.state.stack.last?.value == "9.81")
    _ = s.performJSON(#"{"memoryClear":{"_0":"g"}}"#)
    #expect(!s.queryJSON(#"{"variables":{}}"#).contains(#""g""#))
}

@Test("Scanner: OCR lines to an expression, preview, push, load in ALG")
func scanner() {
    var s = BridgeSession()
    // A stacked fraction: "3π + 1" over "4", as two OCR lines.
    let lines = #"{"scan":{"lines":[{"text":"3+1","minX":0.3,"maxX":0.7,"minY":0.55,"maxY":0.7},{"text":"4","minX":0.45,"maxX":0.55,"minY":0.3,"maxY":0.45}]}}"#
    #expect(s.queryJSON(lines) == #"{"expression":"(3+1)\/(4)"}"#)
    #expect(s.queryJSON(#"{"scanPreview":{"expression":"(3+1)/(4)"}}"#) == #"{"result":"1"}"#)
    #expect(s.queryJSON(#"{"scanPreview":{"expression":"(3+"}}"#) == #"{"result":null}"#)
    #expect(s.queryJSON(#"{"readable":{"text":"So $\\frac{4}{5}$ of it"}}"#) == #"{"text":"So 4\/5 of it"}"#)
    #expect(s.queryJSON(#"{"scanModel":{"text":"\\frac{2\\pi(1-\\sqrt{5})}{3e} ="}}"#) == #"{"expression":"(2π(1-sqrt(5)))\/(3e)"}"#)
    _ = s.performJSON(#"{"pushExpression":{"expression":"2^10"}}"#)
    #expect(s.state.stack.last?.value == "1,024")
    _ = s.performJSON(#"{"loadExpression":{"expression":"sin(30)+1"}}"#)
    #expect(s.state.mode == "ALG" && s.state.expression == "sin(30)+1")
    s.undo()  // the engine's undo restores the entry, not the mode
    #expect(s.state.expression.isEmpty)
}

@Test("Display: paste, pull, store, banners")
func displayActions() {
    var s = BridgeSession()
    _ = s.performJSON(#"{"paste":{"text":"1,024"}}"#)
    #expect(s.state.stack.last?.value == "1,024" && s.state.message == "PASTED")
    _ = s.performJSON(#"{"paste":{"text":"nonsense"}}"#)
    #expect(s.state.message == "INVALID PASTE")
    _ = s.performJSON(#"{"paste":{"text":" "}}"#)
    #expect(s.state.message == "CLIPBOARD EMPTY")
    _ = s.performJSON(#"{"pushNumber":{"value":7}}"#)
    _ = s.performJSON(#"{"pullRegister":{"label":"Y"}}"#)
    #expect(s.state.stack.last?.value == "1,024" && s.state.message == "PULLED Y → X")
    _ = s.performJSON(#"{"storeRegister":{"label":"Y","name":"M"}}"#)
    #expect(s.queryJSON(#"{"variables":{}}"#).contains(#"{"name":"M","value":"7"}"#) && s.state.message == "STORED → M")
    _ = s.performJSON(#"{"flash":{"text":"COPIED"}}"#)
    #expect(s.state.message == "COPIED")
}

@Test("Reset settings restores iOS's defaults and keeps the stack")
func resetSettings() {
    var s = BridgeSession()
    _ = s.performJSON(#"{"pushNumber":{"value":5}}"#)
    _ = s.setAngleMode("RAD")
    _ = s.configure(#"{"format":"FIX","places":2,"preferExact":false,"thousandsSeparator":false,"siPrefixes":false,"unlimitedStack":true}"#)
    _ = s.performJSON(#"{"resetSettings":{}}"#)
    #expect(s.state.mode == "RPN" && s.state.angle == "DEG" && s.state.message == "DEFAULTS RESTORED")
    #expect(s.state.settings == EngineSettings(CalculatorEngine()))
    #expect(s.state.stack.last?.value == "5", "\(s.state.stack)")
    _ = s.setInputMode("ALG")
    _ = s.performJSON(#"{"resetSettings":{}}"#)
    #expect(s.state.mode == "RPN")
}

@Test("Switching RPN ↔ ALG carries X to ANS and the result back, as iOS")
func modeCarry() {
    var s = BridgeSession()
    _ = s.performJSON(#"{"pushNumber":{"value":42}}"#)
    _ = s.setInputMode("ALG")
    #expect(s.state.ans == "42")
    _ = s.setInputMode("RPN")
    #expect(s.state.stack.last?.value == "42")
}

@Test("iOS's UNDONE, BIT and SIGNED banners; EXACT lights for exact values")
func bannersAndExact() {
    var s = BridgeSession()
    _ = s.performJSON(#"{"pushNumber":{"value":2}}"#)
    _ = s.performJSON(#"{"pushNumber":{"value":3}}"#)
    _ = s.performJSON(#"{"divide":{}}"#)
    #expect(s.state.exact)
    s.undo()
    #expect(s.state.message == "UNDONE")
    _ = s.performJSON(#"{"cycleWordSize":{}}"#)
    #expect(s.state.message?.hasSuffix("-BIT") == true)
    _ = s.performJSON(#"{"toggleSignedBaseN":{}}"#)
    #expect(s.state.message == "UNSIGNED")
}

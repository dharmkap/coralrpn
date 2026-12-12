import CoralBridgeCore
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

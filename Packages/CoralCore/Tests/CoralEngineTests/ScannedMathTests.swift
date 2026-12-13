import Testing
import CoralMath
@testable import CoralEngine

@Suite("Math scanner text (shared with Android)")
struct ScannedMathTests {
    let engine = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .rad)

    func eval(_ s: String) -> CalcValue {
        AlgebraicEvaluator.evaluateString(s, angleMode: .rad, ans: engine.currentValue, variables: [:])
    }

    func same(_ latex: String, _ plain: String) {
        let expr = ScannedMath.cleanModelOutput(latex)
        let want = eval(plain)
        #expect(!want.isError, "\(plain)")
        #expect(engine.format(eval(expr)) == engine.format(want), "\(latex) → \(expr)")
    }

    // Exact replies from the on-device model (macOS/iOS 27.2) for rendered equations.
    @Test("Model LaTeX evaluates to what was written")
    func modelLaTeX() {
        same(#"\frac { 2 \pi ( 1 - \sqrt { 5 } ) } { 3 e } ="#, "2*pi*(1-sqrt(5))/(3*e)")
        same(#"\frac{1 + \sin(\pi/6)}{2} ="#, "(1+sin(pi/6))/2")
        same(#"\frac { e ^ { 3 } - 5 ! } { \pi } ="#, "(e^3-120)/pi")
        same(#"$\sqrt[3]{27} \times 2^{10} \cdot \left( 1 \div 4 \right)$"#, "3*1024*(1/4)")
        same(#"2\frac12 + \sin 0"#, "2*(1/2)+sin(0)")
        #expect(ScannedMath.cleanModelOutput(#"\frac { 2 \pi ( 1 - \sqrt { 5 } ) } { 3 e } ="#) == "(2π(1-sqrt(5)))/(3e)")
    }

    @Test("Plain model text still works; constants before ( multiply")
    func plainModelText() {
        same("`2pi(1 - sqrt(5)) / (3e) =`", "2*pi*(1-sqrt(5))/(3*e)")
    }

    @Test("Stacked OCR lines become a fraction; side-by-side lines stay joined")
    func stackedLines() {
        // Vision boxes: normalized, origin bottom-left (what Vision returned for the stacked render).
        let top = ScannedMath.Line(text: "12+3", minX: 0.17, maxX: 0.58, minY: 0.55, maxY: 0.76)
        let bottom = ScannedMath.Line(text: "5", minX: 0.32, maxX: 0.43, minY: 0.28, maxY: 0.44)
        #expect(ScannedMath.expression(from: [bottom, top]) == "(12+3)/(5)")

        let left = ScannedMath.Line(text: "3+", minX: 0.1, maxX: 0.3, minY: 0.4, maxY: 0.6)
        let right = ScannedMath.Line(text: "4=", minX: 0.5, maxX: 0.7, minY: 0.41, maxY: 0.6)
        #expect(ScannedMath.expression(from: [right, left]) == "3+ 4")

        // What Vision returned for a rendered "3e": Cyrillic Зе.
        let cyrillic = ScannedMath.Line(text: "Зе", minX: 0.32, maxX: 0.43, minY: 0.28, maxY: 0.44)
        #expect(ScannedMath.expression(from: [top, cyrillic]) == "(12+3)/(3e)")
    }

    @Test("A handwritten = on its own line doesn't break the fraction; V reads as √")
    func handwrittenEquals() {
        // ML Kit on a Galaxy S25 for a handwritten 2π(1−√5)/3e = (boxes as the Android scanner sends them).
        let top = ScannedMath.Line(text: "2r(1 - V5)", minX: 0.39, maxX: 1, minY: 0.35, maxY: 0.65)
        let bottom = ScannedMath.Line(text: "3e", minX: 0.59, maxX: 0.75, minY: 0, maxY: 0.19)
        let equals = ScannedMath.Line(text: "=", minX: 0.9, maxX: 1, minY: 0.2, maxY: 0.3)
        #expect(ScannedMath.expression(from: [top, equals, bottom]) == "(2r(1 - √5))/(3e)")
        // Vision's π (Cyrillic т) and √ (V).
        let vision = ScannedMath.Line(text: "2т(1-V5)", minX: 0.39, maxX: 1, minY: 0.35, maxY: 0.65)
        #expect(ScannedMath.expression(from: [vision, bottom]) == "(2π(1-√5))/(3e)")
        #expect(eval(ScannedMath.expression(from: [vision, bottom])).isError == false)
    }
}

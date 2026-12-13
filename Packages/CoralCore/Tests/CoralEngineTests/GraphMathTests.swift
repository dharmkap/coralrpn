@testable import CoralEngine
import CoralMath
import Foundation
import Testing

@Suite("GRAPH math")
struct GraphMathTests {
    @Test func evaluateAndSample() {
        #expect(GraphMath.evaluate("x^2 - 2", at: 3) == 7)
        #expect(GraphMath.evaluate("1/x", at: 0).isNaN)
        let s = GraphMath.sample("2*x", xMin: 0, xMax: 4, samples: 4)
        #expect(s == [0, 2, 4, 6, 8])
    }

    @Test func solverTab() throws {
        let roots = try #require(GraphMath.solve(.roots, expression: "x^2 - 2", a: "0", b: "3", x0: "1"))
        #expect(roots.output == "x = 1.4142136")
        #expect(GraphMath.solve(.roots, expression: "x^2 + 1", a: "0", b: "3", x0: "1")?.output == "No roots found in [0.0, 3.0]")
        #expect(GraphMath.solve(.roots, expression: "x", a: "3", b: "0", x0: "1") == nil)
        let integral = try #require(GraphMath.solve(.integral, expression: "x^2", a: "0", b: "3", x0: "1"))
        #expect(abs(integral.value! - 9) < 1e-6)
        let d = try #require(GraphMath.solve(.derivative, expression: "x^2", a: "0", b: "3", x0: "1"))
        #expect(abs(d.value! - 2) < 1e-5)
        let sine = try #require(GraphMath.solve(.roots, expression: "sin(x)", a: "-8", b: "8", x0: "0"))
        #expect(sine.roots.count == 5 && sine.roots.contains { abs($0 - .pi) < 1e-7 })
    }

    @Test func solverWindowFramesTheInputsAndTheCurve() {
        let w = GraphMath.solverWindow(expression: "x^2 - 2", a: "0", b: "3", x0: "1", fallback: (-8, 8))
        #expect(abs(w.xMin + 0.3) < 1e-9 && abs(w.xMax - 3.3) < 1e-9)
        #expect(w.yMin < -2 && w.yMax > 7 && w.yMax < 12)
        // Nothing parses: the fallback (the visible range) plus the margin.
        let f = GraphMath.solverWindow(expression: "x", a: "", b: "?", x0: "", fallback: (-8, 8))
        #expect(abs(f.xMin + 9.6) < 1e-9 && abs(f.xMax - 9.6) < 1e-9)
        // A pole at 0 doesn't blow the y range up.
        let pole = GraphMath.solverWindow(expression: "1/x", a: "-1", b: "1", x0: "0.5", fallback: (-8, 8))
        #expect(pole.yMax < 200)
        // Zoomed to the roots: a cubic's 1, 2, 3 on [-8, 8] get [0, 4], not a squashed [-9.6, 9.6].
        let cubic = GraphMath.solverWindow(expression: "x^3 - 6*x^2 + 11*x - 6", a: "-8", b: "8", x0: "1", fallback: (-8, 8), roots: [3, 1, 2])
        #expect(cubic.xMin == 0 && cubic.xMax == 4 && cubic.yMax < 10)
        // Never wider than the a-b window (sin's roots on [-8, 8] span most of it).
        let sine = GraphMath.solverWindow(expression: "sin(x)", a: "-8", b: "8", x0: "1", fallback: (-8, 8), roots: [-2 * .pi, 0, 2 * .pi])
        #expect(abs(sine.xMin + 9.6) < 1e-9 && abs(sine.xMax - 9.6) < 1e-9)
        #expect(GraphMath.rangeText(-8) == "-8" && GraphMath.rangeText(2.3456789) == "2.346" && GraphMath.rangeText(1e-15) == "0")
    }
}

@Suite struct SolverExactFormTests {
    @Test func recognizesSimpleExactForms() {
        let cases: [(Double, String)] = [
            (.pi / 2, "π/2"), (-3 * .pi / 4, "-3π/4"), (2 * .pi, "2π"), (1.0 / 3, "1/3"), (-5.0 / 7, "-5/7"),
            (2.0.squareRoot(), "√2"), (-(2.0.squareRoot()), "-√2"), (3.0.squareRoot() / 2, "√3/2"), (3 * 2.0.squareRoot(), "3√2"),
            (2, "2"), (0, "0"),
        ]
        for (x, text) in cases { #expect(ExactReal.recognize(x)?.description == text, "\(x)") }
    }

    @Test func leavesOrdinaryDecimalsAlone() {
        // Things with no simple exact form, and random decimals: none may come back as a fake exact value.
        for x in [M_E, log(2.0), 0.123456789, 6.87298334621 - 0.0001, 12345678.937, 1e12, .nan, .infinity] {
            #expect(ExactReal.recognize(x) == nil, "\(x)")
        }
        var rng = SystemRandomNumberGenerator()
        let hits = (0..<2000).filter { _ in ExactReal.recognize(Double.random(in: -10...10, using: &rng)) != nil }.count
        #expect(hits <= 2)
    }

    @Test func solverOffersExactFormsOnlyWhenThereIsOne() throws {
        let cosRoot = try #require(GraphMath.solveWithExact(.roots, expression: "cos(x)", a: "0", b: "3", x0: "1"))
        #expect(cosRoot.output == "x = 1.5707963" && cosRoot.exactOutput == "x = π/2")
        let sqrt2 = try #require(GraphMath.solveWithExact(.roots, expression: "x^2 - 2", a: "-3", b: "3", x0: "1"))
        #expect(sqrt2.exactOutput == "x = -√2\nx = √2")
        let third = try #require(GraphMath.solveWithExact(.integral, expression: "x^2", a: "0", b: "1", x0: "1"))
        #expect(third.exactOutput == "∫ f(x) dx = 1/3")
        // Integer and no-form results: nothing to switch to.
        #expect(GraphMath.solveWithExact(.integral, expression: "sin(x)", a: "0", b: "3.14159265358979", x0: "1")?.exactOutput == nil)
        #expect(GraphMath.solveWithExact(.derivative, expression: "exp(x)", a: "0", b: "1", x0: "1")?.exactOutput == nil)
        #expect(GraphMath.pushValue(.pi / 2, exact: true) == .piMultiple(Rational(1, 2)))
        #expect(GraphMath.pushValue(.pi / 2, exact: false).hasExactSymbolicForm == false)
    }
}

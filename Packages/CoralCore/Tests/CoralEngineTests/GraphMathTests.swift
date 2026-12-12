@testable import CoralEngine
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
    }
}

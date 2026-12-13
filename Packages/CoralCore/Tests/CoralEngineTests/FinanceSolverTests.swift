@testable import CoralEngine
import CoralMath
import Testing

@Suite("FIN solvers")
struct FinanceSolverTests {
    private func tvm(_ u: TVMSolver.Unknown, n: String = "360", iy: String = "6.5", pv: String = "400000",
                     pmt: String = "-2528.27", fv: String = "0", ppy: Int = 12, begin: Bool = false) -> TVMSolver.Answer {
        TVMSolver.solve(u, n: n, iy: iy, pv: pv, pmt: pmt, fv: fv, periodsPerYear: ppy, begin: begin)
    }

    @Test func mortgagePaymentAndBack() {
        #expect(tvm(.pmt) == .init(text: "-2528.27", status: "PMT = -2528.27"))
        #expect(tvm(.iy).text == "6.5000")
        #expect(tvm(.n).text == "360.00")
        #expect(tvm(.pv).text?.hasPrefix("400000") == true || tvm(.pv).text?.hasPrefix("399999") == true)
    }

    @Test func zeroRateAndErrors() {
        #expect(tvm(.fv, n: "10", iy: "0", pv: "-100", pmt: "-10") == .init(text: "200.00", status: "FV = 200.00"))
        #expect(tvm(.pmt, n: "0") == .init(text: nil, status: "N must be > 0"))
        #expect(tvm(.n, iy: "0", pmt: "0") == .init(text: nil, status: "PMT must be non-zero"))
    }

    @Test func quadraticAndCubicRoots() throws {
        let engine = CalculatorEngine()
        let q = try PolynomialSolver.roots(degree: 2, a: "1", b: "-3", c: "2", d: "0").get().map(engine.format)
        #expect(q == ["2", "1"])
        let complex = try PolynomialSolver.roots(degree: 2, a: "1", b: "0", c: "1", d: "0").get()
        #expect(complex.count == 2 && engine.format(complex[0]).contains("i"))
        let cubic = try PolynomialSolver.roots(degree: 3, a: "1", b: "-6", c: "11", d: "-6").get()
        #expect(cubic.count == 3)
        #expect(PolynomialSolver.roots(degree: 2, a: "0", b: "1", c: "1", d: "0") == .failure(PolynomialError("Leading coefficient a must be non-zero.")))
    }

    @Test func graphExpressionEvaluatesToThePolynomial() throws {
        #expect(PolynomialSolver.graphExpression(degree: 2, a: "1", b: "-3", c: "2", d: "0") == "x^2 - 3*x + 2")
        #expect(PolynomialSolver.graphExpression(degree: 3, a: "-1", b: "0", c: "1", d: "0") == "-x^3 + x")
        #expect(PolynomialSolver.graphExpression(degree: 2, a: "0", b: "1", c: "1", d: "0") == nil)
        #expect(PolynomialSolver.graphExpression(degree: 2, a: "1abc", b: "1", c: "1", d: "0") == nil)
        #expect(PolynomialSolver.graphExpression(degree: 2, a: "1e-5", b: "2.50", c: "0", d: "0") == "1*10^(-5)*x^2 + 2.5*x")
        let cases: [(Int, [Double])] = [(2, [1, -3, 2, 0]), (2, [-0.5, 1e-5, 4, 0]), (3, [3e20, -2.5e-9, 0, 7]), (3, [-1, 0, 1, 0]), (3, [2.5, -6, 11, -6]), (3, [1, 1, 1, 1])]
        for (degree, k) in cases {
            let s = k.map { "\($0)" }
            let expr = try #require(PolynomialSolver.graphExpression(degree: degree, a: s[0], b: s[1], c: s[2], d: s[3]))
            for x in [-2.5, -1.0, 0.0, 0.5, 3.0] {
                let want = degree == 3 ? ((k[0] * x + k[1]) * x + k[2]) * x + k[3] : (k[0] * x + k[1]) * x + k[2]
                #expect(abs(GraphMath.evaluate(expr, at: x) - want) < 1e-9, "\(expr) at \(x)")
            }
        }
    }

    /// The worked examples in the POLY help sheet.
    @Test func helpExamples() throws {
        let engine = CalculatorEngine()
        func roots(_ degree: Int, _ a: String, _ b: String, _ c: String, _ d: String = "0") throws -> [String] {
            try PolynomialSolver.roots(degree: degree, a: a, b: b, c: c, d: d).get().map(engine.format)
        }
        #expect(try roots(2, "1", "-3", "2") == ["2", "1"])
        #expect(try roots(2, "1", "-4", "4") == ["2", "2"])
        #expect(try roots(2, "1", "0", "1") == ["i", "-i"])
        #expect(try roots(2, "1", "2", "5") == ["-1 + 2i", "-1 − 2i"])
        #expect(try roots(3, "1", "-6", "11", "-6") == ["3", "1", "2"])
        #expect(try roots(3, "1", "0", "0", "-1").first == "1")
        #expect(try roots(3, "1", "0", "-3", "2") == ["-2", "1", "1"])
        #expect(try roots(2, "1", "0", "-2").first == "1.41421356237")
    }
}

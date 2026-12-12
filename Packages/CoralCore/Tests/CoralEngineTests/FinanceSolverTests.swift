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
}

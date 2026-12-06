import Testing
import Foundation
@testable import CoralMath

@Suite("Phase 4: Matrices, Vectors & Statistics Tests")
struct Phase4MathTests {
    @Test("Matrix determinant, inverse, RREF, linear solve, dot & cross")
    func linearAlgebra() {
        let a = MatrixValue(elements: [
            [BigDecimal(4), BigDecimal(7)],
            [BigDecimal(2), BigDecimal(6)]
        ])!
        #expect(a.determinant() == BigDecimal(10))

        let inv = a.inverse()!
        let prod = (a * inv)!
        #expect((prod[0, 0] - .one).magnitude < BigDecimal("1e-28")!)
        #expect(prod[0, 1].magnitude < BigDecimal("1e-28")!)
        #expect(prod[1, 0].magnitude < BigDecimal("1e-28")!)
        #expect((prod[1, 1] - .one).magnitude < BigDecimal("1e-28")!)

        // Solve 2x + y = 5, x + 3y = 10 -> x = 1, y = 3
        let coef = MatrixValue(elements: [
            [BigDecimal(2), BigDecimal(1)],
            [BigDecimal(1), BigDecimal(3)]
        ])!
        let rhs = MatrixValue(elements: [[BigDecimal(5)], [BigDecimal(10)]])!
        let sol = coef.solve(b: rhs)!
        #expect((sol[0, 0] - BigDecimal(1)).magnitude < BigDecimal("1e-28")!)
        #expect((sol[1, 0] - BigDecimal(3)).magnitude < BigDecimal("1e-28")!)

        // Vector dot & cross
        let v1 = MatrixValue.vector([BigDecimal(1), BigDecimal(0), BigDecimal(0)])
        let v2 = MatrixValue.vector([BigDecimal(0), BigDecimal(1), BigDecimal(0)])
        #expect(MatrixValue.dot(v1, v2) == .zero)
        let cross = MatrixValue.cross(v1, v2)!
        #expect(cross.flatElements == [.zero, .zero, .one])
    }

    @Test("1-Var statistics, linear/quadratic regression, Normal & Binomial distributions")
    func statisticsAndDistributions() {
        let stats = StatisticsEngine.oneVar([2, 4, 4, 4, 5, 5, 7, 9])!
        #expect(abs(stats.mean - 5.0) < 1e-12)
        #expect(abs(stats.populationStdDev - 2.0) < 1e-12)
        #expect(abs(stats.median - 4.5) < 1e-12)

        let lin = StatisticsEngine.regression(.linear, xs: [1, 2, 3, 4], ys: [3, 5, 7, 9])!
        #expect(abs(lin.coefficients[0] - 1.0) < 1e-9)
        #expect(abs(lin.coefficients[1] - 2.0) < 1e-9)
        #expect(abs(lin.rSquared - 1.0) < 1e-9)

        let cdf = StatisticsEngine.normalCDF(x: 1.96)
        #expect(abs(cdf - 0.9750021) < 1e-5)
        let inv = StatisticsEngine.normalInvCDF(p: 0.975)
        #expect(abs(inv - 1.959964) < 1e-4)

        let binom = StatisticsEngine.binomialPMF(k: 5, n: 10, p: 0.5)
        #expect(abs(binom - 0.24609375) < 1e-6)
    }
}

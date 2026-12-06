import Testing
import Foundation
@testable import CoralMath

@Suite("Phase 5: Numerical Calculus & Solver Tests")
struct Phase5CalculusTests {
    @Test("5-point derivative accuracy")
    func derivativeAccuracy() {
        // d/dx sin(x) at x = pi/3 == cos(pi/3) = 0.5
        let d = NumericalCalculus.derivative({ sin($0) }, at: .pi / 3.0)
        #expect(abs(d - 0.5) < 1e-10)
    }

    @Test("Adaptive Simpson integration accuracy")
    func integrationAccuracy() {
        // ∫_0^pi sin(x) dx == 2
        let area = NumericalCalculus.integrate({ sin($0) }, from: 0, to: .pi)
        #expect(abs(area - 2.0) < 1e-9)

        // ∫_0^1 x^3 dx == 0.25
        let poly = NumericalCalculus.integrate({ $0 * $0 * $0 }, from: 0, to: 1)
        #expect(abs(poly - 0.25) < 1e-10)
    }

    @Test("Brent root finder and curve intersections")
    func rootAndIntersectionFinder() {
        // Root of x^2 - 2 in [0, 3] == sqrt(2)
        let root = NumericalCalculus.findRoot({ $0 * $0 - 2.0 }, a: 0, b: 3)!
        #expect(abs(root - sqrt(2.0)) < 1e-10)

        // Intersections of y = x^2 and y = 4 in [-5, 5] -> x = -2, 2
        let pts = NumericalCalculus.findIntersections({ $0 * $0 }, { _ in 4.0 }, in: -5...5)
        #expect(pts.count == 2)
        #expect(abs(pts[0].x - (-2.0)) < 1e-6)
        #expect(abs(pts[1].x - 2.0) < 1e-6)
    }
}

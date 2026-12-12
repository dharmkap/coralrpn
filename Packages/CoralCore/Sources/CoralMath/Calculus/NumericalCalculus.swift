// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

/// Numerical calculus & equation solver: 5-point derivative, adaptive Simpson integral,
/// Brent/bisection root finder, and curve intersection finder.
public enum NumericalCalculus {

    /// 5-point central difference derivative f'(x).
    public static func derivative(_ f: (Double) -> Double, at x: Double, h: Double = 1e-4) -> Double {
        let f1 = f(x - 2 * h)
        let f2 = f(x - h)
        let f3 = f(x + h)
        let f4 = f(x + 2 * h)
        guard f1.isFinite, f2.isFinite, f3.isFinite, f4.isFinite else {
            return (f(x + h) - f(x - h)) / (2 * h)
        }
        return (f1 - 8 * f2 + 8 * f3 - f4) / (12 * h)
    }

    /// Adaptive Simpson's rule definite integral ∫_a^b f(x) dx.
    public static func integrate(_ f: (Double) -> Double, from a: Double, to b: Double, tolerance: Double = 1e-9, maxDepth: Int = 14) -> Double {
        if a == b { return 0 }
        let sign = a < b ? 1.0 : -1.0
        let lo = min(a, b)
        let hi = max(a, b)
        let fa = f(lo), fb = f(hi), mid = (lo + hi) / 2.0, fm = f(mid)
        let whole = (hi - lo) / 6.0 * (fa + 4 * fm + fb)
        return sign * adaptiveSimpson(f, lo, hi, fa, fb, fm, whole, tolerance, maxDepth)
    }

    private static func adaptiveSimpson(
        _ f: (Double) -> Double,
        _ a: Double, _ b: Double,
        _ fa: Double, _ fb: Double, _ fm: Double,
        _ whole: Double, _ tol: Double, _ depth: Int
    ) -> Double {
        let mid = (a + b) / 2.0
        let lm = (a + mid) / 2.0
        let rm = (mid + b) / 2.0
        let flm = f(lm)
        let frm = f(rm)
        let left = (mid - a) / 6.0 * (fa + 4 * flm + fm)
        let right = (b - mid) / 6.0 * (fm + 4 * frm + fb)
        let delta = left + right - whole
        if depth <= 0 || abs(delta) <= 15 * tol {
            return left + right + delta / 15.0
        }
        return adaptiveSimpson(f, a, mid, fa, fm, flm, left, tol / 2.0, depth - 1)
             + adaptiveSimpson(f, mid, b, fm, fb, frm, right, tol / 2.0, depth - 1)
    }

    /// Finds a single root in [a, b] where f(a) and f(b) have opposite signs using Brent's method.
    public static func findRoot(_ f: (Double) -> Double, a inA: Double, b inB: Double, tolerance: Double = 1e-11, maxIterations: Int = 100) -> Double? {
        var a = inA, b = inB
        var fa = f(a), fb = f(b)
        guard fa.isFinite && fb.isFinite else { return nil }
        if abs(fa) < tolerance { return a }
        if abs(fb) < tolerance { return b }
        guard fa * fb < 0 else { return nil }

        var c = a, fc = fa
        var d = b - a, e = d

        for _ in 0..<maxIterations {
            if fb * fc > 0 {
                c = a; fc = fa; d = b - a; e = d
            }
            if abs(fc) < abs(fb) {
                a = b; b = c; c = a
                fa = fb; fb = fc; fc = fa
            }
            let tol1 = 2.0 * Double.ulpOfOne * abs(b) + 0.5 * tolerance
            let xm = 0.5 * (c - b)
            if abs(xm) <= tol1 || fb == 0.0 { return b }

            if abs(e) >= tol1 && abs(fa) > abs(fb) {
                let s = fb / fa
                let p: Double, q: Double
                if a == c {
                    p = 2.0 * xm * s
                    q = 1.0 - s
                } else {
                    let q0 = fa / fc, r0 = fb / fc
                    p = s * (2.0 * xm * q0 * (q0 - r0) - (b - a) * (r0 - 1.0))
                    q = (q0 - 1.0) * (r0 - 1.0) * (s - 1.0)
                }
                let pAdj = p > 0 ? p : -p
                let qAdj = p > 0 ? -q : q
                if 2.0 * pAdj < min(3.0 * xm * qAdj - abs(tol1 * qAdj), abs(e * qAdj)) {
                    e = d
                    d = pAdj / qAdj
                } else {
                    d = xm; e = d
                }
            } else {
                d = xm; e = d
            }
            a = b; fa = fb
            b += abs(d) > tol1 ? d : (xm > 0 ? tol1 : -tol1)
            fb = f(b)
        }
        return b
    }

    /// Scans `[minX, maxX]` to locate all roots of `f(x) = 0`.
    public static func findRoots(_ f: (Double) -> Double, in range: ClosedRange<Double>, samples: Int = 200) -> [Double] {
        var roots: [Double] = []
        let step = (range.upperBound - range.lowerBound) / Double(samples)
        var prevX = range.lowerBound
        var prevY = f(prevX)
        for i in 1...samples {
            let x = range.lowerBound + Double(i) * step
            let y = f(x)
            if prevY.isFinite && y.isFinite {
                if abs(y) < 1e-10 {
                    appendUnique(&roots, x)
                } else if prevY * y < 0, let root = findRoot(f, a: prevX, b: x) {
                    appendUnique(&roots, root)
                }
            }
            prevX = x
            prevY = y
        }
        return roots
    }

    public static func findIntersections(_ f: (Double) -> Double, _ g: (Double) -> Double, in range: ClosedRange<Double>, samples: Int = 200) -> [(x: Double, y: Double)] {
        let xs = findRoots({ f($0) - g($0) }, in: range, samples: samples)
        return xs.map { ($0, f($0)) }
    }

    private static func appendUnique(_ arr: inout [Double], _ val: Double) {
        if !arr.contains(where: { abs($0 - val) < 1e-5 }) {
            arr.append(val)
        }
    }
}

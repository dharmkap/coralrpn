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

public struct OneVarStats: Sendable, Hashable {
    public let count: Int
    public let sum: Double
    public let mean: Double
    public let populationVariance: Double
    public let sampleVariance: Double
    public let populationStdDev: Double
    public let sampleStdDev: Double
    public let min: Double
    public let q1: Double
    public let median: Double
    public let q3: Double
    public let max: Double
    public var iqr: Double { q3 - q1 }
}

public enum RegressionKind: String, Sendable, Hashable, CaseIterable, Identifiable {
    case linear = "Linear (a + bx)"
    case quadratic = "Quadratic (a + bx + cx²)"
    case exponential = "Exponential (a·eᵇˣ)"
    case logarithmic = "Logarithmic (a + b·ln x)"
    case power = "Power (a·xᵇ)"

    public var id: String { rawValue }
}

public struct RegressionResult: Sendable, Hashable {
    public let kind: RegressionKind
    public let coefficients: [Double]
    public let rSquared: Double
    public let equation: String

    public func predict(_ x: Double) -> Double {
        switch kind {
        case .linear:
            return coefficients[0] + coefficients[1] * x
        case .quadratic:
            return coefficients[0] + coefficients[1] * x + coefficients[2] * x * x
        case .exponential:
            return coefficients[0] * Libm.exp(coefficients[1] * x)
        case .logarithmic:
            return coefficients[0] + coefficients[1] * Libm.log(x)
        case .power:
            return coefficients[0] * Libm.pow(x, coefficients[1])
        }
    }
}

public enum StatisticsEngine {

    // MARK: - 1-Variable Statistics

    public static func oneVar(_ values: [Double]) -> OneVarStats? {
        guard !values.isEmpty else { return nil }
        let n = Double(values.count)
        let sorted = values.sorted()
        let sum = values.reduce(0, +)
        let mean = sum / n
        let sqDiff = values.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) }
        let popVar = sqDiff / n
        let sampVar = values.count > 1 ? sqDiff / (n - 1) : 0.0

        func percentile(_ p: Double) -> Double {
            if sorted.count == 1 { return sorted[0] }
            let idx = p * Double(sorted.count - 1)
            let lo = Int(floor(idx))
            let hi = Int(ceil(idx))
            let frac = idx - Double(lo)
            return sorted[lo] * (1 - frac) + sorted[hi] * frac
        }

        return OneVarStats(
            count: values.count,
            sum: sum,
            mean: mean,
            populationVariance: popVar,
            sampleVariance: sampVar,
            populationStdDev: sqrt(popVar),
            sampleStdDev: sqrt(sampVar),
            min: sorted.first!,
            q1: percentile(0.25),
            median: percentile(0.5),
            q3: percentile(0.75),
            max: sorted.last!
        )
    }

    // MARK: - Regressions

    public static func regression(_ kind: RegressionKind, xs: [Double], ys: [Double]) -> RegressionResult? {
        guard xs.count == ys.count, xs.count >= 2 else { return nil }
        switch kind {
        case .linear:
            guard let (a, b) = linearFit(xs, ys) else { return nil }
            let r2 = computeR2(xs: xs, ys: ys) { a + b * $0 }
            return RegressionResult(kind: .linear, coefficients: [a, b], rSquared: r2, equation: cFormat("y = %.4g + %.4g·x", a, b))

        case .quadratic:
            guard xs.count >= 3 else { return nil }
            let n = Double(xs.count)
            var sx = 0.0, sx2 = 0.0, sx3 = 0.0, sx4 = 0.0
            var sy = 0.0, sxy = 0.0, sx2y = 0.0
            for i in 0..<xs.count {
                let x = xs[i], y = ys[i], x2 = x * x
                sx += x; sx2 += x2; sx3 += x2 * x; sx4 += x2 * x2
                sy += y; sxy += x * y; sx2y += x2 * y
            }
            guard let mat = MatrixValue(elements: [
                [BigDecimal(n), BigDecimal(sx), BigDecimal(sx2)],
                [BigDecimal(sx), BigDecimal(sx2), BigDecimal(sx3)],
                [BigDecimal(sx2), BigDecimal(sx3), BigDecimal(sx4)]
            ]),
            let rhs = MatrixValue(elements: [[BigDecimal(sy)], [BigDecimal(sxy)], [BigDecimal(sx2y)]]),
            let sol = mat.solve(b: rhs) else { return nil }
            let a = sol[0, 0].doubleValue
            let b = sol[1, 0].doubleValue
            let c = sol[2, 0].doubleValue
            let r2 = computeR2(xs: xs, ys: ys) { a + b * $0 + c * $0 * $0 }
            return RegressionResult(kind: .quadratic, coefficients: [a, b, c], rSquared: r2, equation: cFormat("y = %.4g + %.4g·x + %.4g·x²", a, b, c))

        case .exponential:
            guard ys.allSatisfy({ $0 > 0 }) else { return nil }
            let lnY = ys.map { Libm.log($0) }
            guard let (lnA, b) = linearFit(xs, lnY) else { return nil }
            let a = Libm.exp(lnA)
            let r2 = computeR2(xs: xs, ys: ys) { a * Libm.exp(b * $0) }
            return RegressionResult(kind: .exponential, coefficients: [a, b], rSquared: r2, equation: cFormat("y = %.4g·e^(%.4g·x)", a, b))

        case .logarithmic:
            guard xs.allSatisfy({ $0 > 0 }) else { return nil }
            let lnX = xs.map { Libm.log($0) }
            guard let (a, b) = linearFit(lnX, ys) else { return nil }
            let r2 = computeR2(xs: xs, ys: ys) { a + b * Libm.log($0) }
            return RegressionResult(kind: .logarithmic, coefficients: [a, b], rSquared: r2, equation: cFormat("y = %.4g + %.4g·ln(x)", a, b))

        case .power:
            guard xs.allSatisfy({ $0 > 0 }), ys.allSatisfy({ $0 > 0 }) else { return nil }
            let lnX = xs.map { Libm.log($0) }
            let lnY = ys.map { Libm.log($0) }
            guard let (lnA, b) = linearFit(lnX, lnY) else { return nil }
            let a = Libm.exp(lnA)
            let r2 = computeR2(xs: xs, ys: ys) { a * Libm.pow($0, b) }
            return RegressionResult(kind: .power, coefficients: [a, b], rSquared: r2, equation: cFormat("y = %.4g·x^(%.4g)", a, b))
        }
    }

    private static func linearFit(_ xs: [Double], _ ys: [Double]) -> (Double, Double)? {
        let n = Double(xs.count)
        let mx = xs.reduce(0, +) / n
        let my = ys.reduce(0, +) / n
        var num = 0.0, den = 0.0
        for i in 0..<xs.count {
            let dx = xs[i] - mx
            num += dx * (ys[i] - my)
            den += dx * dx
        }
        guard abs(den) > 1e-15 else { return nil }
        let b = num / den
        let a = my - b * mx
        return (a, b)
    }

    private static func computeR2(xs: [Double], ys: [Double], predict: (Double) -> Double) -> Double {
        let meanY = ys.reduce(0, +) / Double(ys.count)
        var ssRes = 0.0, ssTot = 0.0
        for i in 0..<xs.count {
            let diff = ys[i] - predict(xs[i])
            ssRes += diff * diff
            let dt = ys[i] - meanY
            ssTot += dt * dt
        }
        return ssTot == 0 ? 1.0 : max(0.0, 1.0 - ssRes / ssTot)
    }

    // MARK: - Probability Distributions

    public static func normalPDF(x: Double, mean: Double = 0, stdDev: Double = 1) -> Double {
        guard stdDev > 0 else { return .nan }
        let z = (x - mean) / stdDev
        return Libm.exp(-0.5 * z * z) / (stdDev * sqrt(2.0 * .pi))
    }

    public static func normalCDF(x: Double, mean: Double = 0, stdDev: Double = 1) -> Double {
        guard stdDev > 0 else { return .nan }
        let z = (x - mean) / (stdDev * sqrt(2.0))
        return 0.5 * (1.0 + Libm.erf(z))
    }

    /// Acklam's rational approximation for inverse standard normal CDF (accurate to ~1e-9).
    public static func normalInvCDF(p: Double, mean: Double = 0, stdDev: Double = 1) -> Double {
        guard p > 0 && p < 1 && stdDev > 0 else { return .nan }
        let a = [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02,
                 1.383577518672690e+02, -3.066479806614716e+01, 2.506628277459239e+00]
        let b = [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02,
                 6.680131188771972e+01, -1.328068155288572e+01]
        let c = [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00,
                 -2.549732539343734e+00, 4.374664141464968e+00, 2.938163982698783e+00]
        let d = [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
        let pLow = 0.02425, pHigh = 1.0 - pLow
        let z: Double
        if p < pLow {
            let q = sqrt(-2.0 * Libm.log(p))
            z = (((((c[0]*q + c[1])*q + c[2])*q + c[3])*q + c[4])*q + c[5]) /
                ((((d[0]*q + d[1])*q + d[2])*q + d[3])*q + 1.0)
        } else if p <= pHigh {
            let q = p - 0.5
            let r = q * q
            z = (((((a[0]*r + a[1])*r + a[2])*r + a[3])*r + a[4])*r + a[5]) * q /
                (((((b[0]*r + b[1])*r + b[2])*r + b[3])*r + b[4])*r + 1.0)
        } else {
            let q = sqrt(-2.0 * Libm.log(1.0 - p))
            z = -(((((c[0]*q + c[1])*q + c[2])*q + c[3])*q + c[4])*q + c[5]) /
                 ((((d[0]*q + d[1])*q + d[2])*q + d[3])*q + 1.0)
        }
        return mean + stdDev * z
    }

    private static func logGamma(_ x: Double) -> Double {
        Libm.lgamma(x)
    }

    public static func binomialPMF(k: Int, n: Int, p: Double) -> Double {
        guard n >= 0, k >= 0, k <= n, p >= 0, p <= 1 else { return 0 }
        let logCoeff = logGamma(Double(n + 1)) - logGamma(Double(k + 1)) - logGamma(Double(n - k + 1))
        return Libm.exp(logCoeff + Double(k) * Libm.log(p) + Double(n - k) * Libm.log(1.0 - p))
    }

    public static func binomialCDF(k: Int, n: Int, p: Double) -> Double {
        guard n >= 0, p >= 0, p <= 1 else { return .nan }
        if k < 0 { return 0 }
        if k >= n { return 1 }
        return (0...k).reduce(0.0) { $0 + binomialPMF(k: $1, n: n, p: p) }
    }

    public static func poissonPMF(k: Int, lambda: Double) -> Double {
        guard k >= 0, lambda > 0 else { return 0 }
        return Libm.exp(Double(k) * Libm.log(lambda) - lambda - logGamma(Double(k + 1)))
    }

    public static func poissonCDF(k: Int, lambda: Double) -> Double {
        guard lambda > 0 else { return .nan }
        if k < 0 { return 0 }
        return (0...k).reduce(0.0) { $0 + poissonPMF(k: $1, lambda: lambda) }
    }

    public static func studentTPDF(t: Double, df: Double) -> Double {
        guard df > 0 else { return .nan }
        let logNum = logGamma((df + 1.0) / 2.0)
        let logDen = 0.5 * Libm.log(df * .pi) + logGamma(df / 2.0)
        return Libm.exp(logNum - logDen) * Libm.pow(1.0 + (t * t) / df, -(df + 1.0) / 2.0)
    }

    public static func chiSquarePDF(x: Double, df: Double) -> Double {
        guard x >= 0, df > 0 else { return 0 }
        let k2 = df / 2.0
        return Libm.exp((k2 - 1.0) * Libm.log(x) - x / 2.0 - k2 * Libm.log(2.0) - logGamma(k2))
    }
}

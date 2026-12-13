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

/// Exact reduced rational number `numerator / denominator` (denominator always > 0).
public struct Rational: Sendable, Hashable, Comparable, Codable, CustomStringConvertible {
    public let numerator: BigInt
    public let denominator: BigInt

    public static let zero = Rational(0, 1)
    public static let one = Rational(1, 1)
    public static let minusOne = Rational(-1, 1)
    public static let half = Rational(1, 2)

    public init(_ num: BigInt, _ den: BigInt = .one) {
        precondition(!den.isZero, "Rational denominator cannot be zero")
        if num.isZero {
            self.numerator = .zero
            self.denominator = .one
            return
        }
        let signNeg = num.isNegative != den.isNegative
        let a = num.magnitude
        let b = den.magnitude
        let g = BigInt.gcd(a, b)
        let redA = a / g
        let redB = b / g
        self.numerator = signNeg ? -redA : redA
        self.denominator = redB
    }

    public init(_ num: Int, _ den: Int = 1) {
        self.init(BigInt(num), BigInt(den))
    }

    public var isZero: Bool { numerator.isZero }
    public var isNegative: Bool { numerator.isNegative }
    public var isInteger: Bool { denominator == .one }

    public var decimalValue: BigDecimal {
        BigDecimal(numerator).dividing(by: BigDecimal(denominator))
    }

    public var description: String {
        if denominator == .one { return numerator.description }
        return "\(numerator)/\(denominator)"
    }

    public static prefix func - (x: Rational) -> Rational {
        Rational(-x.numerator, x.denominator)
    }

    public static func + (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.numerator * rhs.denominator + rhs.numerator * lhs.denominator, lhs.denominator * rhs.denominator)
    }

    public static func - (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.numerator * rhs.denominator - rhs.numerator * lhs.denominator, lhs.denominator * rhs.denominator)
    }

    public static func * (lhs: Rational, rhs: Rational) -> Rational {
        Rational(lhs.numerator * rhs.numerator, lhs.denominator * rhs.denominator)
    }

    public static func / (lhs: Rational, rhs: Rational) -> Rational {
        precondition(!rhs.isZero, "Division by zero")
        return Rational(lhs.numerator * rhs.denominator, lhs.denominator * rhs.numerator)
    }

    public static func < (lhs: Rational, rhs: Rational) -> Bool {
        lhs.numerator * rhs.denominator < rhs.numerator * lhs.denominator
    }
}

/// Hybrid exact / high-precision real number supporting `S↔D` toggling.
public enum ExactReal: Sendable, Hashable, Codable, CustomStringConvertible {
    /// Exact rational fraction, e.g. `1/3`, `42`.
    case rational(Rational)
    /// Exact rational multiple of π, e.g. `π/6`, `2π`.
    case piMultiple(Rational)
    /// Exact rational multiple of a square-free radical `coeff * √radicand` (radicand > 1).
    case radical(coeff: Rational, radicand: BigInt)
    /// Exact symbolic linear combination `rational + piCoeff·π + radCoeff·√radicand` (e.g. `(15π + 8)/10`).
    case linearCombination(rational: Rational, piCoeff: Rational, radCoeff: Rational, radicand: BigInt)
    /// General high-precision decimal fallback.
    case decimal(BigDecimal)

    public static let zero = ExactReal.rational(.zero)
    public static let one = ExactReal.rational(.one)
    public static let pi = ExactReal.piMultiple(.one)
    public static let e = ExactReal.decimal(.e)
    public static let phi = ExactReal.decimal(.phi)

    public init(_ intValue: Int) {
        self = .rational(Rational(intValue))
    }

    public init(_ decimal: BigDecimal) {
        // ponytail: integers above 1e100 stay decimal; converting materializes 10^exponent (hangs near 1e100000).
        if decimal.isInteger, decimal.exponent <= 100, let bi = decimal.bigIntValue {
            self = .rational(Rational(bi, .one))
        } else {
            self = .decimal(decimal)
        }
    }

    /// True if this value has a non-decimal exact symbolic form (fraction, π multiple, or radical).
    public var hasExactSymbolicForm: Bool {
        switch self {
        case .rational(let r): return !r.isInteger
        case .piMultiple, .radical, .linearCombination: return true
        case .decimal: return false
        }
    }

    public var isZero: Bool {
        switch self {
        case .rational(let r): return r.isZero
        case .piMultiple(let r): return r.isZero
        case .radical(let c, _): return c.isZero
        case .linearCombination(let q, let p, let r, _): return q.isZero && p.isZero && r.isZero
        case .decimal(let d): return d.isZero
        }
    }

    public var decimalValue: BigDecimal {
        switch self {
        case .rational(let r):
            return r.decimalValue
        case .piMultiple(let r):
            return r.decimalValue.multiplying(.pi)
        case .radical(let c, let rad):
            let root = BigDecimal(rad).squareRoot() ?? .zero
            return c.decimalValue.multiplying(root)
        case .linearCombination(let q, let p, let r, let rad):
            var total = q.decimalValue
            if !p.isZero {
                total = total + p.decimalValue.multiplying(.pi)
            }
            if !r.isZero && rad > .one {
                let root = BigDecimal(rad).squareRoot() ?? .zero
                total = total + r.decimalValue.multiplying(root)
            }
            return total
        case .decimal(let d):
            return d
        }
    }

    public var exactDescription: String {
        switch self {
        case .rational(let r):
            return r.description
        case .piMultiple(let r):
            if r.isZero { return "0" }
            if r == .one { return "π" }
            if r == .minusOne { return "-π" }
            if r.denominator == .one { return "\(r.numerator)π" }
            if r.numerator == .one { return "π/\(r.denominator)" }
            if r.numerator == .minusOne { return "-π/\(r.denominator)" }
            return "\(r.numerator)π/\(r.denominator)"
        case .radical(let c, let rad):
            if c.isZero { return "0" }
            if c == .one { return "√\(rad)" }
            if c == .minusOne { return "-√\(rad)" }
            if c.denominator == .one { return "\(c.numerator)√\(rad)" }
            if c.numerator == .one { return "√\(rad)/\(c.denominator)" }
            if c.numerator == .minusOne { return "-√\(rad)/\(c.denominator)" }
            return "\(c.numerator)√\(rad)/\(c.denominator)"
        case .linearCombination(let q, let p, let r, let rad):
            return Self.formatLinearCombination(rational: q, piCoeff: p, radCoeff: r, radicand: rad)
        case .decimal(let d):
            return d.description
        }
    }

    public var description: String { exactDescription }

    // MARK: - Simplification Helpers

    private static func lcmBigInt(_ a: BigInt, _ b: BigInt) -> BigInt {
        if a.isZero || b.isZero { return .one }
        let g = BigInt.gcd(a.magnitude, b.magnitude)
        return (a.magnitude / g) * b.magnitude
    }

    private static func formatLinearCombination(
        rational q: Rational,
        piCoeff p: Rational,
        radCoeff r: Rational,
        radicand rad: BigInt
    ) -> String {
        let d1 = lcmBigInt(q.denominator, p.denominator)
        let commonDen = lcmBigInt(d1, r.denominator)

        let pNum = p.numerator * (commonDen / p.denominator)
        let rNum = r.numerator * (commonDen / r.denominator)
        let qNum = q.numerator * (commonDen / q.denominator)

        var terms: [(isNeg: Bool, text: String)] = []

        if !pNum.isZero {
            let mag = pNum.magnitude
            let txt = (mag == .one) ? "π" : "\(mag)π"
            terms.append((pNum.isNegative, txt))
        }
        if !rNum.isZero && rad > .one {
            let mag = rNum.magnitude
            let txt = (mag == .one) ? "√\(rad)" : "\(mag)√\(rad)"
            terms.append((rNum.isNegative, txt))
        }
        if !qNum.isZero {
            terms.append((qNum.isNegative, "\(qNum.magnitude)"))
        }

        if terms.isEmpty { return "0" }

        var numeratorStr = ""
        for (idx, term) in terms.enumerated() {
            if idx == 0 {
                numeratorStr += term.isNeg ? "−\(term.text)" : term.text
            } else {
                numeratorStr += term.isNeg ? " − \(term.text)" : " + \(term.text)"
            }
        }

        if commonDen == .one {
            return numeratorStr
        }
        if terms.count > 1 {
            return "(\(numeratorStr))/\(commonDen)"
        }
        return "\(numeratorStr)/\(commonDen)"
    }

    private static func makeLinear(
        rational q: Rational,
        piCoeff p: Rational,
        radCoeff r: Rational,
        radicand rad: BigInt
    ) -> ExactReal {
        var finalQ = q
        var finalR = r
        var finalRad = rad

        if finalR.isZero || finalRad.isZero {
            finalR = .zero
            finalRad = .one
        } else if finalRad == .one {
            finalQ = finalQ + finalR
            finalR = .zero
        } else {
            let simp = simplifiedRadical(coeff: finalR, radicand: finalRad)
            switch simp {
            case .rational(let sr):
                finalQ = finalQ + sr
                finalR = .zero
                finalRad = .one
            case .radical(let sc, let srad):
                finalR = sc
                finalRad = srad
            default:
                break
            }
        }

        let nonZeroCount = (finalQ.isZero ? 0 : 1) + (p.isZero ? 0 : 1) + (finalR.isZero ? 0 : 1)
        if nonZeroCount == 0 { return .zero }
        if nonZeroCount == 1 {
            if !finalQ.isZero { return .rational(finalQ) }
            if !p.isZero { return .piMultiple(p) }
            return .radical(coeff: finalR, radicand: finalRad)
        }
        return .linearCombination(rational: finalQ, piCoeff: p, radCoeff: finalR, radicand: finalRad)
    }

    private var linearComponents: (q: Rational, p: Rational, r: Rational, rad: BigInt)? {
        switch self {
        case .rational(let q): return (q, .zero, .zero, .one)
        case .piMultiple(let p): return (.zero, p, .zero, .one)
        case .radical(let c, let rad): return (.zero, .zero, c, rad)
        case .linearCombination(let q, let p, let r, let rad): return (q, p, r, rad)
        case .decimal: return nil
        }
    }

    /// Simplifies `coeff * sqrt(n)` by extracting square factors up to a reasonable bound.
    public static func simplifiedRadical(coeff: Rational, radicand: BigInt) -> ExactReal {
        if coeff.isZero || radicand.isZero { return .zero }
        if radicand == .one { return .rational(coeff) }
        // Fast check if perfect square
        let root = radicand.integerSquareRoot()
        if root * root == radicand {
            return .rational(coeff * Rational(root, .one))
        }
        // Extract small prime squares (up to 1000) for clean symbolic radicals
        var outFactor = BigInt.one
        var rem = radicand
        if let remInt = rem.intValue, remInt <= 1_000_000 {
            var n = remInt
            var d = 2
            while d * d <= n {
                while n % (d * d) == 0 {
                    outFactor *= BigInt(d)
                    n /= (d * d)
                }
                d += (d == 2 ? 1 : 2)
            }
            rem = BigInt(n)
        }
        let newCoeff = coeff * Rational(outFactor, .one)
        if rem == .one { return .rational(newCoeff) }
        return .radical(coeff: newCoeff, radicand: rem)
    }

    // MARK: - Exact Arithmetic

    public static prefix func - (x: ExactReal) -> ExactReal {
        switch x {
        case .rational(let r): return .rational(-r)
        case .piMultiple(let r): return .piMultiple(-r)
        case .radical(let c, let rad): return .radical(coeff: -c, radicand: rad)
        case .linearCombination(let q, let p, let r, let rad):
            return .linearCombination(rational: -q, piCoeff: -p, radCoeff: -r, radicand: rad)
        case .decimal(let d): return .decimal(-d)
        }
    }

    public static func + (lhs: ExactReal, rhs: ExactReal) -> ExactReal {
        if lhs.isZero { return rhs }
        if rhs.isZero { return lhs }
        switch (lhs, rhs) {
        case (.rational(let a), .rational(let b)):
            return .rational(a + b)
        case (.piMultiple(let a), .piMultiple(let b)):
            let sum = a + b
            return sum.isZero ? .zero : .piMultiple(sum)
        case (.radical(let ca, let ra), .radical(let cb, let rb)) where ra == rb:
            let sum = ca + cb
            return sum.isZero ? .zero : .radical(coeff: sum, radicand: ra)
        default:
            if let a = lhs.linearComponents, let b = rhs.linearComponents {
                let compatibleRad = a.r.isZero || b.r.isZero || a.rad == b.rad
                if compatibleRad {
                    let rad = a.r.isZero ? b.rad : a.rad
                    return makeLinear(
                        rational: a.q + b.q,
                        piCoeff: a.p + b.p,
                        radCoeff: a.r + b.r,
                        radicand: rad
                    )
                }
            }
            return .decimal(lhs.decimalValue + rhs.decimalValue)
        }
    }

    public static func - (lhs: ExactReal, rhs: ExactReal) -> ExactReal {
        lhs + (-rhs)
    }

    public static func * (lhs: ExactReal, rhs: ExactReal) -> ExactReal {
        if lhs.isZero || rhs.isZero { return .zero }
        switch (lhs, rhs) {
        case (.rational(let a), .rational(let b)):
            return .rational(a * b)
        case (.rational(let a), .piMultiple(let b)), (.piMultiple(let b), .rational(let a)):
            return .piMultiple(a * b)
        case (.rational(let a), .radical(let c, let r)), (.radical(let c, let r), .rational(let a)):
            return simplifiedRadical(coeff: a * c, radicand: r)
        case (.radical(let ca, let ra), .radical(let cb, let rb)):
            return simplifiedRadical(coeff: ca * cb, radicand: ra * rb)
        case (.rational(let k), .linearCombination(let q, let p, let r, let rad)),
             (.linearCombination(let q, let p, let r, let rad), .rational(let k)):
            return makeLinear(rational: q * k, piCoeff: p * k, radCoeff: r * k, radicand: rad)
        default:
            return .decimal(lhs.decimalValue * rhs.decimalValue)
        }
    }

    public static func / (lhs: ExactReal, rhs: ExactReal) -> ExactReal? {
        if rhs.isZero { return nil }
        if lhs.isZero { return .zero }
        switch (lhs, rhs) {
        case (.rational(let a), .rational(let b)):
            return .rational(a / b)
        case (.piMultiple(let a), .rational(let b)):
            return .piMultiple(a / b)
        case (.piMultiple(let a), .piMultiple(let b)):
            return .rational(a / b)
        case (.radical(let c, let r), .rational(let b)):
            return simplifiedRadical(coeff: c / b, radicand: r)
        case (.rational(let a), .radical(let c, let r)):
            // a / (c * sqrt(r)) = (a / (c * r)) * sqrt(r)
            return simplifiedRadical(coeff: a / (c * Rational(r, .one)), radicand: r)
        case (.radical(let ca, let ra), .radical(let cb, let rb)):
            // (ca * sqrt(ra)) / (cb * sqrt(rb)) = (ca / (cb * rb)) * sqrt(ra * rb)
            return simplifiedRadical(coeff: ca / (cb * Rational(rb, .one)), radicand: ra * rb)
        case (.linearCombination(let q, let p, let r, let rad), .rational(let k)):
            return makeLinear(rational: q / k, piCoeff: p / k, radCoeff: r / k, radicand: rad)
        default:
            return .decimal(lhs.decimalValue / rhs.decimalValue)
        }
    }

    public func squareRoot() -> ExactReal? {
        if decimalValue.isNegative { return nil }
        if isZero { return .zero }
        switch self {
        case .rational(let r):
            // sqrt(num / den) = sqrt(num * den) / den
            return ExactReal.simplifiedRadical(coeff: Rational(.one, r.denominator), radicand: r.numerator * r.denominator)
        default:
            guard let root = decimalValue.squareRoot() else { return nil }
            return .decimal(root)
        }
    }

    // MARK: - Exact Special Trig Angles

    /// Returns an exact trig value if the angle is a clean multiple of 30° or 45° (in DEG/RAD/GRAD).
    public static func exactTrig(_ fn: TrigFunction, angle: ExactReal, mode: AngleMode) -> ExactReal? {
        // Normalize angle to rational degrees in [0, 360)
        let degreesRational: Rational?
        switch mode {
        case .deg:
            if case .rational(let r) = angle { degreesRational = r } else { degreesRational = nil }
        case .rad:
            if case .piMultiple(let r) = angle {
                degreesRational = r * Rational(180)
            } else if angle.isZero {
                degreesRational = .zero
            } else {
                degreesRational = nil
            }
        case .grad:
            if case .rational(let r) = angle {
                degreesRational = r * Rational(9, 10)
            } else {
                degreesRational = nil
            }
        }
        guard let deg = degreesRational, deg.isInteger, let dInt = deg.numerator.intValue else {
            return nil
        }
        let norm = ((dInt % 360) + 360) % 360
        switch fn {
        case .sin:
            return exactSinDegrees(norm)
        case .cos:
            return exactSinDegrees((norm + 90) % 360)
        case .tan:
            guard let s = exactSinDegrees(norm), let c = exactSinDegrees((norm + 90) % 360) else { return nil }
            if c.isZero { return nil } // Let caller report undefined/domain error
            return s / c
        }
    }

    private static func exactSinDegrees(_ deg: Int) -> ExactReal? {
        switch deg {
        case 0, 180: return .zero
        case 30, 150: return .rational(Rational(1, 2))
        case 45, 135: return .radical(coeff: Rational(1, 2), radicand: BigInt(2))
        case 60, 120: return .radical(coeff: Rational(1, 2), radicand: BigInt(3))
        case 90: return .one
        case 210, 330: return .rational(Rational(-1, 2))
        case 225, 315: return .radical(coeff: Rational(-1, 2), radicand: BigInt(2))
        case 240, 300: return .radical(coeff: Rational(-1, 2), radicand: BigInt(3))
        case 270: return .rational(.minusOne)
        default: return nil
        }
    }

    public enum TrigFunction: Sendable {
        case sin, cos, tan
    }
}

extension ExactReal {
    /// The simple exact form a floating-point result most likely stands for: a fraction (denominator up to 100),
    /// a fraction times π (denominator up to 12) or a fraction times a square root (√n, √3/2, 3√2), when it agrees
    /// with `x` to about 9 significant digits; nil otherwise. For numerical results (the GRAPH solver), which
    /// never carry their exact form; small denominators keep a chance match by a random decimal under 1 in 10,000.
    public static func recognize(_ x: Double) -> ExactReal? {
        // ponytail: |x| ≥ 10,000 is left alone: 9 matching digits leave too little room after the point to tell 1/3 from noise.
        guard x.isFinite, abs(x) < 1e4 else { return nil }
        let tol = 1e-9 * max(1, abs(x))
        func fraction(_ y: Double, maxDen: Int, scale: Double) -> Rational? {
            for q in 1...maxDen {
                let p = (y * Double(q)).rounded()
                if abs(p / Double(q) - y) * scale <= tol, abs(p) < 1e12 { return Rational(Int(p), q) }
            }
            return nil
        }
        if let r = fraction(x, maxDen: 100, scale: 1) { return .rational(r) }
        if let r = fraction(x / .pi, maxDen: 12, scale: .pi) { return .piMultiple(r) }
        // x² = p/q, so |x| = √(pq)/q; pull the square factor s² out of pq to leave a square-free radicand n.
        let y = x * x
        for q in 1...100 {
            let p = (y * Double(q)).rounded()
            guard p > 0, p * Double(q) <= 1e6, abs((p / Double(q)).squareRoot() - abs(x)) <= tol else { continue }
            var n = Int(p) * q, s = 1, f = 2
            while f * f <= n {
                while n % (f * f) == 0 { n /= f * f; s *= f }
                f += 1
            }
            if n == 1 { return nil }  // a rational, which the fraction check above would have found
            return .radical(coeff: Rational(x < 0 ? -s : s, q), radicand: BigInt(n))
        }
        return nil
    }
}

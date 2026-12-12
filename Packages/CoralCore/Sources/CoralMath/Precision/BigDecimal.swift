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

/// High-precision decimal floating-point number: value = significand * 10^exponent.
/// Trailing zeros in `significand` are stripped so equality is canonical.
public struct BigDecimal: Sendable, Hashable, Comparable, Codable, CustomStringConvertible, ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral {
    public static let defaultPrecision: Int = 38
    /// Largest |exponent| accepted when parsing text (keypad, algebraic input, paste).
    public static let maxEntryExponent: Int = 9999
    internal static let guardPrecision: Int = 46

    public private(set) var significand: BigInt
    public private(set) var exponent: Int

    public static let zero = BigDecimal(significand: .zero, exponent: 0)
    public static let one = BigDecimal(significand: .one, exponent: 0)
    public static let minusOne = BigDecimal(significand: .minusOne, exponent: 0)
    public static let two = BigDecimal(significand: .two, exponent: 0)
    public static let half = BigDecimal(significand: BigInt(5), exponent: -1)
    public static let ten = BigDecimal(significand: .one, exponent: 1)

    // 50-digit high-precision mathematical constants
    public static let pi = BigDecimal("3.1415926535897932384626433832795028841971693993751")!
    public static let twoPi = BigDecimal("6.2831853071795864769252867665590057683943387987502")!
    public static let halfPi = BigDecimal("1.5707963267948966192313216916397514420985846996876")!
    public static let quarterPi = BigDecimal("0.78539816339744830961566084581987572104929234984378")!
    public static let e = BigDecimal("2.71828182845904523536028747135266249775724709369996")!
    public static let ln2 = BigDecimal("0.69314718055994530941723212145817656807550013436026")!
    public static let ln10 = BigDecimal("2.30258509299404568401799145468436420760110148862877")!
    public static let phi = BigDecimal("1.61803398874989484820458683436563811772030917980576")!

    public var isZero: Bool { significand.isZero }
    public var isNegative: Bool { significand.isNegative }
    public var isPositive: Bool { significand.isPositive }

    public var magnitude: BigDecimal {
        BigDecimal(significand: significand.magnitude, exponent: exponent)
    }

    public init(significand: BigInt, exponent: Int) {
        if significand.isZero {
            self.significand = .zero
            self.exponent = 0
            return
        }
        var sig = significand
        var exp = exponent
        // Strip trailing decimal zeros in chunks for speed
        let billion = BigInt(1_000_000_000)
        while true {
            let (q, r) = sig.quotientAndRemainder(dividingBy: billion)
            if r.isZero {
                sig = q
                exp += 9
            } else {
                break
            }
        }
        while true {
            let (q, r) = sig.quotientAndRemainder(dividingBy: .ten)
            if r.isZero {
                sig = q
                exp += 1
            } else {
                break
            }
        }
        self.significand = sig
        self.exponent = exp
    }

    public init(_ value: Int) {
        self.init(significand: BigInt(value), exponent: 0)
    }

    public init(_ value: BigInt) {
        self.init(significand: value, exponent: 0)
    }

    public init(_ value: Double) {
        guard value.isFinite else {
            self = .zero
            return
        }
        if value == 0 {
            self = .zero
            return
        }
        if let parsed = BigDecimal(String(value)) {
            self = parsed
        } else {
            self = .zero
        }
    }

    public init(integerLiteral value: Int) {
        self.init(value)
    }

    public init(floatLiteral value: Double) {
        self.init(value)
    }

    public init?(_ string: String) {
        let s = string.trimmed()
        guard !s.isEmpty else { return nil }

        let parts = s.split(whereSeparator: { $0 == "e" || $0 == "E" })
        guard parts.count == 1 || parts.count == 2 else { return nil }

        var mantissaStr = String(parts[0])
        var exp = 0
        if parts.count == 2 {
            guard let parsedExp = Int(parts[1]), abs(parsedExp) <= BigDecimal.maxEntryExponent else { return nil }
            exp = parsedExp
        }

        var negative = false
        if mantissaStr.hasPrefix("-") {
            negative = true
            mantissaStr.removeFirst()
        } else if mantissaStr.hasPrefix("+") {
            mantissaStr.removeFirst()
        }
        guard !mantissaStr.isEmpty else { return nil }

        let dotParts = mantissaStr.split(separator: ".", omittingEmptySubsequences: false)
        guard dotParts.count == 1 || dotParts.count == 2 else { return nil }

        let intPart = String(dotParts[0])
        let fracPart = dotParts.count == 2 ? String(dotParts[1]) : ""
        let combined = intPart + fracPart
        guard !combined.isEmpty, combined.allSatisfy({ $0.isNumber }) else { return nil }

        exp -= fracPart.count
        guard let sig = BigInt(combined) else { return nil }
        self.init(significand: negative ? -sig : sig, exponent: exp)
    }

    public var doubleValue: Double {
        if isZero { return 0.0 }
        return Double(self.description) ?? 0.0
    }

    public var isInteger: Bool {
        if isZero { return true }
        return exponent >= 0
    }

    public var intValue: Int? {
        // Order check first: anything past 10^18 cannot fit in Int, and pow10(exponent) would be huge.
        guard isInteger, orderOfMagnitude <= 18 else { return nil }
        let val = significand * BigInt.pow10(exponent)
        return val.intValue
    }

    public var bigIntValue: BigInt? {
        guard isInteger else { return nil }
        return significand * BigInt.pow10(exponent)
    }

    /// Position of the most significant digit: floor(log10(|self|)).
    public var orderOfMagnitude: Int {
        guard !isZero else { return 0 }
        return significand.decimalDigitCount - 1 + exponent
    }

    // MARK: - Rounding & Truncation

    public func rounded(toSignificantDigits digits: Int) -> BigDecimal {
        precondition(digits >= 1)
        if isZero { return .zero }
        let totalDigits = significand.decimalDigitCount
        if totalDigits <= digits { return self }
        let drop = totalDigits - digits
        let scale = BigInt.pow10(drop)
        let (q, r) = significand.magnitude.quotientAndRemainder(dividingBy: scale)
        let twiceR = r * .two
        var roundedMag = q
        if twiceR > scale || (twiceR == scale && !q.isEven) {
            roundedMag += .one
        }
        return BigDecimal(significand: isNegative ? -roundedMag : roundedMag, exponent: exponent + drop)
    }

    public func rounded(toDecimalPlaces places: Int) -> BigDecimal {
        if isZero { return .zero }
        let targetExp = -places
        if exponent >= targetExp { return self }
        let drop = targetExp - exponent
        let scale = BigInt.pow10(drop)
        let (q, r) = significand.magnitude.quotientAndRemainder(dividingBy: scale)
        let twiceR = r * .two
        var roundedMag = q
        if twiceR >= scale {
            roundedMag += .one
        }
        return BigDecimal(significand: isNegative ? -roundedMag : roundedMag, exponent: targetExp)
    }

    public func floorValue() -> BigDecimal {
        if isInteger { return self }
        let scale = BigInt.pow10(-exponent)
        let (q, r) = significand.quotientAndRemainder(dividingBy: scale)
        if isNegative && !r.isZero {
            return BigDecimal(significand: q - .one, exponent: 0)
        }
        return BigDecimal(significand: q, exponent: 0)
    }

    public func ceilValue() -> BigDecimal {
        if isInteger { return self }
        let scale = BigInt.pow10(-exponent)
        let (q, r) = significand.quotientAndRemainder(dividingBy: scale)
        if !isNegative && !r.isZero {
            return BigDecimal(significand: q + .one, exponent: 0)
        }
        return BigDecimal(significand: q, exponent: 0)
    }

    // MARK: - Comparison

    public static func < (lhs: BigDecimal, rhs: BigDecimal) -> Bool {
        if lhs.isZero && rhs.isZero { return false }
        if lhs.isNegative != rhs.isNegative { return lhs.isNegative }
        if lhs.isZero { return rhs.isPositive }
        if rhs.isZero { return lhs.isNegative }

        let lhsOrder = lhs.orderOfMagnitude
        let rhsOrder = rhs.orderOfMagnitude
        if lhsOrder != rhsOrder {
            return lhs.isNegative ? (lhsOrder > rhsOrder) : (lhsOrder < rhsOrder)
        }
        let minExp = min(lhs.exponent, rhs.exponent)
        let lSig = lhs.significand * BigInt.pow10(lhs.exponent - minExp)
        let rSig = rhs.significand * BigInt.pow10(rhs.exponent - minExp)
        return lSig < rSig
    }

    // MARK: - Basic Arithmetic

    public static prefix func - (x: BigDecimal) -> BigDecimal {
        x.isZero ? .zero : BigDecimal(significand: -x.significand, exponent: x.exponent)
    }

    public static func + (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        lhs.adding(rhs, precision: defaultPrecision)
    }

    public static func - (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        lhs.adding(-rhs, precision: defaultPrecision)
    }

    public static func * (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        lhs.multiplying(rhs, precision: defaultPrecision)
    }

    public static func / (lhs: BigDecimal, rhs: BigDecimal) -> BigDecimal {
        lhs.dividing(by: rhs, precision: defaultPrecision)
    }

    public func adding(_ rhs: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal {
        if self.isZero { return rhs }
        if rhs.isZero { return self }
        // Guard against huge exponent gap (avoid allocating massive pow10)
        let gap = abs(self.orderOfMagnitude - rhs.orderOfMagnitude)
        if gap > precision + 10 {
            return self.orderOfMagnitude > rhs.orderOfMagnitude ? self : rhs
        }
        let minExp = min(self.exponent, rhs.exponent)
        let a = self.significand * BigInt.pow10(self.exponent - minExp)
        let b = rhs.significand * BigInt.pow10(rhs.exponent - minExp)
        return BigDecimal(significand: a + b, exponent: minExp).rounded(toSignificantDigits: precision)
    }

    public func subtracting(_ rhs: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal {
        adding(-rhs, precision: precision)
    }

    public func multiplying(_ rhs: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal {
        if self.isZero || rhs.isZero { return .zero }
        let res = BigDecimal(significand: self.significand * rhs.significand, exponent: self.exponent + rhs.exponent)
        return res.rounded(toSignificantDigits: precision)
    }

    public func dividing(by rhs: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal {
        precondition(!rhs.isZero, "Division by zero")
        if self.isZero { return .zero }
        let aDigits = self.significand.decimalDigitCount
        let bDigits = rhs.significand.decimalDigitCount
        let extra = max(0, precision + 2 + bDigits - aDigits)
        let scaledNum = self.significand.magnitude * BigInt.pow10(extra)
        let (q, r) = scaledNum.quotientAndRemainder(dividingBy: rhs.significand.magnitude)
        var mag = q
        if r * .two >= rhs.significand.magnitude {
            mag += .one
        }
        let neg = self.isNegative != rhs.isNegative
        let res = BigDecimal(significand: neg ? -mag : mag, exponent: self.exponent - rhs.exponent - extra)
        return res.rounded(toSignificantDigits: precision)
    }

    // MARK: - Formatting

    public var description: String {
        if isZero { return "0" }
        let digits = significand.magnitude.description
        let sign = isNegative ? "-" : ""
        let order = digits.count - 1 + exponent

        if order >= -6 && order < 16 {
            if exponent >= 0 {
                return sign + digits + String(repeating: "0", count: exponent)
            } else {
                let split = digits.count + exponent
                if split > 0 {
                    let idx = digits.index(digits.startIndex, offsetBy: split)
                    return sign + digits[..<idx] + "." + digits[idx...]
                } else {
                    return sign + "0." + String(repeating: "0", count: -split) + digits
                }
            }
        } else {
            let first = digits.first!
            let rest = digits.dropFirst()
            let mantissa = rest.isEmpty ? String(first) : "\(first).\(rest)"
            return "\(sign)\(mantissa)e\(order)"
        }
    }

    // MARK: - Powers & Roots

    public func integerPower(_ n: Int, precision: Int = defaultPrecision) -> BigDecimal {
        if n == 0 { return .one }
        if isZero { return n > 0 ? .zero : .zero }
        let p = precision + 6
        var base = n < 0 ? BigDecimal.one.dividing(by: self, precision: p) : self
        var exp = abs(n)
        var result = BigDecimal.one
        while exp > 0 {
            if exp & 1 == 1 {
                result = result.multiplying(base, precision: p)
            }
            exp >>= 1
            if exp > 0 {
                base = base.multiplying(base, precision: p)
            }
        }
        return result.rounded(toSignificantDigits: precision)
    }

    public func squareRoot(precision: Int = defaultPrecision) -> BigDecimal? {
        if isNegative { return nil }
        if isZero { return .zero }
        let p = precision + 4
        let sigDigits = significand.decimalDigitCount
        // We need 2 * p digits in scaled significand and an even resulting exponent
        var shift = max(0, 2 * p - sigDigits)
        if (exponent - shift) & 1 != 0 {
            shift += 1
        }
        let scaled = significand * BigInt.pow10(shift)
        let root = scaled.integerSquareRoot()
        let resExp = (exponent - shift) / 2
        return BigDecimal(significand: root, exponent: resExp).rounded(toSignificantDigits: precision)
    }

    public func cubeRoot(precision: Int = defaultPrecision) -> BigDecimal {
        if isZero { return .zero }
        let neg = isNegative
        let a = magnitude
        let p = precision + 6
        var x = BigDecimal(Libm.cbrt(a.doubleValue))
        if x.isZero { x = .one }
        let three = BigDecimal(3)
        let two = BigDecimal.two
        for _ in 0..<20 {
            let x2 = x.multiplying(x, precision: p)
            let next = two.multiplying(x, precision: p)
                .adding(a.dividing(by: x2, precision: p), precision: p)
                .dividing(by: three, precision: p)
            if next.subtracting(x, precision: p).magnitude.orderOfMagnitude < x.orderOfMagnitude - precision - 2 {
                x = next
                break
            }
            x = next
        }
        let res = x.rounded(toSignificantDigits: precision)
        return neg ? -res : res
    }

    // MARK: - Exponential & Logarithms

    public func exp(precision: Int = defaultPrecision) -> BigDecimal {
        if isZero { return .one }
        let p = precision + 8
        // Argument reduction: x = k * ln(2) + r, |r| <= ln(2)/2
        let kDec = self.dividing(by: BigDecimal.ln2, precision: 20).rounded(toDecimalPlaces: 0)
        let k = kDec.intValue ?? 0
        let r = self.subtracting(BigDecimal(k).multiplying(BigDecimal.ln2, precision: p), precision: p)

        // Taylor series: sum r^n / n!
        var sum = BigDecimal.one
        var term = BigDecimal.one
        let threshold = -(p + 2)
        for n in 1...400 {
            term = term.multiplying(r, precision: p).dividing(by: BigDecimal(n), precision: p)
            if term.isZero || term.orderOfMagnitude < threshold { break }
            sum = sum.adding(term, precision: p)
        }

        // Multiply by 2^k
        let factor = BigDecimal.two.integerPower(k, precision: p)
        return sum.multiplying(factor, precision: p).rounded(toSignificantDigits: precision)
    }

    public func ln(precision: Int = defaultPrecision) -> BigDecimal? {
        guard isPositive else { return nil }
        if self == .one { return .zero }
        let p = precision + 8

        // Scale self to m in [1, 10) via self = m * 10^k
        let k = orderOfMagnitude
        var m = BigDecimal(significand: significand, exponent: exponent - k)

        // Repeatedly take sqrt until |m - 1| < 0.02 for fast convergence
        var sqrtCount = 0
        let upperBound = BigDecimal("1.02")!
        let lowerBound = BigDecimal("0.98")!
        while m > upperBound || m < lowerBound {
            guard let next = m.squareRoot(precision: p) else { return nil }
            m = next
            sqrtCount += 1
            if sqrtCount > 20 { break }
        }

        // ln(m) = 2 * (u + u^3/3 + u^5/5 + ...) where u = (m - 1) / (m + 1)
        let u = m.subtracting(.one, precision: p).dividing(by: m.adding(.one, precision: p), precision: p)
        let u2 = u.multiplying(u, precision: p)
        var term = u
        var sum = u
        let threshold = -(p + 2)
        for n in stride(from: 3, through: 301, by: 2) {
            term = term.multiplying(u2, precision: p)
            let contrib = term.dividing(by: BigDecimal(n), precision: p)
            if contrib.isZero || contrib.orderOfMagnitude < threshold { break }
            sum = sum.adding(contrib, precision: p)
        }

        var lnM = sum.multiplying(.two, precision: p)
        if sqrtCount > 0 {
            let scale = BigDecimal(BigInt.one << sqrtCount)
            lnM = lnM.multiplying(scale, precision: p)
        }

        let res = lnM.adding(BigDecimal(k).multiplying(BigDecimal.ln10, precision: p), precision: p)
        return res.rounded(toSignificantDigits: precision)
    }

    public func log10(precision: Int = defaultPrecision) -> BigDecimal? {
        guard let l = ln(precision: precision + 6) else { return nil }
        return l.dividing(by: BigDecimal.ln10, precision: precision)
    }

    public func log2(precision: Int = defaultPrecision) -> BigDecimal? {
        guard let l = ln(precision: precision + 6) else { return nil }
        return l.dividing(by: BigDecimal.ln2, precision: precision)
    }

    public func power(_ y: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal? {
        if y.isZero { return .one }
        if isZero { return y.isPositive ? .zero : nil }
        if let intY = y.intValue, abs(intY) <= 10_000 {
            return integerPower(intY, precision: precision)
        }
        if isNegative { return nil }
        let p = precision + 8
        guard let lnx = self.ln(precision: p) else { return nil }
        return y.multiplying(lnx, precision: p).exp(precision: precision)
    }

    // MARK: - Trigonometry (Radians)

    private static func reduceAngleRadians(_ x: BigDecimal, precision p: Int) -> (r: BigDecimal, quadrant: Int) {
        // Reduce x mod (pi/2)
        let qDec = x.dividing(by: BigDecimal.halfPi, precision: max(p, x.orderOfMagnitude + p)).rounded(toDecimalPlaces: 0)
        let qBig = qDec.bigIntValue ?? .zero
        let r = x.subtracting(BigDecimal(qBig).multiplying(BigDecimal.halfPi, precision: p), precision: p)
        let rem = (qBig % BigInt(4)).intValue ?? 0
        let mod4 = ((rem % 4) + 4) % 4
        return (r, mod4)
    }

    private static func sinSeries(_ r: BigDecimal, precision p: Int) -> BigDecimal {
        let r2 = r.multiplying(r, precision: p)
        var term = r
        var sum = r
        let threshold = -(p + 2)
        for n in 1...150 {
            let denom = BigDecimal((2 * n) * (2 * n + 1))
            term = -term.multiplying(r2, precision: p).dividing(by: denom, precision: p)
            if term.isZero || term.orderOfMagnitude < threshold { break }
            sum = sum.adding(term, precision: p)
        }
        return sum
    }

    private static func cosSeries(_ r: BigDecimal, precision p: Int) -> BigDecimal {
        let r2 = r.multiplying(r, precision: p)
        var term = BigDecimal.one
        var sum = BigDecimal.one
        let threshold = -(p + 2)
        for n in 1...150 {
            let denom = BigDecimal((2 * n - 1) * (2 * n))
            term = -term.multiplying(r2, precision: p).dividing(by: denom, precision: p)
            if term.isZero || term.orderOfMagnitude < threshold { break }
            sum = sum.adding(term, precision: p)
        }
        return sum
    }

    public func sinRadians(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let (r, q) = BigDecimal.reduceAngleRadians(self, precision: p)
        let raw: BigDecimal
        switch q {
        case 0: raw = BigDecimal.sinSeries(r, precision: p)
        case 1: raw = BigDecimal.cosSeries(r, precision: p)
        case 2: raw = -BigDecimal.sinSeries(r, precision: p)
        default: raw = -BigDecimal.cosSeries(r, precision: p)
        }
        if !raw.isZero && raw.orderOfMagnitude < -(precision - 2) { return .zero }
        return raw.rounded(toSignificantDigits: precision)
    }

    public func cosRadians(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let (r, q) = BigDecimal.reduceAngleRadians(self, precision: p)
        let raw: BigDecimal
        switch q {
        case 0: raw = BigDecimal.cosSeries(r, precision: p)
        case 1: raw = -BigDecimal.sinSeries(r, precision: p)
        case 2: raw = -BigDecimal.cosSeries(r, precision: p)
        default: raw = BigDecimal.sinSeries(r, precision: p)
        }
        if !raw.isZero && raw.orderOfMagnitude < -(precision - 2) { return .zero }
        return raw.rounded(toSignificantDigits: precision)
    }

    public func tanRadians(precision: Int = defaultPrecision) -> BigDecimal? {
        let p = precision + 8
        let s = sinRadians(precision: p)
        let c = cosRadians(precision: p)
        if c.isZero { return nil }
        return s.dividing(by: c, precision: precision)
    }

    public func atanRadians(precision: Int = defaultPrecision) -> BigDecimal {
        if isZero { return .zero }
        let neg = isNegative
        var x = magnitude
        let p = precision + 8

        var inverted = false
        if x > .one {
            x = BigDecimal.one.dividing(by: x, precision: p)
            inverted = true
        }

        // Halve angle using atan(x) = 2 * atan(x / (1 + sqrt(1 + x^2))) until x < 0.05
        var reductions = 0
        let limit = BigDecimal("0.05")!
        while x > limit {
            let x2 = x.multiplying(x, precision: p)
            let denom = BigDecimal.one.adding(BigDecimal.one.adding(x2, precision: p).squareRoot(precision: p)!, precision: p)
            x = x.dividing(by: denom, precision: p)
            reductions += 1
        }

        let x2 = x.multiplying(x, precision: p)
        var term = x
        var sum = x
        let threshold = -(p + 2)
        for n in 1...150 {
            term = -term.multiplying(x2, precision: p)
            let contrib = term.dividing(by: BigDecimal(2 * n + 1), precision: p)
            if contrib.isZero || contrib.orderOfMagnitude < threshold { break }
            sum = sum.adding(contrib, precision: p)
        }

        if reductions > 0 {
            sum = sum.multiplying(BigDecimal(BigInt.one << reductions), precision: p)
        }
        if inverted {
            sum = BigDecimal.halfPi.subtracting(sum, precision: p)
        }
        let res = sum.rounded(toSignificantDigits: precision)
        return neg ? -res : res
    }

    public func asinRadians(precision: Int = defaultPrecision) -> BigDecimal? {
        if magnitude > .one { return nil }
        if self == .one { return BigDecimal.halfPi.rounded(toSignificantDigits: precision) }
        if self == .minusOne { return -BigDecimal.halfPi.rounded(toSignificantDigits: precision) }
        let p = precision + 8
        let oneMinusX2 = BigDecimal.one.subtracting(self.multiplying(self, precision: p), precision: p)
        guard let root = oneMinusX2.squareRoot(precision: p) else { return nil }
        return self.dividing(by: root, precision: p).atanRadians(precision: precision)
    }

    public func acosRadians(precision: Int = defaultPrecision) -> BigDecimal? {
        guard let a = asinRadians(precision: precision + 6) else { return nil }
        return BigDecimal.halfPi.subtracting(a, precision: precision)
    }

    public static func atan2Radians(y: BigDecimal, x: BigDecimal, precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 6
        if x.isPositive {
            return y.dividing(by: x, precision: p).atanRadians(precision: precision)
        } else if x.isNegative {
            let base = y.dividing(by: x, precision: p).atanRadians(precision: p)
            if !y.isNegative {
                return base.adding(BigDecimal.pi, precision: precision)
            } else {
                return base.subtracting(BigDecimal.pi, precision: precision)
            }
        } else {
            if y.isPositive { return BigDecimal.halfPi.rounded(toSignificantDigits: precision) }
            if y.isNegative { return -BigDecimal.halfPi.rounded(toSignificantDigits: precision) }
            return .zero
        }
    }

    // MARK: - Hyperbolic

    public func sinh(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let ex = self.exp(precision: p)
        let emx = BigDecimal.one.dividing(by: ex, precision: p)
        return ex.subtracting(emx, precision: p).dividing(by: .two, precision: precision)
    }

    public func cosh(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let ex = self.exp(precision: p)
        let emx = BigDecimal.one.dividing(by: ex, precision: p)
        return ex.adding(emx, precision: p).dividing(by: .two, precision: precision)
    }

    public func tanh(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let s = sinh(precision: p)
        let c = cosh(precision: p)
        return s.dividing(by: c, precision: precision)
    }

    public func asinh(precision: Int = defaultPrecision) -> BigDecimal {
        let p = precision + 8
        let root = self.multiplying(self, precision: p).adding(.one, precision: p).squareRoot(precision: p)!
        return self.adding(root, precision: p).ln(precision: precision) ?? .zero
    }

    public func acosh(precision: Int = defaultPrecision) -> BigDecimal? {
        guard self >= .one else { return nil }
        let p = precision + 8
        guard let root = self.multiplying(self, precision: p).subtracting(.one, precision: p).squareRoot(precision: p) else { return nil }
        return self.adding(root, precision: p).ln(precision: precision)
    }

    public func atanh(precision: Int = defaultPrecision) -> BigDecimal? {
        guard magnitude < .one else { return nil }
        let p = precision + 8
        let num = BigDecimal.one.adding(self, precision: p)
        let den = BigDecimal.one.subtracting(self, precision: p)
        guard let l = num.dividing(by: den, precision: p).ln(precision: p) else { return nil }
        return l.dividing(by: .two, precision: precision)
    }

    // MARK: - Factorial & Gamma

    public func factorial(precision: Int = defaultPrecision) -> BigDecimal? {
        if isInteger && !isNegative {
            guard let n = intValue, n <= 2000 else { return nil }
            var acc = BigInt.one
            if n >= 2 {
                for i in 2...n {
                    acc *= BigInt(i)
                }
            }
            return BigDecimal(acc).rounded(toSignificantDigits: precision)
        }
        // Non-integer: Gamma(x + 1)
        return self.adding(.one, precision: precision + 6).gamma(precision: precision)
    }

    /// Gamma function via Spouge's approximation (high precision) + reflection for x < 0.5.
    public func gamma(precision: Int = defaultPrecision) -> BigDecimal? {
        if isInteger && !isPositive { return nil } // Poles at 0, -1, -2, ...
        if isInteger, let n = intValue, n >= 1 && n <= 2000 {
            return BigDecimal(n - 1).factorial(precision: precision)
        }
        let p = precision + 8
        if self < BigDecimal.half {
            // Reflection formula: Gamma(z) = pi / (sin(pi * z) * Gamma(1 - z))
            let sinPiZ = BigDecimal.pi.multiplying(self, precision: p).sinRadians(precision: p)
            if sinPiZ.isZero { return nil }
            guard let g1mz = BigDecimal.one.subtracting(self, precision: p).gamma(precision: p) else { return nil }
            return BigDecimal.pi.dividing(by: sinPiZ.multiplying(g1mz, precision: p), precision: precision)
        }

        // Lanczos/Spouge with a = 32 gives > 38 decimal digits of accuracy
        let a = 32
        let z = self.subtracting(.one, precision: p)
        var sum = BigDecimal.two.multiplying(BigDecimal.pi, precision: p).squareRoot(precision: p)!
        var fact = BigDecimal.one
        for k in 1..<a {
            if k > 1 { fact = fact.multiplying(BigDecimal(k - 1), precision: p) }
            let aMinusK = BigDecimal(a - k)
            let halfExp = BigDecimal(k).subtracting(BigDecimal.half, precision: p)
            guard let powTerm = aMinusK.power(halfExp, precision: p) else { return nil }
            let expTerm = aMinusK.exp(precision: p)
            var ck = powTerm.multiplying(expTerm, precision: p).dividing(by: fact, precision: p)
            if (k - 1) & 1 == 1 { ck = -ck }
            let denom = z.adding(BigDecimal(k), precision: p)
            sum = sum.adding(ck.dividing(by: denom, precision: p), precision: p)
        }

        let zPlusA = z.adding(BigDecimal(a), precision: p)
        let expPower = z.adding(BigDecimal.half, precision: p)
        guard let leading = zPlusA.power(expPower, precision: p) else { return nil }
        let expFactor = (-zPlusA).exp(precision: p)
        return leading.multiplying(expFactor, precision: p).multiplying(sum, precision: p).rounded(toSignificantDigits: precision)
    }
}

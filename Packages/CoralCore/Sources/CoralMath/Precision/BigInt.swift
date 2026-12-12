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

/// Arbitrary-precision signed integer stored in little-endian base 2^32 limbs.
public struct BigInt: Sendable, Hashable, Comparable, Codable, CustomStringConvertible, ExpressibleByIntegerLiteral {
    /// Magnitude limbs in little-endian order (least significant UInt32 first). Empty means 0.
    public private(set) var limbs: [UInt32]
    /// True if negative. Always false when limbs is empty (zero is non-negative).
    public private(set) var isNegative: Bool

    public static let zero = BigInt(limbs: [], isNegative: false)
    public static let one = BigInt(limbs: [1], isNegative: false)
    public static let minusOne = BigInt(limbs: [1], isNegative: true)
    public static let two = BigInt(limbs: [2], isNegative: false)
    public static let ten = BigInt(limbs: [10], isNegative: false)

    public var isZero: Bool { limbs.isEmpty }
    public var isPositive: Bool { !isNegative && !limbs.isEmpty }
    public var isEven: Bool { limbs.isEmpty || (limbs[0] & 1) == 0 }

    public init(limbs: [UInt32], isNegative: Bool) {
        var trimmed = limbs
        while let last = trimmed.last, last == 0 {
            trimmed.removeLast()
        }
        self.limbs = trimmed
        self.isNegative = trimmed.isEmpty ? false : isNegative
    }

    public init(_ value: Int) {
        if value == 0 {
            self.limbs = []
            self.isNegative = false
        } else {
            let neg = value < 0
            let mag = value.magnitude
            let lo = UInt32(truncatingIfNeeded: mag)
            let hi = UInt32(truncatingIfNeeded: mag >> 32)
            self.limbs = hi == 0 ? [lo] : [lo, hi]
            self.isNegative = neg
        }
    }

    public init(_ value: Int64) {
        self.init(Int(value))
    }

    public init(_ value: UInt64) {
        if value == 0 {
            self.limbs = []
            self.isNegative = false
        } else {
            let lo = UInt32(truncatingIfNeeded: value)
            let hi = UInt32(truncatingIfNeeded: value >> 32)
            self.limbs = hi == 0 ? [lo] : [lo, hi]
            self.isNegative = false
        }
    }

    public init(integerLiteral value: Int) {
        self.init(value)
    }

    public init?(_ string: String, radix: Int = 10) {
        precondition(radix >= 2 && radix <= 36)
        let trimmed = string.trimmed()
        guard !trimmed.isEmpty else { return nil }

        var idx = trimmed.startIndex
        var negative = false
        if trimmed[idx] == "-" {
            negative = true
            idx = trimmed.index(after: idx)
        } else if trimmed[idx] == "+" {
            idx = trimmed.index(after: idx)
        }
        guard idx < trimmed.endIndex else { return nil }

        var result = BigInt.zero
        let base = BigInt(radix)
        var parsedAny = false
        while idx < trimmed.endIndex {
            let ch = trimmed[idx]
            idx = trimmed.index(after: idx)
            if ch == "_" { continue }
            guard let digit = Int(String(ch), radix: radix) else { return nil }
            parsedAny = true
            result = result * base + BigInt(digit)
        }
        guard parsedAny else { return nil }
        self = negative ? -result : result
    }

    public var magnitude: BigInt {
        BigInt(limbs: limbs, isNegative: false)
    }

    public var intValue: Int? {
        if limbs.isEmpty { return 0 }
        if limbs.count > 2 { return nil }
        let mag: UInt64 = limbs.count == 1 ? UInt64(limbs[0]) : (UInt64(limbs[0]) | (UInt64(limbs[1]) << 32))
        if isNegative {
            if mag == UInt64(Int.max) + 1 { return Int.min }
            guard mag <= UInt64(Int.max) else { return nil }
            return -Int(mag)
        } else {
            guard mag <= UInt64(Int.max) else { return nil }
            return Int(mag)
        }
    }

    public var doubleValue: Double {
        if limbs.isEmpty { return 0.0 }
        var acc = 0.0
        for limb in limbs.reversed() {
            acc = acc * 4294967296.0 + Double(limb)
        }
        return isNegative ? -acc : acc
    }

    public var bitWidth: Int {
        guard let last = limbs.last else { return 0 }
        return (limbs.count - 1) * 32 + (32 - last.leadingZeroBitCount)
    }

    public var decimalDigitCount: Int {
        if isZero { return 1 }
        return self.magnitude.description.count
    }

    // MARK: - Formatting

    public var description: String {
        toString(radix: 10)
    }

    public func toString(radix: Int = 10, uppercase: Bool = true) -> String {
        precondition(radix >= 2 && radix <= 36)
        if isZero { return "0" }

        if radix == 10 {
            // Fast chunked base-10^9 conversion
            let chunkBase: UInt32 = 1_000_000_000
            var temp = self.magnitude
            var chunks: [UInt32] = []
            while !temp.isZero {
                let (q, r) = BigInt.divModSmall(temp.limbs, divisor: chunkBase)
                chunks.append(r)
                temp = BigInt(limbs: q, isNegative: false)
            }
            var out = isNegative ? "-" : ""
            if let top = chunks.popLast() {
                out += String(top)
                for c in chunks.reversed() {
                    let s = String(c)
                    if s.count < 9 {
                        out += String(repeating: "0", count: 9 - s.count)
                    }
                    out += s
                }
            }
            return out
        }

        let digits = Array(uppercase ? "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ" : "0123456789abcdefghijklmnopqrstuvwxyz")
        var temp = self.magnitude
        var chars: [Character] = []
        let r32 = UInt32(radix)
        while !temp.isZero {
            let (q, r) = BigInt.divModSmall(temp.limbs, divisor: r32)
            chars.append(digits[Int(r)])
            temp = BigInt(limbs: q, isNegative: false)
        }
        if isNegative { chars.append("-") }
        return String(chars.reversed())
    }

    // MARK: - Comparison

    private static func compareMag(_ a: [UInt32], _ b: [UInt32]) -> Int {
        if a.count != b.count { return a.count < b.count ? -1 : 1 }
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            if a[i] != b[i] { return a[i] < b[i] ? -1 : 1 }
        }
        return 0
    }

    public static func < (lhs: BigInt, rhs: BigInt) -> Bool {
        if lhs.isNegative != rhs.isNegative {
            return lhs.isNegative
        }
        let cmp = compareMag(lhs.limbs, rhs.limbs)
        return lhs.isNegative ? (cmp > 0) : (cmp < 0)
    }

    // MARK: - Unary

    public static prefix func - (x: BigInt) -> BigInt {
        x.isZero ? .zero : BigInt(limbs: x.limbs, isNegative: !x.isNegative)
    }

    // MARK: - Magnitude Arithmetic

    private static func addMag(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        let n = max(a.count, b.count)
        var res = [UInt32]()
        res.reserveCapacity(n + 1)
        var carry: UInt64 = 0
        for i in 0..<n {
            let av: UInt64 = i < a.count ? UInt64(a[i]) : 0
            let bv: UInt64 = i < b.count ? UInt64(b[i]) : 0
            let sum = av + bv + carry
            res.append(UInt32(truncatingIfNeeded: sum))
            carry = sum >> 32
        }
        if carry > 0 { res.append(UInt32(truncatingIfNeeded: carry)) }
        return res
    }

    /// Assumes a >= b in magnitude.
    private static func subMag(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        var res = [UInt32]()
        res.reserveCapacity(a.count)
        var borrow: Int64 = 0
        for i in 0..<a.count {
            let av = Int64(a[i])
            let bv = i < b.count ? Int64(b[i]) : 0
            var diff = av - bv - borrow
            if diff < 0 {
                diff += 1 << 32
                borrow = 1
            } else {
                borrow = 0
            }
            res.append(UInt32(diff))
        }
        return res
    }

    private static func mulMag(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        if a.isEmpty || b.isEmpty { return [] }
        var res = Array(repeating: UInt32(0), count: a.count + b.count)
        for i in 0..<a.count {
            let ai = UInt64(a[i])
            var carry: UInt64 = 0
            for j in 0..<b.count {
                let prod = ai * UInt64(b[j]) + UInt64(res[i + j]) + carry
                res[i + j] = UInt32(truncatingIfNeeded: prod)
                carry = prod >> 32
            }
            res[i + b.count] = UInt32(truncatingIfNeeded: UInt64(res[i + b.count]) + carry)
        }
        return res
    }

    private static func divModSmall(_ a: [UInt32], divisor: UInt32) -> ([UInt32], UInt32) {
        precondition(divisor != 0, "Division by zero")
        if a.isEmpty { return ([], 0) }
        var q = Array(repeating: UInt32(0), count: a.count)
        var rem: UInt64 = 0
        let d = UInt64(divisor)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            let cur = (rem << 32) | UInt64(a[i])
            q[i] = UInt32(cur / d)
            rem = cur % d
        }
        while let last = q.last, last == 0 { q.removeLast() }
        return (q, UInt32(rem))
    }

    /// Knuth Algorithm D magnitude division: returns (quotient, remainder).
    private static func divModMag(_ uIn: [UInt32], _ vIn: [UInt32]) -> ([UInt32], [UInt32]) {
        precondition(!vIn.isEmpty, "Division by zero")
        let cmp = compareMag(uIn, vIn)
        if cmp < 0 { return ([], uIn) }
        if cmp == 0 { return ([1], []) }
        if vIn.count == 1 {
            let (q, r) = divModSmall(uIn, divisor: vIn[0])
            return (q, r == 0 ? [] : [r])
        }

        let n = vIn.count
        let m = uIn.count - n
        let shift = vIn[n - 1].leadingZeroBitCount

        // Normalize u and v so MSB of v[n-1] is 1
        var v = Array(repeating: UInt32(0), count: n)
        if shift > 0 {
            for i in stride(from: n - 1, through: 1, by: -1) {
                v[i] = (vIn[i] << shift) | (vIn[i - 1] >> (32 - shift))
            }
            v[0] = vIn[0] << shift
        } else {
            v = vIn
        }

        var u = Array(repeating: UInt32(0), count: uIn.count + 1)
        if shift > 0 {
            u[uIn.count] = uIn[uIn.count - 1] >> (32 - shift)
            for i in stride(from: uIn.count - 1, through: 1, by: -1) {
                u[i] = (uIn[i] << shift) | (uIn[i - 1] >> (32 - shift))
            }
            u[0] = uIn[0] << shift
        } else {
            for i in 0..<uIn.count { u[i] = uIn[i] }
        }

        var q = Array(repeating: UInt32(0), count: m + 1)
        let base: UInt64 = 1 << 32
        let vTop = UInt64(v[n - 1])
        let vNext = UInt64(v[n - 2])

        for j in stride(from: m, through: 0, by: -1) {
            let uTop = (UInt64(u[j + n]) << 32) | UInt64(u[j + n - 1])
            var qhat = uTop / vTop
            var rhat = uTop % vTop

            while qhat >= base || qhat * vNext > (rhat << 32) | UInt64(u[j + n - 2]) {
                qhat -= 1
                rhat += vTop
                if rhat >= base { break }
            }

            // Multiply and subtract qhat * v from u[j..j+n]
            var borrow: Int64 = 0
            for i in 0..<n {
                let p = qhat * UInt64(v[i])
                let t = Int64(u[j + i]) - Int64(p & 0xFFFF_FFFF) - borrow
                u[j + i] = UInt32(truncatingIfNeeded: t)
                borrow = Int64(p >> 32) - (t >> 32)
            }
            let t = Int64(u[j + n]) - borrow
            u[j + n] = UInt32(truncatingIfNeeded: t)

            q[j] = UInt32(truncatingIfNeeded: qhat)
            if t < 0 {
                // Add back
                q[j] &-= 1
                var carry: UInt64 = 0
                for i in 0..<n {
                    let sum = UInt64(u[j + i]) + UInt64(v[i]) + carry
                    u[j + i] = UInt32(truncatingIfNeeded: sum)
                    carry = sum >> 32
                }
                u[j + n] = UInt32(truncatingIfNeeded: UInt64(u[j + n]) + carry)
            }
        }

        // Unnormalize remainder
        var r = Array(repeating: UInt32(0), count: n)
        if shift > 0 {
            for i in 0..<(n - 1) {
                r[i] = (u[i] >> shift) | (u[i + 1] << (32 - shift))
            }
            r[n - 1] = u[n - 1] >> shift
        } else {
            for i in 0..<n { r[i] = u[i] }
        }

        while let last = q.last, last == 0 { q.removeLast() }
        while let last = r.last, last == 0 { r.removeLast() }
        return (q, r)
    }

    // MARK: - Operators

    public static func + (lhs: BigInt, rhs: BigInt) -> BigInt {
        if lhs.isNegative == rhs.isNegative {
            return BigInt(limbs: addMag(lhs.limbs, rhs.limbs), isNegative: lhs.isNegative)
        }
        let cmp = compareMag(lhs.limbs, rhs.limbs)
        if cmp == 0 { return .zero }
        if cmp > 0 {
            return BigInt(limbs: subMag(lhs.limbs, rhs.limbs), isNegative: lhs.isNegative)
        } else {
            return BigInt(limbs: subMag(rhs.limbs, lhs.limbs), isNegative: rhs.isNegative)
        }
    }

    public static func - (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs + (-rhs)
    }

    public static func * (lhs: BigInt, rhs: BigInt) -> BigInt {
        if lhs.isZero || rhs.isZero { return .zero }
        return BigInt(limbs: mulMag(lhs.limbs, rhs.limbs), isNegative: lhs.isNegative != rhs.isNegative)
    }

    public func quotientAndRemainder(dividingBy rhs: BigInt) -> (quotient: BigInt, remainder: BigInt) {
        precondition(!rhs.isZero, "Division by zero")
        let (q, r) = BigInt.divModMag(self.limbs, rhs.limbs)
        let qNeg = self.isNegative != rhs.isNegative
        let rNeg = self.isNegative
        return (BigInt(limbs: q, isNegative: qNeg), BigInt(limbs: r, isNegative: rNeg))
    }

    public static func / (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs.quotientAndRemainder(dividingBy: rhs).quotient
    }

    public static func % (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs.quotientAndRemainder(dividingBy: rhs).remainder
    }

    public static func += (lhs: inout BigInt, rhs: BigInt) { lhs = lhs + rhs }
    public static func -= (lhs: inout BigInt, rhs: BigInt) { lhs = lhs - rhs }
    public static func *= (lhs: inout BigInt, rhs: BigInt) { lhs = lhs * rhs }
    public static func /= (lhs: inout BigInt, rhs: BigInt) { lhs = lhs / rhs }

    // MARK: - Bit Shifts

    public static func << (lhs: BigInt, shift: Int) -> BigInt {
        if lhs.isZero || shift == 0 { return lhs }
        if shift < 0 { return lhs >> (-shift) }
        let limbShift = shift / 32
        let bitShift = shift % 32
        var res = Array(repeating: UInt32(0), count: limbShift)
        if bitShift == 0 {
            res.append(contentsOf: lhs.limbs)
        } else {
            var carry: UInt32 = 0
            for limb in lhs.limbs {
                res.append((limb << bitShift) | carry)
                carry = limb >> (32 - bitShift)
            }
            if carry != 0 { res.append(carry) }
        }
        return BigInt(limbs: res, isNegative: lhs.isNegative)
    }

    public static func >> (lhs: BigInt, shift: Int) -> BigInt {
        if lhs.isZero || shift == 0 { return lhs }
        if shift < 0 { return lhs << (-shift) }
        let limbShift = shift / 32
        let bitShift = shift % 32
        if limbShift >= lhs.limbs.count { return .zero }
        var res: [UInt32] = []
        res.reserveCapacity(lhs.limbs.count - limbShift)
        if bitShift == 0 {
            res.append(contentsOf: lhs.limbs[limbShift...])
        } else {
            for i in limbShift..<lhs.limbs.count {
                let lo = lhs.limbs[i] >> bitShift
                let hi = (i + 1 < lhs.limbs.count) ? (lhs.limbs[i + 1] << (32 - bitShift)) : 0
                res.append(lo | hi)
            }
        }
        return BigInt(limbs: res, isNegative: lhs.isNegative)
    }

    // MARK: - Math Helpers

    public func power(_ exponent: Int) -> BigInt {
        precondition(exponent >= 0, "BigInt exponent must be non-negative")
        if exponent == 0 { return .one }
        if isZero { return .zero }
        var result = BigInt.one
        var base = self
        var exp = exponent
        while exp > 0 {
            if exp & 1 == 1 { result *= base }
            exp >>= 1
            if exp > 0 { base *= base }
        }
        return result
    }

    public static func pow10(_ n: Int) -> BigInt {
        BigInt.ten.power(n)
    }

    public static func gcd(_ a: BigInt, _ b: BigInt) -> BigInt {
        var x = a.magnitude
        var y = b.magnitude
        while !y.isZero {
            let r = x % y
            x = y
            y = r
        }
        return x
    }

    /// Integer square root: floor(sqrt(self)) for self >= 0.
    public func integerSquareRoot() -> BigInt {
        precondition(!isNegative, "Square root of negative BigInt")
        if isZero { return .zero }
        if self < BigInt(4) { return .one }
        var x = BigInt.one << ((self.bitWidth + 1) / 2)
        while true {
            let next = (x + self / x) >> 1
            if next >= x { return x }
            x = next
        }
    }
}

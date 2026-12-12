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

/// Core scientific unary and binary mathematical operations on `CalcValue`.
public enum MathOperations {

    // MARK: - Binary Operations

    public static func add(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        if case .error = lhs { return lhs }
        if case .error = rhs { return rhs }
        switch (lhs, rhs) {
        case (.real(let a), .real(let b)):
            return .real(a + b)
        case (.complex, _), (_, .complex):
            guard let za = lhs.complexValue, let zb = rhs.complexValue else {
                return .error(.domainError("Cannot add these types"))
            }
            let sum = za + zb
            return sum.isReal ? .real(ExactReal(sum.re)) : .complex(sum)
        case (.quantity(let a), .quantity(let b)):
            guard let sum = a + b else {
                return .error(.unitMismatch("Incompatible units: \(a.unitSymbol) and \(b.unitSymbol)"))
            }
            return .quantity(sum)
        case (.integer(let a), .integer(let b)):
            return .integer(a + b)
        case (.integer(let a), .real(let r)), (.real(let r), .integer(let a)):
            guard let i = r.decimalValue.intValue else { return .error(.domainError("Expected integer")) }
            return .integer(a + BaseNInteger(signedValue: Int64(i), wordSize: a.wordSize, isSigned: a.isSigned, base: a.base))
        case (.matrix(let a), .matrix(let b)):
            guard let sum = a + b else { return .error(.dimensionMismatch("Matrix dimensions must match")) }
            return .matrix(sum)
        default:
            return .error(.domainError("Unsupported operand types"))
        }
    }

    public static func subtract(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        if case .error = lhs { return lhs }
        if case .error = rhs { return rhs }
        switch (lhs, rhs) {
        case (.real(let a), .real(let b)):
            return .real(a - b)
        case (.complex, _), (_, .complex):
            guard let za = lhs.complexValue, let zb = rhs.complexValue else {
                return .error(.domainError("Cannot subtract these types"))
            }
            let diff = za - zb
            return diff.isReal ? .real(ExactReal(diff.re)) : .complex(diff)
        case (.quantity(let a), .quantity(let b)):
            guard let diff = a - b else {
                return .error(.unitMismatch("Incompatible units: \(a.unitSymbol) and \(b.unitSymbol)"))
            }
            return .quantity(diff)
        case (.integer(let a), .integer(let b)):
            return .integer(a - b)
        case (.matrix(let a), .matrix(let b)):
            guard let diff = a - b else { return .error(.dimensionMismatch("Matrix dimensions must match")) }
            return .matrix(diff)
        default:
            return .error(.domainError("Unsupported operand types"))
        }
    }

    public static func multiply(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        if case .error = lhs { return lhs }
        if case .error = rhs { return rhs }
        switch (lhs, rhs) {
        case (.real(let a), .real(let b)):
            return .real(a * b)
        case (.complex, _), (_, .complex):
            guard let za = lhs.complexValue, let zb = rhs.complexValue else {
                return .error(.domainError("Cannot multiply these types"))
            }
            let prod = za * zb
            return prod.isReal ? .real(ExactReal(prod.re)) : .complex(prod)
        case (.quantity(let a), .quantity(let b)):
            let prod = a * b
            return prod.dimension.isDimensionless ? .real(ExactReal(prod.value)) : .quantity(prod)
        case (.quantity(let q), .real(let r)), (.real(let r), .quantity(let q)):
            return .quantity(q.scaled(by: r.decimalValue))
        case (.integer(let a), .integer(let b)):
            return .integer(a * b)
        case (.matrix(let a), .matrix(let b)):
            guard let prod = a * b else { return .error(.dimensionMismatch("Matrix multiply requires cols(A) == rows(B)")) }
            return .matrix(prod)
        case (.matrix(let m), .real(let r)), (.real(let r), .matrix(let m)):
            return .matrix(m.scaled(by: r.decimalValue))
        default:
            return .error(.domainError("Unsupported operand types"))
        }
    }

    public static func divide(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        if case .error = lhs { return lhs }
        if case .error = rhs { return rhs }
        switch (lhs, rhs) {
        case (.real(let a), .real(let b)):
            guard let q = a / b else { return .error(.divisionByZero) }
            return .real(q)
        case (.complex, _), (_, .complex):
            guard let za = lhs.complexValue, let zb = rhs.complexValue else {
                return .error(.domainError("Cannot divide these types"))
            }
            guard let q = za / zb else { return .error(.divisionByZero) }
            return q.isReal ? .real(ExactReal(q.re)) : .complex(q)
        case (.quantity(let a), .quantity(let b)):
            guard let q = a / b else { return .error(.divisionByZero) }
            return q.dimension.isDimensionless ? .real(ExactReal(q.value)) : .quantity(q)
        case (.quantity(let q), .real(let r)):
            if r.isZero { return .error(.divisionByZero) }
            return .quantity(q.scaled(by: BigDecimal.one / r.decimalValue))
        case (.integer(let a), .integer(let b)):
            guard let q = a / b else { return .error(.divisionByZero) }
            return .integer(q)
        default:
            return .error(.domainError("Unsupported operand types"))
        }
    }

    public static func power(_ base: CalcValue, _ exp: CalcValue) -> CalcValue {
        if case .error = base { return base }
        if case .error = exp { return exp }
        guard case .real(let a) = base, case .real(let b) = exp else {
            return .error(.domainError("Unsupported operand types"))
        }
        // Exact integer power for rationals
        if case .rational(let r) = a, case .rational(let e) = b, e.isInteger, let n = e.numerator.intValue, Swift.abs(n) <= 50 {
            if n == 0 { return .one }
            if r.isZero && n < 0 { return .error(.divisionByZero) }
            let absN = Swift.abs(n)
            let num = r.numerator.power(absN)
            let den = r.denominator.power(absN)
            return .real(.rational(n > 0 ? Rational(num, den) : Rational(den, num)))
        }
        // Exact square root when exponent is 1/2
        if case .rational(let e) = b, e == Rational.half {
            if let root = a.squareRoot() { return .real(root) }
            return .error(.domainError("Square root of negative number"))
        }
        guard let res = a.decimalValue.power(b.decimalValue) else {
            return .error(.domainError("Invalid power domain"))
        }
        return .real(ExactReal(res))
    }

    public static func nthRoot(_ value: CalcValue, n: CalcValue) -> CalcValue {
        if case .error = value { return value }
        if case .error = n { return n }
        guard let invN = divide(.one, n).realValue else { return .error(.divisionByZero) }
        if case .real(let a) = value, a.decimalValue.isNegative, let nInt = n.decimalValue?.intValue, nInt % 2 != 0 {
            // Odd root of negative number
            guard let magRoot = a.decimalValue.magnitude.power(invN.decimalValue) else {
                return .error(.domainError("Invalid root"))
            }
            return .real(ExactReal(-magRoot))
        }
        return power(value, .real(invN))
    }

    public static func modulo(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        if case .error = lhs { return lhs }
        if case .error = rhs { return rhs }
        guard let a = lhs.decimalValue, let b = rhs.decimalValue else {
            return .error(.domainError("Unsupported operand types"))
        }
        if b.isZero { return .error(.divisionByZero) }
        let q = (a / b).floorValue()
        return .real(ExactReal(a - q * b))
    }

    public static func combinations(_ nVal: CalcValue, _ kVal: CalcValue) -> CalcValue {
        guard let nDec = nVal.decimalValue, let kDec = kVal.decimalValue,
              let n = nDec.intValue, let k = kDec.intValue,
              n >= 0, k >= 0, k <= n, n <= 1000 else {
            return .error(.domainError("Invalid nCr arguments"))
        }
        let r = min(k, n - k)
        var result = BigInt.one
        if r > 0 {
            for i in 1...r {
                result = (result * BigInt(n - r + i)) / BigInt(i)
            }
        }
        return .real(.rational(Rational(result, .one)))
    }

    public static func permutations(_ nVal: CalcValue, _ kVal: CalcValue) -> CalcValue {
        guard let nDec = nVal.decimalValue, let kDec = kVal.decimalValue,
              let n = nDec.intValue, let k = kDec.intValue,
              n >= 0, k >= 0, k <= n, n <= 1000 else {
            return .error(.domainError("Invalid nPr arguments"))
        }
        var result = BigInt.one
        if k > 0 {
            for i in 0..<k {
                result *= BigInt(n - i)
            }
        }
        return .real(.rational(Rational(result, .one)))
    }

    // MARK: - Number Theory & Engineering Operations

    public static func gcd(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let aDec = lhs.decimalValue, let bDec = rhs.decimalValue,
              let a = aDec.intValue, let b = bDec.intValue else {
            return .error(.domainError("GCD requires integer operands"))
        }
        let g = BigInt.gcd(BigInt(Swift.abs(a)), BigInt(Swift.abs(b)))
        return .real(.rational(Rational(g, .one)))
    }

    public static func lcm(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let aDec = lhs.decimalValue, let bDec = rhs.decimalValue,
              let a = aDec.intValue, let b = bDec.intValue else {
            return .error(.domainError("LCM requires integer operands"))
        }
        if a == 0 || b == 0 { return .zero }
        let ba = BigInt(Swift.abs(a))
        let bb = BigInt(Swift.abs(b))
        let g = BigInt.gcd(ba, bb)
        let result = (ba / g) * bb
        return .real(.rational(Rational(result, .one)))
    }

    public static func hypot(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = lhs.decimalValue, let b = rhs.decimalValue else {
            return .error(.domainError("HYP requires real operands"))
        }
        let sumSq = a * a + b * b
        return sqrt(.real(ExactReal(sumSq)))
    }

    /// Percent change from `oldVal` (y) to `newVal` (x): ((x - y) / y) * 100.
    public static func percentChange(_ oldVal: CalcValue, _ newVal: CalcValue) -> CalcValue {
        guard let y = oldVal.decimalValue, let x = newVal.decimalValue else {
            return .error(.domainError("Δ% requires real operands"))
        }
        if y.isZero { return .error(.divisionByZero) }
        let res = ((x - y) / y) * BigDecimal(100)
        return .real(ExactReal(res))
    }

    public static func fibonacci(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue, let n = dec.intValue, n >= 0, n <= 1000 else {
            return .error(.domainError("FIB requires integer 0…1000"))
        }
        if n == 0 { return .zero }
        if n == 1 { return .one }
        var a = BigInt.zero
        var b = BigInt.one
        for _ in 2...n {
            let next = a + b
            a = b
            b = next
        }
        return .real(.rational(Rational(b, .one)))
    }

    public static func nextPrime(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("NEXTP requires a real number"))
        }
        if dec.isNegative || dec.orderOfMagnitude < 0 {
            return .real(.rational(Rational(BigInt(2), .one)))
        }
        // Check magnitude first: ceilValue()/intValue materialize 10^exponent, which hangs on inputs like 1e999999.
        guard dec.orderOfMagnitude <= 7, let ceiled = dec.ceilValue().intValue, ceiled <= 10_000_000 else {
            return .error(.domainError("NEXTP input too large"))
        }
        let start = max(2, ceiled)
        var candidate = start
        while !isPrimeInt(candidate) {
            candidate += 1
        }
        return .real(.rational(Rational(BigInt(candidate), .one)))
    }

    private static func isPrimeInt(_ n: Int) -> Bool {
        if n < 2 { return false }
        if n == 2 || n == 3 { return true }
        if n % 2 == 0 || n % 3 == 0 { return false }
        var i = 5
        while i * i <= n {
            if n % i == 0 || n % (i + 2) == 0 { return false }
            i += 6
        }
        return true
    }

    public static func floor(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("Floor requires a real number"))
        }
        let v = Libm.floor(dec.doubleValue)
        if v.isFinite, v >= Double(Int64.min / 2), v <= Double(Int64.max / 2) {
            return .real(.rational(Rational(BigInt(Int64(v)), .one)))
        }
        return .real(ExactReal(BigDecimal(v)))
    }

    public static func ceil(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("Ceil requires a real number"))
        }
        let v = Libm.ceil(dec.doubleValue)
        if v.isFinite, v >= Double(Int64.min / 2), v <= Double(Int64.max / 2) {
            return .real(.rational(Rational(BigInt(Int64(v)), .one)))
        }
        return .real(ExactReal(BigDecimal(v)))
    }

    public static func intPart(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("IP requires a real number"))
        }
        let v = Libm.trunc(dec.doubleValue)
        if v.isFinite, v >= Double(Int64.min / 2), v <= Double(Int64.max / 2) {
            return .real(.rational(Rational(BigInt(Int64(v)), .one)))
        }
        return .real(ExactReal(BigDecimal(v)))
    }

    public static func fracPart(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("FP requires a real number"))
        }
        let truncated = BigDecimal(Libm.trunc(dec.doubleValue))
        return .real(ExactReal(dec - truncated))
    }

    public static func round(_ x: CalcValue) -> CalcValue {
        guard let dec = x.decimalValue else {
            return .error(.domainError("RND requires a real number"))
        }
        let v = Libm.round(dec.doubleValue)
        if v.isFinite, v >= Double(Int64.min / 2), v <= Double(Int64.max / 2) {
            return .real(.rational(Rational(BigInt(Int64(v)), .one)))
        }
        return .real(ExactReal(BigDecimal(v)))
    }

    public static func randomUnit() -> CalcValue {
        let r = Double.random(in: 0..<1)
        return .real(ExactReal(BigDecimal(r)))
    }

    // MARK: - Unary Operations

    public static func negate(_ x: CalcValue) -> CalcValue {
        switch x {
        case .real(let r): return .real(-r)
        case .complex(let z): return .complex(-z)
        case .matrix(let m): return .matrix(m.scaled(by: .minusOne))
        case .quantity(let q): return .quantity(q.scaled(by: .minusOne))
        case .integer(let b): return .integer(BaseNInteger(signedValue: -b.signedValue, wordSize: b.wordSize, isSigned: b.isSigned, base: b.base))
        case .error: return x
        }
    }

    public static func abs(_ x: CalcValue) -> CalcValue {
        switch x {
        case .real(let r): return r.decimalValue.isNegative ? .real(-r) : x
        case .complex(let z): return .real(ExactReal(z.magnitude))
        case .matrix(let m): return .real(ExactReal(m.norm()))
        case .quantity(let q): return q.value.isNegative ? .quantity(q.scaled(by: .minusOne)) : x
        case .integer(let b): return .integer(BaseNInteger(signedValue: Swift.abs(b.signedValue), wordSize: b.wordSize, isSigned: b.isSigned, base: b.base))
        case .error: return x
        }
    }

    public static func conjugate(_ x: CalcValue) -> CalcValue {
        switch x {
        case .complex(let z): return .complex(z.conjugate)
        case .real: return x
        default: return .error(.domainError("Conjugate requires real or complex"))
        }
    }

    public static func realPart(_ x: CalcValue) -> CalcValue {
        switch x {
        case .complex(let z): return .real(ExactReal(z.re))
        case .real: return x
        default: return .error(.domainError("Expected complex or real"))
        }
    }

    public static func imagPart(_ x: CalcValue) -> CalcValue {
        switch x {
        case .complex(let z): return .real(ExactReal(z.im))
        case .real: return .zero
        default: return .error(.domainError("Expected complex or real"))
        }
    }

    public static func argument(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard let z = x.complexValue else { return .error(.domainError("Expected complex or real")) }
        return .real(ExactReal(z.argument(angleMode: angleMode)))
    }

    public static func toggleComplexForm(_ x: CalcValue) -> CalcValue {
        switch x {
        case .complex(var z):
            z.displayForm = (z.displayForm == .rectangular) ? .polar : .rectangular
            return .complex(z)
        case .real(let r):
            return .complex(ComplexNumber(re: r.decimalValue, im: .zero, displayForm: .polar))
        default:
            return x
        }
    }

    public static func reciprocal(_ x: CalcValue) -> CalcValue {
        divide(.one, x)
    }

    public static func square(_ x: CalcValue) -> CalcValue {
        multiply(x, x)
    }

    public static func cube(_ x: CalcValue) -> CalcValue {
        multiply(multiply(x, x), x)
    }

    public static func sqrt(_ x: CalcValue) -> CalcValue {
        switch x {
        case .real(let r):
            if let root = r.squareRoot() { return .real(root) }
            // Negative real promotes cleanly to Complex!
            let z = ComplexNumber(re: r.decimalValue, im: .zero).sqrt()
            return .complex(z)
        case .complex(let z):
            return .complex(z.sqrt())
        default:
            return x
        }
    }

    public static func cbrt(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        return .real(ExactReal(r.decimalValue.cubeRoot()))
    }

    public static func percent(_ x: CalcValue) -> CalcValue {
        divide(x, CalcValue(100))
    }

    public static func factorial(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        let dec = r.decimalValue
        if dec.isInteger && !dec.isNegative, let n = dec.intValue, n <= 500 {
            var acc = BigInt.one
            if n >= 2 {
                for i in 2...n { acc *= BigInt(i) }
            }
            return .real(.rational(Rational(acc, .one)))
        }
        guard let res = dec.factorial() else {
            return .error(.domainError("Invalid factorial domain"))
        }
        return .real(ExactReal(res))
    }

    public static func exp(_ x: CalcValue) -> CalcValue {
        switch x {
        case .real(let r):
            if r.isZero { return .one }
            return .real(.decimal(r.decimalValue.exp()))
        case .complex(let z):
            let res = z.exp()
            return res.isReal ? .real(ExactReal(res.re)) : .complex(res)
        default:
            return x
        }
    }

    public static func pow10(_ x: CalcValue) -> CalcValue {
        power(CalcValue(10), x)
    }

    public static func pow2(_ x: CalcValue) -> CalcValue {
        power(CalcValue(2), x)
    }

    public static func ln(_ x: CalcValue) -> CalcValue {
        switch x {
        case .real(let r):
            if r == .one { return .zero }
            if let res = r.decimalValue.ln() { return .real(ExactReal(res)) }
            if r.decimalValue.isNegative, let z = ComplexNumber(re: r.decimalValue, im: .zero).ln() {
                return .complex(z)
            }
            return .error(.domainError("Logarithm domain error"))
        case .complex(let z):
            guard let res = z.ln() else { return .error(.domainError("ln(0) undefined")) }
            return .complex(res)
        default:
            return x
        }
    }

    public static func log10(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        if r == .one { return .zero }
        guard let res = r.decimalValue.log10() else {
            return .error(.domainError("Logarithm domain error"))
        }
        return .real(ExactReal(res))
    }

    public static func log2(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        if r == .one { return .zero }
        guard let res = r.decimalValue.log2() else {
            return .error(.domainError("Logarithm domain error"))
        }
        return .real(ExactReal(res))
    }

    /// Logarithm of `x` to `base`. Exact when the answer is an integer n or 1/n
    /// (log₂ 8 = 3, log₈ 2 = 1/3, log₁₀ 0.001 = −3); otherwise ln x / ln base to full precision.
    public static func logBase(_ x: CalcValue, base: CalcValue) -> CalcValue {
        if case .error = x { return x }
        if case .error = base { return base }
        guard case .real(let xr) = x, case .real(let br) = base else {
            return .error(.domainError("logᵧx needs real numbers"))
        }
        let xd = xr.decimalValue, bd = br.decimalValue
        guard xd > .zero, bd > .zero, bd != .one,
              let lx = xd.ln(), let lb = bd.ln() else {
            return .error(.domainError("Logarithm domain error"))
        }
        if lx.isZero { return .zero }
        // Exactness checks: raise back with power(), which is exact for rationals up to |n| = 50.
        if let n = (lx / lb).rounded(toDecimalPlaces: 0).intValue, Swift.abs(n) <= 50,
           power(base, CalcValue(n)) == x {
            return CalcValue(n)
        }
        if let m = (lb / lx).rounded(toDecimalPlaces: 0).intValue, m != 0, Swift.abs(m) <= 50,
           power(x, CalcValue(m)) == base {
            return .real(.rational(Rational(1, m)))
        }
        return .real(ExactReal(lx / lb))
    }

    // MARK: - Trig & Inverse Trig

    public static func sin(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        if let exact = ExactReal.exactTrig(.sin, angle: r, mode: angleMode) {
            return .real(exact)
        }
        let rad = angleMode.toRadians(r.decimalValue)
        return .real(ExactReal(rad.sinRadians()))
    }

    public static func cos(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        if let exact = ExactReal.exactTrig(.cos, angle: r, mode: angleMode) {
            return .real(exact)
        }
        let rad = angleMode.toRadians(r.decimalValue)
        return .real(ExactReal(rad.cosRadians()))
    }

    public static func tan(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        // Check exact cosine == 0 for undefined tan (90°, 270°, etc.)
        if let exactCos = ExactReal.exactTrig(.cos, angle: r, mode: angleMode), exactCos.isZero {
            return .error(.domainError("Undefined tangent"))
        }
        if let exact = ExactReal.exactTrig(.tan, angle: r, mode: angleMode) {
            return .real(exact)
        }
        let rad = angleMode.toRadians(r.decimalValue)
        guard let res = rad.tanRadians() else {
            return .error(.domainError("Undefined tangent"))
        }
        return .real(ExactReal(res))
    }

    public static func asin(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        guard let rad = r.decimalValue.asinRadians() else {
            return .error(.domainError("asin domain is [-1, 1]"))
        }
        return .real(ExactReal(angleMode.fromRadians(rad)))
    }

    public static func acos(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        guard let rad = r.decimalValue.acosRadians() else {
            return .error(.domainError("acos domain is [-1, 1]"))
        }
        return .real(ExactReal(angleMode.fromRadians(rad)))
    }

    public static func atan(_ x: CalcValue, angleMode: AngleMode) -> CalcValue {
        guard case .real(let r) = x else { return x }
        let rad = r.decimalValue.atanRadians()
        return .real(ExactReal(angleMode.fromRadians(rad)))
    }

    // MARK: - Hyperbolic

    public static func sinh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        return .real(ExactReal(r.decimalValue.sinh()))
    }

    public static func cosh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        return .real(ExactReal(r.decimalValue.cosh()))
    }

    public static func tanh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        return .real(ExactReal(r.decimalValue.tanh()))
    }

    public static func asinh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        return .real(ExactReal(r.decimalValue.asinh()))
    }

    public static func acosh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        guard let res = r.decimalValue.acosh() else {
            return .error(.domainError("acosh domain is [1, ∞)"))
        }
        return .real(ExactReal(res))
    }

    public static func atanh(_ x: CalcValue) -> CalcValue {
        guard case .real(let r) = x else { return x }
        guard let res = r.decimalValue.atanh() else {
            return .error(.domainError("atanh domain is (-1, 1)"))
        }
        return .real(ExactReal(res))
    }

    // MARK: - Programmer / Bitwise Operations

    private static func toBaseN(_ x: CalcValue, wordSize: WordSize = .bits64, isSigned: Bool = true, base: NumberBase = .hex) -> BaseNInteger? {
        switch x {
        case .integer(let b): return b
        case .real(let r):
            guard let i = r.decimalValue.intValue else { return nil }
            return BaseNInteger(signedValue: Int64(i), wordSize: wordSize, isSigned: isSigned, base: base)
        default: return nil
        }
    }

    public static func bitwiseAnd(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = toBaseN(lhs), let b = toBaseN(rhs, wordSize: a.wordSize, isSigned: a.isSigned, base: a.base) else {
            return .error(.domainError("Bitwise AND requires integers"))
        }
        return .integer(a.bitwiseAnd(b))
    }

    public static func bitwiseOr(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = toBaseN(lhs), let b = toBaseN(rhs, wordSize: a.wordSize, isSigned: a.isSigned, base: a.base) else {
            return .error(.domainError("Bitwise OR requires integers"))
        }
        return .integer(a.bitwiseOr(b))
    }

    public static func bitwiseXor(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = toBaseN(lhs), let b = toBaseN(rhs, wordSize: a.wordSize, isSigned: a.isSigned, base: a.base) else {
            return .error(.domainError("Bitwise XOR requires integers"))
        }
        return .integer(a.bitwiseXor(b))
    }

    public static func bitwiseNot(_ x: CalcValue) -> CalcValue {
        guard let a = toBaseN(x) else { return .error(.domainError("Bitwise NOT requires integer")) }
        return .integer(a.bitwiseNot())
    }

    public static func shiftLeft(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = toBaseN(lhs), let count = rhs.decimalValue?.intValue else {
            return .error(.domainError("Shift requires integers"))
        }
        return .integer(a.shiftLeft(count))
    }

    public static func shiftRight(_ lhs: CalcValue, _ rhs: CalcValue) -> CalcValue {
        guard let a = toBaseN(lhs), let count = rhs.decimalValue?.intValue else {
            return .error(.domainError("Shift requires integers"))
        }
        return .integer(a.shiftRight(count))
    }

    public static func convertToBase(_ x: CalcValue, base: NumberBase, wordSize: WordSize = .bits64, isSigned: Bool = true) -> CalcValue {
        guard let b = toBaseN(x, wordSize: wordSize, isSigned: isSigned, base: base) else {
            return .error(.domainError("Cannot convert to \(base.label)"))
        }
        return .integer(BaseNInteger(rawBits: b.rawBits, wordSize: wordSize, isSigned: isSigned, base: base))
    }

    // MARK: - Unit Operations

    public static func attachUnit(_ x: CalcValue, unit: UnitDefinition) -> CalcValue {
        switch x {
        case .real(let r):
            return .quantity(UnitQuantity(value: r.decimalValue, unit: unit))
        case .quantity(let q):
            if let converted = q.converted(to: unit) {
                return .quantity(converted)
            }
            return .error(.unitMismatch("Cannot convert \(q.unitSymbol) to \(unit.symbol)"))
        default:
            return .error(.domainError("Units apply to real numbers"))
        }
    }
}

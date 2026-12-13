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

/// Angle measurement unit for trigonometric functions.
public enum AngleMode: String, Sendable, Hashable, Codable, CaseIterable {
    case deg = "DEG"
    case rad = "RAD"
    case grad = "GRAD"

    public func toRadians(_ value: BigDecimal, precision: Int = BigDecimal.defaultPrecision) -> BigDecimal {
        let p = precision + 6
        switch self {
        case .rad:
            return value
        case .deg:
            return value.multiplying(.pi, precision: p).dividing(by: BigDecimal(180), precision: precision)
        case .grad:
            return value.multiplying(.pi, precision: p).dividing(by: BigDecimal(200), precision: precision)
        }
    }

    public func fromRadians(_ radians: BigDecimal, precision: Int = BigDecimal.defaultPrecision) -> BigDecimal {
        let p = precision + 6
        switch self {
        case .rad:
            return radians
        case .deg:
            return radians.multiplying(BigDecimal(180), precision: p).dividing(by: .pi, precision: precision)
        case .grad:
            return radians.multiplying(BigDecimal(200), precision: p).dividing(by: .pi, precision: precision)
        }
    }
}

/// Number display format mode.
public enum DisplayFormat: Sendable, Hashable, Codable {
    case normal
    case fix(Int)
    case sci(Int)
    case eng(Int)

    public var label: String {
        switch self {
        case .normal: return "NORM"
        case .fix(let n): return "FIX \(n)"
        case .sci(let n): return "SCI \(n)"
        case .eng(let n): return "ENG \(n)"
        }
    }
}

/// Typed calculation domain errors.
public enum CalcError: Error, Sendable, Hashable, Codable, CustomStringConvertible {
    case divisionByZero
    case domainError(String)
    case overflow
    case syntaxError(String)
    case dimensionMismatch(String)
    case unitMismatch(String)
    case singularMatrix
    case undefinedVariable(String)
    case stackUnderflow

    public var description: String {
        switch self {
        case .divisionByZero: return "Division by zero"
        case .domainError(let msg): return msg
        case .overflow: return "Overflow"
        case .syntaxError(let msg): return "Syntax: \(msg)"
        case .dimensionMismatch(let msg): return msg
        case .unitMismatch(let msg): return msg
        case .singularMatrix: return "Singular matrix"
        case .undefinedVariable(let name): return "Undefined: \(name)"
        case .stackUnderflow: return "Stack underflow"
        }
    }
}

/// First-class unified calculator value supporting Real/Exact, Complex, Matrix, UnitQuantity, and Base-N integers.
public enum CalcValue: Sendable, Hashable, Codable, CustomStringConvertible {
    case real(ExactReal)
    case complex(ComplexNumber)
    case matrix(MatrixValue)
    case quantity(UnitQuantity)
    case integer(BaseNInteger)
    case error(CalcError)

    public static let zero = CalcValue.real(.zero)
    public static let one = CalcValue.real(.one)
    public static let pi = CalcValue.real(.pi)
    public static let e = CalcValue.real(.e)
    public static let phi = CalcValue.real(.phi)
    public static let imaginaryUnit = CalcValue.complex(.i)

    public init(_ intValue: Int) {
        self = .real(ExactReal(intValue))
    }

    public init(_ decimal: BigDecimal) {
        self = .real(ExactReal(decimal))
    }

    /// A typed number. A short decimal is exactly a fraction (1.25 = 5/4), so it stays exact and EXACT can show
    /// results like 63/6×1.25 = 105/8; one whose fraction would be unwieldy (3.14159) stays decimal, as on a Casio.
    public init?(_ decimalString: String) {
        guard let dec = BigDecimal(decimalString) else { return nil }
        if !dec.isInteger, dec.exponent < 0, dec.exponent >= -8 {
            let r = Rational(dec.significand, BigInt.pow10(-dec.exponent))
            if r.denominator <= BigInt(Self.maxTypedDenominator) { self = .real(.rational(r)); return }
        }
        self = .real(ExactReal(dec))
    }
    static let maxTypedDenominator = 10_000

    public var realValue: ExactReal? {
        if case .real(let r) = self { return r }
        return nil
    }

    public var decimalValue: BigDecimal? {
        switch self {
        case .real(let r): return r.decimalValue
        case .complex(let z): return z.isReal ? z.re : nil
        case .quantity(let q): return q.value
        case .integer(let b): return b.decimalValue
        case .matrix, .error: return nil
        }
    }

    public var complexValue: ComplexNumber? {
        switch self {
        case .complex(let z): return z
        case .real(let r): return ComplexNumber(re: r.decimalValue, im: .zero)
        default: return nil
        }
    }

    public var isError: Bool {
        if case .error = self { return true }
        return false
    }

    public var description: String {
        switch self {
        case .real(let r): return r.description
        case .complex(let z): return z.description
        case .matrix(let m): return m.description
        case .quantity(let q): return q.description
        case .integer(let b): return b.description
        case .error(let e): return "Error: \(e.description)"
        }
    }
}

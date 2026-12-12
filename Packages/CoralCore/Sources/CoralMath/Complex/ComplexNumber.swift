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

public enum ComplexDisplayForm: String, Sendable, Hashable, Codable, CaseIterable {
    case rectangular = "RECT"
    case polar = "POLAR"
}

/// First-class high-precision complex number `re + im·i`.
public struct ComplexNumber: Sendable, Hashable, Codable, CustomStringConvertible {
    public let re: BigDecimal
    public let im: BigDecimal
    public var displayForm: ComplexDisplayForm

    public static let zero = ComplexNumber(re: .zero, im: .zero)
    public static let i = ComplexNumber(re: .zero, im: .one)

    public init(re: BigDecimal, im: BigDecimal, displayForm: ComplexDisplayForm = .rectangular) {
        self.re = re
        self.im = im
        self.displayForm = displayForm
    }

    public init(r: BigDecimal, theta: BigDecimal, angleMode: AngleMode, displayForm: ComplexDisplayForm = .polar) {
        let rad = angleMode.toRadians(theta)
        self.re = r * rad.cosRadians()
        self.im = r * rad.sinRadians()
        self.displayForm = displayForm
    }

    public var isReal: Bool {
        im.isZero || im.orderOfMagnitude < -32
    }

    public var conjugate: ComplexNumber {
        ComplexNumber(re: re, im: -im, displayForm: displayForm)
    }

    public var magnitude: BigDecimal {
        (re * re + im * im).squareRoot() ?? .zero
    }

    public func argument(angleMode: AngleMode) -> BigDecimal {
        let rad = BigDecimal.atan2Radians(y: im, x: re)
        return angleMode.fromRadians(rad)
    }

    // MARK: - Arithmetic

    public static prefix func - (z: ComplexNumber) -> ComplexNumber {
        ComplexNumber(re: -z.re, im: -z.im, displayForm: z.displayForm)
    }

    public static func + (lhs: ComplexNumber, rhs: ComplexNumber) -> ComplexNumber {
        ComplexNumber(re: lhs.re + rhs.re, im: lhs.im + rhs.im, displayForm: lhs.displayForm)
    }

    public static func - (lhs: ComplexNumber, rhs: ComplexNumber) -> ComplexNumber {
        ComplexNumber(re: lhs.re - rhs.re, im: lhs.im - rhs.im, displayForm: lhs.displayForm)
    }

    public static func * (lhs: ComplexNumber, rhs: ComplexNumber) -> ComplexNumber {
        ComplexNumber(
            re: lhs.re * rhs.re - lhs.im * rhs.im,
            im: lhs.re * rhs.im + lhs.im * rhs.re,
            displayForm: lhs.displayForm
        )
    }

    public static func / (lhs: ComplexNumber, rhs: ComplexNumber) -> ComplexNumber? {
        let denom = rhs.re * rhs.re + rhs.im * rhs.im
        if denom.isZero { return nil }
        return ComplexNumber(
            re: (lhs.re * rhs.re + lhs.im * rhs.im) / denom,
            im: (lhs.im * rhs.re - lhs.re * rhs.im) / denom,
            displayForm: lhs.displayForm
        )
    }

    // MARK: - Complex Transcendentals

    public func sqrt() -> ComplexNumber {
        let r = magnitude
        if r.isZero { return .zero }
        let u = ((r + re) / BigDecimal.two).squareRoot() ?? .zero
        let vMag = ((r - re) / BigDecimal.two).squareRoot() ?? .zero
        let v = im.isNegative ? -vMag : vMag
        return ComplexNumber(re: u, im: v, displayForm: displayForm)
    }

    public func exp() -> ComplexNumber {
        let ea = re.exp()
        return ComplexNumber(
            re: ea * im.cosRadians(),
            im: ea * im.sinRadians(),
            displayForm: displayForm
        )
    }

    public func ln() -> ComplexNumber? {
        let r = magnitude
        guard let lnr = r.ln() else { return nil }
        let theta = BigDecimal.atan2Radians(y: im, x: re)
        return ComplexNumber(re: lnr, im: theta, displayForm: displayForm)
    }

    public func power(_ w: ComplexNumber) -> ComplexNumber? {
        if w.re.isZero && w.im.isZero { return ComplexNumber(re: .one, im: .zero, displayForm: displayForm) }
        if re.isZero && im.isZero { return .zero }
        guard let lnz = self.ln() else { return nil }
        return (w * lnz).exp()
    }

    public func sin() -> ComplexNumber {
        // sin(a + bi) = sin(a)cosh(b) + i·cos(a)sinh(b)
        ComplexNumber(
            re: re.sinRadians() * im.cosh(),
            im: re.cosRadians() * im.sinh(),
            displayForm: displayForm
        )
    }

    public func cos() -> ComplexNumber {
        // cos(a + bi) = cos(a)cosh(b) - i·sin(a)sinh(b)
        ComplexNumber(
            re: re.cosRadians() * im.cosh(),
            im: -(re.sinRadians() * im.sinh()),
            displayForm: displayForm
        )
    }

    public func tan() -> ComplexNumber? {
        sin() / cos()
    }

    public var description: String {
        let rStr = re.rounded(toSignificantDigits: 10).description
        let iMag = im.magnitude.rounded(toSignificantDigits: 10)
        if iMag.isZero { return rStr }
        let sign = im.isNegative ? " − " : " + "
        let iStr = iMag == .one ? "i" : "\(iMag.description)i"
        if re.isZero { return im.isNegative ? "-\(iStr)" : iStr }
        return "\(rStr)\(sign)\(iStr)"
    }
}

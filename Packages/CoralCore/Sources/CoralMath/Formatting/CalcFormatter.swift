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

/// Formats `CalcValue`, `ExactReal`, and `BigDecimal` according to DisplayFormat and exact/decimal preference.
public struct CalcFormatter: Sendable {
    public var displayFormat: DisplayFormat
    public var preferExact: Bool
    public var maxDisplayDigits: Int
    public var useThousandsSeparator: Bool
    public var useSIPrefixes: Bool

    public var angleMode: AngleMode

    public init(
        displayFormat: DisplayFormat = .normal,
        preferExact: Bool = true,
        maxDisplayDigits: Int = 12,
        useThousandsSeparator: Bool = true,
        useSIPrefixes: Bool = true,
        angleMode: AngleMode = .deg
    ) {
        self.displayFormat = displayFormat
        self.preferExact = preferExact
        self.maxDisplayDigits = maxDisplayDigits
        self.useThousandsSeparator = useThousandsSeparator
        self.useSIPrefixes = useSIPrefixes
        self.angleMode = angleMode
    }

    public func format(_ value: CalcValue) -> String {
        switch value {
        case .error(let err):
            return err.description
        case .real(let exact):
            if preferExact && exact.hasExactSymbolicForm {
                return exact.exactDescription
            }
            return formatDecimal(exact.decimalValue)
        case .complex(let z):
            return formatComplex(z)
        case .matrix(let m):
            return m.description
        case .quantity(let q):
            let num = formatDecimal(q.value)
            return q.unitSymbol.isEmpty ? num : "\(num) \(q.unitSymbol)"
        case .integer(let b):
            return b.formatted()
        }
    }

    private func formatComplex(_ z: ComplexNumber) -> String {
        if z.displayForm == .polar {
            let r = formatDecimal(z.magnitude)
            let ang = formatDecimal(z.argument(angleMode: angleMode))
            let unitSym = angleMode == .deg ? "°" : (angleMode == .grad ? "g" : " rad")
            return "\(r)∠\(ang)\(unitSym)"
        }
        let reZero = z.re.isZero || z.re.orderOfMagnitude < -32
        let imZero = z.im.isZero || z.im.orderOfMagnitude < -32
        if imZero { return formatDecimal(z.re) }
        let imMag = z.im.magnitude
        let imStr = (imMag == .one) ? "i" : "\(formatDecimal(imMag))i"
        if reZero { return z.im.isNegative ? "-\(imStr)" : imStr }
        let sign = z.im.isNegative ? " − " : " + "
        return "\(formatDecimal(z.re))\(sign)\(imStr)"
    }

    public func formatDecimal(_ value: BigDecimal) -> String {
        switch displayFormat {
        case .normal:
            return formatNormal(value)
        case .fix(let places):
            return formatFixed(value, places: max(0, min(places, 15)))
        case .sci(let places):
            return formatScientific(value, places: max(0, min(places, 15)), engineering: false)
        case .eng(let places):
            return formatScientific(value, places: max(0, min(places, 15)), engineering: true)
        }
    }

    private func formatNormal(_ value: BigDecimal) -> String {
        if value.isZero { return "0" }
        let rounded = value.rounded(toSignificantDigits: maxDisplayDigits)
        let order = rounded.orderOfMagnitude
        if order >= maxDisplayDigits || order < -4 {
            return formatScientificAuto(rounded)
        }
        return formatPlain(rounded)
    }

    private func formatPlain(_ value: BigDecimal) -> String {
        if value.isZero { return "0" }
        let sign = value.isNegative ? "-" : ""
        let digits = value.significand.magnitude.description
        let exp = value.exponent
        let intPart: String
        let fracPart: String
        if exp >= 0 {
            intPart = digits + String(repeating: "0", count: exp)
            fracPart = ""
        } else {
            let split = digits.count + exp
            if split > 0 {
                let idx = digits.index(digits.startIndex, offsetBy: split)
                intPart = String(digits[..<idx])
                fracPart = String(digits[idx...])
            } else {
                intPart = "0"
                fracPart = String(repeating: "0", count: -split) + digits
            }
        }
        let groupedInt = useThousandsSeparator ? groupDigits(intPart) : intPart
        return fracPart.isEmpty ? "\(sign)\(groupedInt)" : "\(sign)\(groupedInt).\(fracPart)"
    }

    private func formatFixed(_ value: BigDecimal, places: Int) -> String {
        let rounded = value.rounded(toDecimalPlaces: places)
        if rounded.isZero {
            return places == 0 ? "0" : "0." + String(repeating: "0", count: places)
        }
        let sign = rounded.isNegative ? "-" : ""
        let digits = rounded.significand.magnitude.description
        let exp = rounded.exponent
        let rawInt: String
        var rawFrac: String
        if exp >= 0 {
            rawInt = digits + String(repeating: "0", count: exp)
            rawFrac = ""
        } else {
            let split = digits.count + exp
            if split > 0 {
                let idx = digits.index(digits.startIndex, offsetBy: split)
                rawInt = String(digits[..<idx])
                rawFrac = String(digits[idx...])
            } else {
                rawInt = "0"
                rawFrac = String(repeating: "0", count: -split) + digits
            }
        }
        if rawFrac.count < places {
            rawFrac += String(repeating: "0", count: places - rawFrac.count)
        } else if rawFrac.count > places {
            rawFrac = String(rawFrac.prefix(places))
        }
        let groupedInt = useThousandsSeparator ? groupDigits(rawInt) : rawInt
        return places == 0 ? "\(sign)\(groupedInt)" : "\(sign)\(groupedInt).\(rawFrac)"
    }

    private func formatScientificAuto(_ value: BigDecimal) -> String {
        if value.isZero { return "0" }
        let sign = value.isNegative ? "-" : ""
        let digits = value.significand.magnitude.description
        let order = value.orderOfMagnitude
        let first = digits.first!
        let rest = digits.dropFirst()
        let mantissa = rest.isEmpty ? String(first) : "\(first).\(rest)"
        return "\(sign)\(mantissa)×10\(superscript(order))"
    }

    private func formatScientific(_ value: BigDecimal, places: Int, engineering: Bool) -> String {
        if value.isZero {
            let z = places == 0 ? "0" : "0." + String(repeating: "0", count: places)
            return "\(z)×10⁰"
        }
        let sign = value.isNegative ? "-" : ""
        let order = value.orderOfMagnitude
        let engShift: Int
        if engineering {
            engShift = ((order % 3) + 3) % 3
        } else {
            engShift = 0
        }

        let sigDigitsNeeded = max(1, 1 + engShift + places)
        let rounded = value.rounded(toSignificantDigits: sigDigitsNeeded)
        var digits = rounded.significand.magnitude.description
        // Recompute exponent if rounding carried to next power of 10
        let newOrder = rounded.orderOfMagnitude
        let finalExp: Int
        let intCount: Int
        if engineering {
            let rem = ((newOrder % 3) + 3) % 3
            intCount = 1 + rem
            finalExp = newOrder - rem
        } else {
            intCount = 1
            finalExp = newOrder
        }

        let targetLen = intCount + places
        if digits.count < targetLen {
            digits += String(repeating: "0", count: targetLen - digits.count)
        } else if digits.count > targetLen {
            digits = String(digits.prefix(targetLen))
        }
        let idx = digits.index(digits.startIndex, offsetBy: intCount)
        let intPart = String(digits[..<idx])
        let fracPart = String(digits[idx...])
        let mantissa = fracPart.isEmpty ? intPart : "\(intPart).\(fracPart)"
        if engineering && useSIPrefixes {
            if finalExp == 0 {
                return "\(sign)\(mantissa)"
            }
            if let prefix = siPrefix(for: finalExp) {
                return "\(sign)\(mantissa) \(prefix)"
            }
        }
        return "\(sign)\(mantissa)×10\(superscript(finalExp))"
    }

    private func siPrefix(for exponent: Int) -> String? {
        switch exponent {
        case -15: return "f"
        case -12: return "p"
        case -9: return "n"
        case -6: return "µ"
        case -3: return "m"
        case 3: return "k"
        case 6: return "M"
        case 9: return "G"
        case 12: return "T"
        case 15: return "P"
        default: return nil
        }
    }

    private func groupDigits(_ s: String) -> String {
        guard s.count > 3 else { return s }
        var out = ""
        let chars = Array(s)
        for (i, ch) in chars.enumerated() {
            let remaining = chars.count - i
            if i > 0 && remaining % 3 == 0 {
                out.append(",")
            }
            out.append(ch)
        }
        return out
    }

    private func superscript(_ n: Int) -> String {
        let map: [Character: Character] = [
            "-": "⁻", "0": "⁰", "1": "¹", "2": "²", "3": "³",
            "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹"
        ]
        return String(String(n).compactMap { map[$0] })
    }
}

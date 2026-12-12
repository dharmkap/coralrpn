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

public enum NumberBase: Int, Sendable, Hashable, Codable, CaseIterable {
    case bin = 2
    case oct = 8
    case dec = 10
    case hex = 16

    public var label: String {
        switch self {
        case .bin: return "BIN"
        case .oct: return "OCT"
        case .dec: return "DEC"
        case .hex: return "HEX"
        }
    }

    public var prefix: String {
        switch self {
        case .bin: return "0b"
        case .oct: return "0o"
        case .dec: return ""
        case .hex: return "0x"
        }
    }
}

public enum WordSize: Int, Sendable, Hashable, Codable, CaseIterable {
    case bits8 = 8
    case bits16 = 16
    case bits32 = 32
    case bits64 = 64

    public var mask: UInt64 {
        switch self {
        case .bits8: return 0xFF
        case .bits16: return 0xFFFF
        case .bits32: return 0xFFFF_FFFF
        case .bits64: return 0xFFFF_FFFF_FFFF_FFFF
        }
    }

    public var signBit: UInt64 {
        UInt64(1) << (rawValue - 1)
    }

    public var label: String { "\(rawValue)-bit" }
}

/// First-class Programmer / Base-N integer with configurable word size (8/16/32/64-bit)
/// and signed/unsigned semantics.
public struct BaseNInteger: Sendable, Hashable, Codable, CustomStringConvertible {
    public let rawBits: UInt64
    public var wordSize: WordSize
    public var isSigned: Bool
    public var base: NumberBase

    public init(rawBits: UInt64, wordSize: WordSize = .bits64, isSigned: Bool = true, base: NumberBase = .hex) {
        self.rawBits = rawBits & wordSize.mask
        self.wordSize = wordSize
        self.isSigned = isSigned
        self.base = base
    }

    public init(signedValue: Int64, wordSize: WordSize = .bits64, isSigned: Bool = true, base: NumberBase = .dec) {
        self.rawBits = UInt64(bitPattern: signedValue) & wordSize.mask
        self.wordSize = wordSize
        self.isSigned = isSigned
        self.base = base
    }

    public init?(_ string: String, base: NumberBase, wordSize: WordSize = .bits64, isSigned: Bool = true) {
        var clean = string.trimmed().replacing("_", with: "")
        if clean.hasPrefix("0x") || clean.hasPrefix("0X") { clean.removeFirst(2) }
        else if clean.hasPrefix("0b") || clean.hasPrefix("0B") { clean.removeFirst(2) }
        else if clean.hasPrefix("0o") || clean.hasPrefix("0O") { clean.removeFirst(2) }
        guard !clean.isEmpty else { return nil }
        if base == .dec && clean.hasPrefix("-") {
            guard let sVal = Int64(clean) else { return nil }
            self.init(signedValue: sVal, wordSize: wordSize, isSigned: isSigned, base: base)
        } else {
            guard let uVal = UInt64(clean, radix: base.rawValue) else { return nil }
            self.init(rawBits: uVal, wordSize: wordSize, isSigned: isSigned, base: base)
        }
    }

    public var signedValue: Int64 {
        let masked = rawBits & wordSize.mask
        if isSigned && (masked & wordSize.signBit) != 0 {
            let extended = masked | ~wordSize.mask
            return Int64(bitPattern: extended)
        }
        return Int64(bitPattern: masked)
    }

    public var unsignedValue: UInt64 {
        rawBits & wordSize.mask
    }

    public var decimalValue: BigDecimal {
        isSigned ? BigDecimal(BigInt(signedValue)) : BigDecimal(BigInt(unsignedValue))
    }

    // MARK: - Arithmetic (wrapping at wordSize)

    public static func + (lhs: BaseNInteger, rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: lhs.rawBits &+ rhs.rawBits, wordSize: lhs.wordSize, isSigned: lhs.isSigned, base: lhs.base)
    }

    public static func - (lhs: BaseNInteger, rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: lhs.rawBits &- rhs.rawBits, wordSize: lhs.wordSize, isSigned: lhs.isSigned, base: lhs.base)
    }

    public static func * (lhs: BaseNInteger, rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: lhs.rawBits &* rhs.rawBits, wordSize: lhs.wordSize, isSigned: lhs.isSigned, base: lhs.base)
    }

    public static func / (lhs: BaseNInteger, rhs: BaseNInteger) -> BaseNInteger? {
        if rhs.unsignedValue == 0 { return nil }
        if lhs.isSigned {
            let q = lhs.signedValue / rhs.signedValue
            return BaseNInteger(signedValue: q, wordSize: lhs.wordSize, isSigned: true, base: lhs.base)
        } else {
            let q = lhs.unsignedValue / rhs.unsignedValue
            return BaseNInteger(rawBits: q, wordSize: lhs.wordSize, isSigned: false, base: lhs.base)
        }
    }

    // MARK: - Bitwise

    public func bitwiseAnd(_ rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: rawBits & rhs.rawBits, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func bitwiseOr(_ rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: rawBits | rhs.rawBits, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func bitwiseXor(_ rhs: BaseNInteger) -> BaseNInteger {
        BaseNInteger(rawBits: rawBits ^ rhs.rawBits, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func bitwiseNot() -> BaseNInteger {
        BaseNInteger(rawBits: ~rawBits, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func shiftLeft(_ count: Int) -> BaseNInteger {
        let c = max(0, min(count, wordSize.rawValue))
        let val = c >= 64 ? 0 : (rawBits << c)
        return BaseNInteger(rawBits: val, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func shiftRight(_ count: Int) -> BaseNInteger {
        let c = max(0, min(count, wordSize.rawValue))
        if isSigned {
            let shifted = c >= 64 ? (signedValue < 0 ? -1 : 0) : (signedValue >> c)
            return BaseNInteger(signedValue: shifted, wordSize: wordSize, isSigned: true, base: base)
        } else {
            let shifted = c >= 64 ? 0 : (unsignedValue >> c)
            return BaseNInteger(rawBits: shifted, wordSize: wordSize, isSigned: false, base: base)
        }
    }

    public func rotateLeft(_ count: Int) -> BaseNInteger {
        let w = wordSize.rawValue
        let c = ((count % w) + w) % w
        if c == 0 { return self }
        let res = ((unsignedValue << c) | (unsignedValue >> (w - c))) & wordSize.mask
        return BaseNInteger(rawBits: res, wordSize: wordSize, isSigned: isSigned, base: base)
    }

    public func rotateRight(_ count: Int) -> BaseNInteger {
        rotateLeft(wordSize.rawValue - (count % wordSize.rawValue))
    }

    public func formatted(in targetBase: NumberBase? = nil) -> String {
        let b = targetBase ?? base
        switch b {
        case .dec:
            return isSigned ? String(signedValue) : String(unsignedValue)
        case .hex:
            return "0x" + String(unsignedValue, radix: 16, uppercase: true)
        case .oct:
            return "0o" + String(unsignedValue, radix: 8)
        case .bin:
            return "0b" + String(unsignedValue, radix: 2)
        }
    }

    public var description: String { formatted() }
}

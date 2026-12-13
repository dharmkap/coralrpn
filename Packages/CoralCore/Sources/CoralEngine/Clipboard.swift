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

import CoralMath

extension CalculatorEngine {
    /// Text pasted onto the display, as a value: `0x`/`0b`/`0o` prefixes, the current base, a number,
    /// or an expression. Nil when it's empty or doesn't parse (the app then shows INVALID PASTE).
    public func valueFromPaste(_ raw: String) -> CalcValue? {
        let cleaned = raw.trimmed()
            .replacing(",", with: "").replacing("−", with: "-")
            .replacing("×", with: "*").replacing("÷", with: "/")
        guard !cleaned.isEmpty else { return nil }
        for (prefix, base) in [("0x", NumberBase.hex), ("0b", .bin), ("0o", .oct)]
        where cleaned.hasPrefix(prefix) || cleaned.hasPrefix("-" + prefix) {
            if let b = BaseNInteger(cleaned, base: base, wordSize: wordSize, isSigned: isSignedBaseN) { return .integer(b) }
        }
        if numberBase != .dec, let b = BaseNInteger(cleaned, base: numberBase, wordSize: wordSize, isSigned: isSignedBaseN) {
            return .integer(b)
        }
        if let direct = CalcValue(cleaned) { return direct }
        let evaluated = AlgebraicEvaluator.evaluateString(cleaned, angleMode: angleMode, ans: currentValue, variables: variables)
        return evaluated.isError ? nil : evaluated
    }
}

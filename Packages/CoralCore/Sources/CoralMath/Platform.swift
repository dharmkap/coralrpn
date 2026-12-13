#if canImport(Darwin)
import Darwin
#elseif canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

// The few C and Foundation calls CoralCore needs, available without full Foundation. Android builds
// use FoundationEssentials, because full Foundation links ICU's 34 MB of Unicode data; these helpers
// run the same code on iOS and Android, so the two apps' output can't drift.

/// libm by name, for code where a method of the same name would shadow the C function
/// (what `Foundation.exp(x)` was used for).
public enum Libm {
    public static func exp(_ x: Double) -> Double { c_exp(x) }
    public static func log(_ x: Double) -> Double { c_log(x) }
    public static func pow(_ x: Double, _ y: Double) -> Double { c_pow(x, y) }
    public static func cbrt(_ x: Double) -> Double { c_cbrt(x) }
    public static func erf(_ x: Double) -> Double { c_erf(x) }
    public static func lgamma(_ x: Double) -> Double { c_lgamma(x) }
    public static func floor(_ x: Double) -> Double { c_floor(x) }
    public static func ceil(_ x: Double) -> Double { c_ceil(x) }
    public static func round(_ x: Double) -> Double { c_round(x) }
    public static func trunc(_ x: Double) -> Double { c_trunc(x) }
}

private func c_exp(_ x: Double) -> Double { exp(x) }
private func c_log(_ x: Double) -> Double { log(x) }
private func c_pow(_ x: Double, _ y: Double) -> Double { pow(x, y) }
private func c_cbrt(_ x: Double) -> Double { cbrt(x) }
private func c_erf(_ x: Double) -> Double { erf(x) }
private func c_lgamma(_ x: Double) -> Double { lgamma(x) }
private func c_floor(_ x: Double) -> Double { floor(x) }
private func c_ceil(_ x: Double) -> Double { ceil(x) }
private func c_round(_ x: Double) -> Double { round(x) }
private func c_trunc(_ x: Double) -> Double { trunc(x) }

/// printf-style formatting (`String(format:)` without Foundation): C's vsnprintf, so `%.4g`, `%.2f`
/// and the rest format exactly as before on both platforms. No `%@`: interpolate strings instead.
public func cFormat(_ format: String, _ args: CVarArg...) -> String {
    var buffer = [CChar](repeating: 0, count: 128)
    let needed = Int(withVaList(args) { vsnprintf(&buffer, buffer.count, format, $0) })
    if needed >= buffer.count {
        buffer = [CChar](repeating: 0, count: needed + 1)
        _ = withVaList(args) { vsnprintf(&buffer, buffer.count, format, $0) }
    }
    // vsnprintf returns the length it wrote (without the null terminator), or < 0 on an encoding error.
    let length = min(max(needed, 0), buffer.count - 1)
    return String(decoding: buffer.prefix(length).map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

extension StringProtocol {
    /// Without leading and trailing whitespace; `newlines: false` keeps line breaks, as
    /// `trimmingCharacters(in: .whitespaces)` did.
    public func trimmed(newlines: Bool = true) -> String {
        let isSpace: (Character) -> Bool = { newlines ? $0.isWhitespace : ($0.isWhitespace && !$0.isNewline) }
        guard let first = firstIndex(where: { !isSpace($0) }), let last = lastIndex(where: { !isSpace($0) }) else { return "" }
        return String(self[first...last])
    }
}

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif

// Regular expressions on Swift Regex rather than NSRegularExpression, which needs full Foundation
// (and ICU's 34 MB of data) on Android. One code path on iOS and Android. Matching follows
// NSRegularExpression's rules: simple word boundaries and Unicode-scalar (not Character) matching.
// No lookbehind: iOS 17's Regex runtime may not support it.

/// One match: the whole range and each capture group's range (nil when the group didn't take part).
struct PatternMatch {
    let range: Range<String.Index>
    let groups: [Range<String.Index>?]
    /// Group `i`, counting from 1 as NSRegularExpression does.
    subscript(_ i: Int) -> Range<String.Index>? { i < groups.count ? groups[i] : nil }
}

enum Pattern {
    static func regex(_ pattern: String, ignoreCase: Bool, dotAll: Bool) -> Regex<AnyRegexOutput>? {
        guard var r = try? Regex(pattern) else {
            assertionFailure("bad pattern \(pattern)")
            return nil
        }
        r = r.wordBoundaryKind(.simple).matchingSemantics(.unicodeScalar)
        if ignoreCase { r = r.ignoresCase() }
        if dotAll { r = r.dotMatchesNewlines() }
        return r
    }
}

extension String {
    func patternMatches(_ pattern: String, ignoreCase: Bool = false, dotAll: Bool = false) -> [PatternMatch] {
        guard let r = Pattern.regex(pattern, ignoreCase: ignoreCase, dotAll: dotAll) else { return [] }
        return matches(of: r).map { m in PatternMatch(range: m.range, groups: (0..<m.output.count).map { m.output[$0].range }) }
    }

    func firstPatternMatch(_ pattern: String, ignoreCase: Bool = false) -> PatternMatch? {
        guard let r = Pattern.regex(pattern, ignoreCase: ignoreCase, dotAll: false), let m = firstMatch(of: r) else { return nil }
        return PatternMatch(range: m.range, groups: (0..<m.output.count).map { m.output[$0].range })
    }

    func containsPattern(_ pattern: String, ignoreCase: Bool = false) -> Bool {
        guard let r = Pattern.regex(pattern, ignoreCase: ignoreCase, dotAll: false) else { return false }
        return contains(r)
    }

    /// Every match replaced with `template` (plain text: no $1 references).
    func replacingPattern(_ pattern: String, with template: String) -> String {
        guard let r = Pattern.regex(pattern, ignoreCase: false, dotAll: false) else { return self }
        return replacing(r, with: template)
    }

    /// The first case-insensitive occurrence of `phrase` (`range(of:options: .caseInsensitive)`).
    func rangeIgnoringCase(of phrase: String) -> Range<String.Index>? {
        let target = phrase.lowercased()
        var i = startIndex
        while i < endIndex {
            if let end = index(i, offsetBy: phrase.count, limitedBy: endIndex), self[i..<end].lowercased() == target { return i..<end }
            i = index(after: i)
        }
        return nil
    }
}

/// A parsed JSON value (JSONSerialization without full Foundation), for checks made before decoding.
enum JSONNode: Decodable {
    case object([String: JSONNode]), array([JSONNode]), number(Double), other

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let o = try? c.decode([String: JSONNode].self) { self = .object(o) }
        else if let a = try? c.decode([JSONNode].self) { self = .array(a) }
        else if (try? c.decode(Bool.self)) != nil { self = .other }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else { self = .other }
    }

    subscript(_ key: String) -> JSONNode? { if case .object(let o) = self { o[key] } else { nil } }
    var array: [JSONNode]? { if case .array(let a) = self { a } else { nil } }
    /// The value as an Int, if it is a whole number in Int's range.
    var int: Int? { if case .number(let n) = self, n == n.rounded(), abs(n) < 9.0e18 { Int(n) } else { nil } }
}

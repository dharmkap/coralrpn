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

/// The on-device model writes math in its prose as LaTeX ("\( \frac{4}{5} \)"), which SwiftUI's Markdown
/// shows raw. This turns it into readable plain math ("4/5") and leaves everything else alone.
public enum LaTeXText {
    public static func readable(_ text: String) -> String {
        guard text.contains("\\") || text.contains("$") else { return text }
        var out = text
        // $$…$$, \[…\], \(…\), then $…$ (no space just inside, so "$5 and $10" stays money).
        for pattern in [#"\$\$(.+?)\$\$"#, #"\\\[(.+?)\\\]"#, #"\\\((.+?)\\\)"#, #"\$([^\s$](?:[^$\n]*[^\s$])?)\$"#] {
            var rebuilt = "", cursor = out.startIndex
            for m in out.patternMatches(pattern, dotAll: true) {
                guard let inner = m[1] else { continue }
                rebuilt += out[cursor..<m.range.lowerBound] + math(String(out[inner]))
                cursor = m.range.upperBound
            }
            out = rebuilt + out[cursor...]
        }
        // LaTeX commands written without delimiters.
        if out.containsPattern(#"\\[A-Za-z]"#) {
            out = out.split(separator: "\n", omittingEmptySubsequences: false)
                .map { line in !String(line).containsPattern(#"\\[A-Za-z]"#) ? String(line) : tidy(parse(String(line))) }
                .joined(separator: "\n")
        }
        return out
    }

    static func math(_ latex: String) -> String {
        tidy(parse(latex)).trimmed(newlines: false)
    }

    static func parse(_ latex: String) -> String {
        var p = ScannedMath.LaTeX(Array(latex), display: true)
        return p.sequence(until: nil)
    }

    /// Collapses runs of spaces (not leading indentation) and spaces just inside brackets.
    static func tidy(_ s: String) -> String {
        collapseSpaces(s).replacingPattern(#"\( +"#, with: "(").replacingPattern(#" +\)"#, with: ")")
    }

    /// Runs of two or more spaces after a non-space become one space; leading indentation stays.
    private static func collapseSpaces(_ s: String) -> String {
        var out = "", run = 0, afterText = false
        for ch in s {
            if ch == " " { run += 1; continue }
            if run > 0 { out += afterText ? " " : String(repeating: " ", count: run) }
            run = 0
            out.append(ch)
            afterText = !ch.isWhitespace
        }
        if run > 0 { out += afterText ? " " : String(repeating: " ", count: run) }
        return out
    }
}

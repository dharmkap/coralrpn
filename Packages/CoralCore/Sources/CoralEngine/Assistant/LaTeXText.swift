import Foundation

/// The on-device model writes math in its prose as LaTeX ("\( \frac{4}{5} \)"), which SwiftUI's Markdown
/// shows raw. This turns it into readable plain math ("4/5") and leaves everything else alone.
public enum LaTeXText {
    public static func readable(_ text: String) -> String {
        guard text.contains("\\") || text.contains("$") else { return text }
        var out = text
        // $$…$$, \[…\], \(…\), then $…$ (no space just inside, so "$5 and $10" stays money).
        for pattern in [#"\$\$(.+?)\$\$"#, #"\\\[(.+?)\\\]"#, #"\\\((.+?)\\\)"#, #"\$([^\s$](?:[^$\n]*[^\s$])?)\$"#] {
            guard let re = try? NSRegularExpression(pattern: pattern, options: .dotMatchesLineSeparators) else { continue }
            for m in re.matches(in: out, range: NSRange(out.startIndex..., in: out)).reversed() {
                guard let whole = Range(m.range, in: out), let inner = Range(m.range(at: 1), in: out) else { continue }
                out.replaceSubrange(whole, with: math(String(out[inner])))
            }
        }
        // LaTeX commands written without delimiters.
        if out.range(of: #"\\[A-Za-z]"#, options: .regularExpression) != nil {
            out = out.split(separator: "\n", omittingEmptySubsequences: false)
                .map { line in line.range(of: #"\\[A-Za-z]"#, options: .regularExpression) == nil ? String(line) : tidy(parse(String(line))) }
                .joined(separator: "\n")
        }
        return out
    }

    static func math(_ latex: String) -> String {
        tidy(parse(latex)).trimmingCharacters(in: .whitespaces)
    }

    static func parse(_ latex: String) -> String {
        var p = ScannedMath.LaTeX(Array(latex), display: true)
        return p.sequence(until: nil)
    }

    /// Collapses runs of spaces (not leading indentation) and spaces just inside brackets.
    static func tidy(_ s: String) -> String {
        s.replacingOccurrences(of: #"(?<=\S) {2,}"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\( +"#, with: "(", options: .regularExpression)
            .replacingOccurrences(of: #" +\)"#, with: ")", options: .regularExpression)
    }
}

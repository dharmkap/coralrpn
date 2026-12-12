import Foundation

/// Turns what the math scanner read (Vision OCR lines, or the on-device model's transcription)
/// into one line the algebraic evaluator accepts. Shared with Android.
public enum ScannedMath {
    /// One OCR line with its box, normalized 0...1 with the origin at the bottom left (Vision's convention).
    public struct Line: Sendable, Equatable {
        public var text: String
        public var minX, maxX, minY, maxY: Double
        public init(text: String, minX: Double, maxX: Double, minY: Double, maxY: Double) {
            self.text = text; self.minX = minX; self.maxX = maxX; self.minY = minY; self.maxY = maxY
        }
        var midY: Double { (minY + maxY) / 2 }
    }

    /// OCR reads a stacked fraction as two separate lines; put them back together as `(top)/(bottom)`.
    /// Other layouts are read top to bottom, left to right.
    // ponytail: only a single two-line fraction is rebuilt; nested fractions, radicals and exponents need the model path.
    public static func expression(from lines: [Line]) -> String {
        if lines.count == 2 {
            let (top, bottom) = lines[0].midY >= lines[1].midY ? (lines[0], lines[1]) : (lines[1], lines[0])
            let stacked = top.minY >= bottom.maxY && top.minX < bottom.maxX && bottom.minX < top.maxX
            if stacked { return "(\(clean(top.text)))/(\(clean(bottom.text)))" }
        }
        let ordered = lines.sorted { a, b in
            let sameRow = abs(a.midY - b.midY) < min(a.maxY - a.minY, b.maxY - b.minY) / 2
            return sameRow ? a.minX < b.minX : a.midY > b.midY
        }
        return clean(ordered.map(\.text).joined(separator: " "))
    }

    /// The model's transcription (it answers in LaTeX), as calculator syntax.
    public static func cleanModelOutput(_ s: String) -> String {
        var out = s.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "`$")))
        for wrapper in [#"\["#, #"\]"#, #"\("#, #"\)"#] { out = out.replacingOccurrences(of: wrapper, with: "") }
        out = out.trimmingCharacters(in: .whitespacesAndNewlines)
        if out.hasSuffix("=") { out.removeLast() }
        var latex = LaTeX(Array(out))
        return clean(NaturalLanguageSolver.normalizeModelMath(latex.sequence(until: nil)))
    }

    /// Just enough LaTeX for one written expression: \frac, \sqrt[n], ^{}, \pi, \times, \cdot, \div,
    /// \left/\right and function names. Whitespace is dropped. Unknown commands lose their backslash.
    private struct LaTeX {
        let c: [Character]
        var i = 0
        init(_ c: [Character]) { self.c = c }

        static let functions: [String: String] = [
            "sin": "sin", "cos": "cos", "tan": "tan", "arcsin": "asin", "arccos": "acos", "arctan": "atan",
            "sinh": "sinh", "cosh": "cosh", "tanh": "tanh", "ln": "ln", "log": "log", "exp": "exp",
        ]
        static let dropped: Set<String> = ["left", "right", "big", "Big", "bigl", "bigr", "Bigl", "Bigr", "displaystyle", ",", ";", ":", "!", " "]

        mutating func skipSpace() { while i < c.count, c[i].isWhitespace { i += 1 } }

        mutating func sequence(until end: Character?) -> String {
            var out = ""
            while true {
                skipSpace()
                guard i < c.count else { return out }
                if let end, c[i] == end { i += 1; return out }
                out += piece()
            }
        }

        /// One argument: a {group}, one command, or one character. Returned without wrapping parentheses.
        mutating func argument() -> String {
            skipSpace()
            guard i < c.count else { return "" }
            if c[i] == "{" { i += 1; return sequence(until: "}") }
            return piece()
        }

        mutating func piece() -> String {
            let ch = c[i]
            i += 1
            switch ch {
            case "{": return "(" + sequence(until: "}") + ")"
            case "^": return "^(" + argument() + ")"
            case "_": _ = argument(); return ""          // subscripts carry no value here
            case "\\": return command()
            default: return String(ch)
            }
        }

        mutating func command() -> String {
            guard i < c.count else { return "" }
            var name = ""
            if c[i].isLetter {
                while i < c.count, c[i].isLetter { name.append(c[i]); i += 1 }
            } else {
                name = String(c[i]); i += 1
            }
            switch name {
            case "frac", "dfrac", "tfrac": return "(" + argument() + ")/(" + argument() + ")"
            case "sqrt":
                skipSpace()
                if i < c.count, c[i] == "[" {
                    i += 1
                    let n = sequence(until: "]")
                    return "(" + argument() + ")^(1/(" + n + "))"
                }
                return "sqrt(" + argument() + ")"
            case "pi": return "π"
            case "times", "cdot", "ast": return "*"
            case "div": return "/"
            case "{": return "("
            case "}": return ")"
            default:
                if Self.dropped.contains(name) { return "" }
                if let fn = Self.functions[name] {
                    skipSpace()
                    // "\sin(x)" carries its own brackets; "\sin x" and "\sin{x}" get them here.
                    if i < c.count, c[i] == "(" { return fn }
                    return fn + "(" + argument() + ")"
                }
                return name
            }
        }
    }

    /// Vision's text recognizer sometimes picks Cyrillic look-alikes ("Зе" for "3e"); Cyrillic never belongs in an expression.
    static let lookAlikes: [Character: Character] = [
        "З": "3", "з": "3", "О": "0", "о": "0", "б": "6", "е": "e", "х": "x", "Х": "x", "с": "c", "а": "a", "р": "p",
    ]

    static func clean(_ raw: String) -> String {
        String(raw.map { lookAlikes[$0] ?? $0 })
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "=", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

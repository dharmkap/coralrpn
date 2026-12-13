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
        // A written "=" often comes back as a line of its own; it isn't part of the expression.
        let lines = lines.map { Line(text: ocrSymbols($0.text), minX: $0.minX, maxX: $0.maxX, minY: $0.minY, maxY: $0.maxY) }
            .filter { !clean($0.text).isEmpty }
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
        var out = { () -> String in
            // Trim whitespace and stray ` and $ from both ends.
            let keep: (Character) -> Bool = { !($0.isWhitespace || $0 == "`" || $0 == "$") }
            guard let a = s.firstIndex(where: keep), let b = s.lastIndex(where: keep) else { return "" }
            return String(s[a...b])
        }()
        for wrapper in [#"\["#, #"\]"#, #"\("#, #"\)"#] { out = out.replacing(wrapper, with: "") }
        out = out.trimmed()
        if out.hasSuffix("=") { out.removeLast() }
        var latex = LaTeX(Array(out))
        return clean(NaturalLanguageSolver.normalizeModelMath(latex.sequence(until: nil)))
    }

    /// Just enough LaTeX for one written expression: \frac, \sqrt[n], ^{}, \pi, \times, \cdot, \div,
    /// \left/\right and function names. Whitespace is dropped. Unknown commands lose their backslash.
    /// With `display`, it writes readable math for prose instead (4/5, √2, x², ×, ≈; spaces kept): see LaTeXText.
    struct LaTeX {
        let c: [Character]
        let display: Bool
        var i = 0
        init(_ c: [Character], display: Bool = false) { self.c = c; self.display = display }

        static let symbols: [String: String] = [
            "le": "≤", "leq": "≤", "ge": "≥", "geq": "≥", "ne": "≠", "neq": "≠", "approx": "≈", "pm": "±",
            "infty": "∞", "to": "→", "rightarrow": "→", "Rightarrow": "⇒", "leftrightarrow": "↔", "Leftrightarrow": "⇔", "leftarrow": "←", "angle": "∠", "cdots": "⋯", "ldots": "…", "dots": "…",
            "circ": "°", "degree": "°", "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "Delta": "Δ",
            "theta": "θ", "lambda": "λ", "mu": "μ", "sigma": "σ", "Sigma": "Σ", "phi": "φ", "omega": "ω",
            "%": "%", "$": "$", "&": "&", "#": "#",
        ]
        static let superscripts: [Character: Character] = [
            "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
            "+": "⁺", "-": "⁻", "−": "⁻", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ", "x": "ˣ", "y": "ʸ", "°": "°",
        ]
        static let subscripts: [Character: Character] = [
            "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        ]

        /// Small enough to stand without brackets after / or √.
        static func bracketed(_ s: String) -> String {
            let t = s.trimmed(newlines: false)
            return t.contains(where: { " +-−×÷/=".contains($0) }) ? "(" + t + ")" : t
        }

        static func mapped(_ s: String, _ table: [Character: Character]) -> String? {
            let t = s.trimmed(newlines: false)
            guard !t.isEmpty else { return nil }
            var out = ""
            for ch in t { guard let m = table[ch] else { return nil }; out.append(m) }
            return out
        }

        static let functions: [String: String] = [
            "sin": "sin", "cos": "cos", "tan": "tan", "arcsin": "asin", "arccos": "acos", "arctan": "atan",
            "sinh": "sinh", "cosh": "cosh", "tanh": "tanh", "ln": "ln", "log": "log", "exp": "exp",
        ]
        static let dropped: Set<String> = ["left", "right", "big", "Big", "bigl", "bigr", "Bigl", "Bigr", "displaystyle", ",", ";", ":", "!", " "]

        mutating func skipSpace() { while i < c.count, c[i].isWhitespace { i += 1 } }

        mutating func sequence(until end: Character?) -> String {
            var out = ""
            while true {
                if !display { skipSpace() }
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
            case "{": return display ? sequence(until: "}") : "(" + sequence(until: "}") + ")"
            case "^":
                let a = argument()
                guard display else { return "^(" + a + ")" }
                return Self.mapped(a, Self.superscripts) ?? "^" + Self.bracketed(a)
            case "_":
                let a = argument()
                guard display else { return "" }          // subscripts carry no value in an expression
                return Self.mapped(a, Self.subscripts) ?? "_" + a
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
            if display {
                switch name {
                case "frac", "dfrac", "tfrac":
                    let a = argument(), b = argument()
                    return Self.bracketed(a) + "/" + Self.bracketed(b)
                case "sqrt":
                    skipSpace()
                    var index = ""
                    if i < c.count, c[i] == "[" {
                        i += 1
                        let n = sequence(until: "]")
                        index = Self.mapped(n, Self.superscripts) ?? n
                    }
                    return index + "√" + Self.bracketed(argument())
                case "times", "cdot", "ast": return "×"
                case "div": return "÷"
                case "text", "textrm", "mathrm", "textbf", "mathbf", "textit", "operatorname": return argument()
                case ",", ";", ":", " ", "quad", "qquad", "\\": return " "
                default:
                    if let sym = Self.symbols[name] { return sym }
                }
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
                    if display { return name }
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

    /// Text OCR has no math symbols: π comes back as Cyrillic т, √ as V (before a digit or bracket).
    static func ocrSymbols(_ s: String) -> String {
        let c = Array(s)
        return String(c.indices.map { i -> Character in
            if c[i] == "т" { return "π" }
            if c[i] == "V", i + 1 < c.count, c[i + 1].isNumber || c[i + 1] == "(" { return "√" }
            return c[i]
        })
    }

    static func clean(_ raw: String) -> String {
        String(raw.map { lookAlikes[$0] ?? $0 })
            .replacing("×", with: "*")
            .replacing("÷", with: "/")
            .replacing("−", with: "-")
            .replacing("–", with: "-")
            .replacing("—", with: "-")
            .replacing("=", with: "")
            .trimmed()
    }
}

import SwiftUI

/// Renders mathematical strings (exact fractions like `3/4`, `π/2`, `√2/2`, and inline powers like `2^10`)
/// with natural textbook typography: stacked horizontal fractions and raised superscript exponents.
struct MathPrettyView: View {
    let text: String
    let fontSize: CGFloat
    let weight: Font.Weight
    let color: Color

    var body: some View {
        if let frac = parseTopLevelFraction(text) {
            HStack(spacing: 3) {
                if frac.isNegative {
                    Text("−")
                        .font(.system(size: fontSize * 0.85, weight: weight, design: .monospaced))
                        .foregroundStyle(color)
                }
                VStack(spacing: 1.5) {
                    inlineExpression(frac.numerator, size: max(fontSize * 0.56, 11))
                    Rectangle()
                        .fill(color)
                        .frame(height: max(fontSize * 0.045, 1.25))
                        .frame(minWidth: max(CGFloat(max(frac.numerator.count, frac.denominator.count)) * fontSize * 0.34, 16))
                    inlineExpression(frac.denominator, size: max(fontSize * 0.56, 11))
                }
                .fixedSize(horizontal: true, vertical: false)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.45)
        } else {
            inlineExpression(text, size: fontSize)
                .lineLimit(1)
                .minimumScaleFactor(0.45)
        }
    }

    // MARK: - Inline Superscript Exponent Renderer

    @ViewBuilder
    private func inlineExpression(_ raw: String, size: CGFloat) -> some View {
        let segments = parseExponentSegments(raw)
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                if seg.isExponent {
                    Text(seg.text)
                        .font(.system(size: max(size * 0.62, 9), weight: weight, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(color)
                        .baselineOffset(size * 0.34)
                } else {
                    Text(seg.text)
                        .font(.system(size: size, weight: weight, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(color)
                }
            }
        }
    }

    // MARK: - Lightweight Parsers

    private struct TopLevelFraction {
        let isNegative: Bool
        let numerator: String
        let denominator: String
    }

    /// Recognizes a clean single fraction such as `3/4`, `-15/4`, `π/2`, `√2/2`, `(15π + 8)/10`.
    private func parseTopLevelFraction(_ s: String) -> TopLevelFraction? {
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty,
              !trimmed.contains(","),
              !trimmed.contains("∠"),
              !trimmed.contains("[") else {
            return nil
        }

        var body = trimmed
        var negative = false
        if body.hasPrefix("-") || body.hasPrefix("−") {
            negative = true
            body.removeFirst()
        }

        // Must contain exactly one '/' at parenthesis depth 0, and no top-level '+' or ' ' outside parens
        var slashIndex: String.Index? = nil
        var depth = 0
        for idx in body.indices {
            let ch = body[idx]
            if ch == "(" { depth += 1 }
            else if ch == ")" { depth = max(0, depth - 1) }
            else if depth == 0 {
                if ch == "/" {
                    if slashIndex != nil { return nil }
                    slashIndex = idx
                } else if ch == "+" || ch == " " {
                    return nil
                }
            }
        }

        guard let sIdx = slashIndex else { return nil }
        var num = String(body[..<sIdx])
        var den = String(body[body.index(after: sIdx)...])
        // Strip redundant outer parentheses on stacked numerator/denominator
        if num.hasPrefix("(") && num.hasSuffix(")") {
            num = String(num.dropFirst().dropLast())
        }
        if den.hasPrefix("(") && den.hasSuffix(")") {
            den = String(den.dropFirst().dropLast())
        }
        guard !num.isEmpty, !den.isEmpty else { return nil }
        return TopLevelFraction(isNegative: negative, numerator: num, denominator: den)
    }

    private struct TextSegment {
        let text: String
        let isExponent: Bool
    }

    /// Converts `a^b` and `a^(expr)` into raised superscript segments.
    private func parseExponentSegments(_ s: String) -> [TextSegment] {
        guard s.contains("^") else {
            return [TextSegment(text: s, isExponent: false)]
        }

        var result: [TextSegment] = []
        let chars = Array(s)
        var i = 0
        var buffer = ""

        while i < chars.count {
            if chars[i] == "^", i + 1 < chars.count {
                if !buffer.isEmpty {
                    result.append(TextSegment(text: buffer, isExponent: false))
                    buffer = ""
                }
                i += 1
                if chars[i] == "(" {
                    // Capture balanced (...) as exponent
                    var depth = 1
                    var expBuf = ""
                    i += 1
                    while i < chars.count && depth > 0 {
                        if chars[i] == "(" { depth += 1 }
                        else if chars[i] == ")" { depth -= 1 }
                        if depth > 0 { expBuf.append(chars[i]) }
                        i += 1
                    }
                    result.append(TextSegment(text: expBuf, isExponent: true))
                } else {
                    // Capture sign + contiguous digits/letters as exponent
                    var expBuf = ""
                    if chars[i] == "-" || chars[i] == "−" || chars[i] == "+" {
                        expBuf.append(chars[i])
                        i += 1
                    }
                    while i < chars.count && (chars[i].isNumber || chars[i].isLetter || chars[i] == ".") {
                        expBuf.append(chars[i])
                        i += 1
                    }
                    result.append(TextSegment(text: expBuf, isExponent: true))
                }
            } else {
                buffer.append(chars[i])
                i += 1
            }
        }
        if !buffer.isEmpty {
            result.append(TextSegment(text: buffer, isExponent: false))
        }
        return result
    }
}

package com.coralrpn.calculator

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.BaselineShift
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp

/**
 * iOS's MathPrettyView: exact fractions (`3/4`, `π/2`, `(15π + 8)/10`) stacked over a bar, and
 * powers (`2^10`, `x^(n+1)`) with raised exponents. Anything else is plain LCD text.
 */
@Composable
fun MathPretty(
    text: String,
    fontSize: TextUnit,
    modifier: Modifier = Modifier,
    weight: FontWeight = FontWeight.Medium,
    color: Color = Color.Unspecified,
) {
    val ink = color.takeOrElse { LocalContentColor.current }   // Compose's Color.takeOrElse
    val frac = topLevelFraction(text)
    if (frac == null) {
        Inline(text, fontSize, weight, ink, modifier, scaleDown = true)
        return
    }
    val size = fontSize.value
    Row(modifier, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
        if (frac.negative) Inline("−", (size * 0.85f).sp, weight, ink, Modifier, scaleDown = false)
        val part = maxOf(size * 0.56f, 11f).sp
        Column(Modifier.width(IntrinsicSize.Max), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(1.5.dp)) {
            Inline(frac.numerator, part, weight, ink, Modifier, scaleDown = false)
            Box(
                Modifier.widthIn(min = maxOf(maxOf(frac.numerator.length, frac.denominator.length) * size * 0.34f, 16f).dp)
                    .fillMaxWidth().height(maxOf(size * 0.045f, 1.25f).dp).background(ink),
            )
            Inline(frac.denominator, part, weight, ink, Modifier, scaleDown = false)
        }
    }
}

/** One line with raised exponents; shrinks to 45% before eliding, as iOS's minimumScaleFactor. */
@Composable
private fun Inline(raw: String, size: TextUnit, weight: FontWeight, color: Color, modifier: Modifier, scaleDown: Boolean) {
    val text = buildAnnotatedString {
        exponentSegments(raw).forEach { seg ->
            if (seg.exponent) withStyle(SpanStyle(fontSize = 0.62.em, baselineShift = BaselineShift(0.55f))) { append(seg.text) }
            else append(seg.text)
        }
    }
    Text(
        text, modifier, color = color, maxLines = 1, softWrap = false, overflow = TextOverflow.StartEllipsis,
        style = TextStyle(fontFamily = LcdFont, fontFeatureSettings = "zero", fontWeight = weight, fontSize = size, lineHeight = 1.15.em),
        autoSize = if (scaleDown) TextAutoSize.StepBased(minFontSize = size * 0.45f, maxFontSize = size) else null,
    )
}

internal data class Fraction(val negative: Boolean, val numerator: String, val denominator: String)

/** A clean single fraction such as `3/4`, `-15/4`, `π/2`, `√2/2`, `(15π + 8)/10` (iOS's parser). */
internal fun topLevelFraction(s: String): Fraction? {
    val trimmed = s.trim()
    if (trimmed.isEmpty() || ',' in trimmed || '∠' in trimmed || '[' in trimmed) return null
    var body = trimmed
    val negative = body.startsWith("-") || body.startsWith("−")
    if (negative) body = body.drop(1)
    var slash = -1
    var depth = 0
    body.forEachIndexed { i, ch ->
        when {
            ch == '(' -> depth++
            ch == ')' -> depth = maxOf(0, depth - 1)
            depth == 0 && ch == '/' -> { if (slash >= 0) return null; slash = i }
            depth == 0 && (ch == '+' || ch == ' ') -> return null
        }
    }
    if (slash < 0) return null
    fun unwrap(p: String) = if (p.startsWith("(") && p.endsWith(")")) p.drop(1).dropLast(1) else p
    val num = unwrap(body.substring(0, slash))
    val den = unwrap(body.substring(slash + 1))
    if (num.isEmpty() || den.isEmpty()) return null
    return Fraction(negative, num, den)
}

internal data class Segment(val text: String, val exponent: Boolean)

/** `a^b` and `a^(expr)` as raised segments (iOS's parser). */
internal fun exponentSegments(s: String): List<Segment> {
    if ('^' !in s) return listOf(Segment(s, false))
    val out = mutableListOf<Segment>()
    val buffer = StringBuilder()
    var i = 0
    while (i < s.length) {
        if (s[i] == '^' && i + 1 < s.length) {
            if (buffer.isNotEmpty()) { out += Segment(buffer.toString(), false); buffer.clear() }
            i++
            val exp = StringBuilder()
            if (s[i] == '(') {
                var depth = 1
                i++
                while (i < s.length && depth > 0) {
                    if (s[i] == '(') depth++ else if (s[i] == ')') depth--
                    if (depth > 0) exp.append(s[i])
                    i++
                }
            } else {
                if (s[i] == '-' || s[i] == '−' || s[i] == '+') exp.append(s[i++])
                while (i < s.length && (s[i].isDigit() || s[i].isLetter() || s[i] == '.')) exp.append(s[i++])
            }
            out += Segment(exp.toString(), true)
        } else buffer.append(s[i++])
    }
    if (buffer.isNotEmpty()) out += Segment(buffer.toString(), false)
    return out
}

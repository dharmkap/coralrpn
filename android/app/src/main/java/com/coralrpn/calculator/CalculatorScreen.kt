package com.coralrpn.calculator

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import android.view.HapticFeedbackConstants
import android.view.SoundEffectConstants
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun CalculatorScreen(vm: CalculatorViewModel = viewModel()) {
    val state by vm.state.collectAsStateWithLifecycle()
    var showSettings by rememberSaveable { mutableStateOf(false) }
    if (showSettings) {
        SettingsScreen(vm) { showSettings = false }
        return
    }
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(Modifier.safeDrawingPadding().padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ModeBar(state, vm) { showSettings = true }
            Lcd(state, Modifier.weight(1f), vm::perform)
            Keypad(state, vm)
        }
    }
}

@Composable
private fun ModeBar(state: DisplayState, vm: CalculatorViewModel, onSettings: () -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Segments(listOf("RPN", "ALG"), state.mode, vm::setInputMode, Modifier.weight(1f))
        Segments(listOf("DEG", "RAD", "GRAD"), state.angle, vm::setAngleMode, Modifier.weight(1.4f))
        TextButton(
            onClick = vm::undo, enabled = state.canUndo, contentPadding = PaddingValues(0.dp),
            modifier = Modifier.width(40.dp).semantics { contentDescription = "Undo" },
        ) { Text("↶", fontSize = 24.sp) }
        TextButton(
            onClick = onSettings, contentPadding = PaddingValues(0.dp),
            modifier = Modifier.width(32.dp).semantics { contentDescription = "Settings" },
        ) { Text("⋮", fontSize = 24.sp) }
    }
}

@Composable
private fun Segments(options: List<String>, selected: String, onSelect: (String) -> Unit, modifier: Modifier) {
    SingleChoiceSegmentedButtonRow(modifier) {
        options.forEachIndexed { i, option ->
            SegmentedButton(
                selected = option == selected,
                onClick = { onSelect(option) },
                shape = SegmentedButtonDefaults.itemShape(i, options.size),
                icon = {},
            ) { Text(option, fontSize = 12.sp, maxLines = 1, softWrap = false) }
        }
    }
}

@Composable
private fun Lcd(state: DisplayState, modifier: Modifier, onCursor: (String) -> Unit) {
    Card(
        modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant),
    ) {
        Column(
            Modifier.fillMaxSize().padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(4.dp, Alignment.Bottom),
        ) {
            if (state.isRpn) {
                state.stack.forEach { (label, value) ->
                    val isX = label == "X"
                    LcdLine(label, if (isX) state.entry ?: value else value, big = isX)
                }
            } else {
                if (state.lastExpression.isNotEmpty()) LcdLine("", state.lastExpression, big = false)
                if (state.expression.isEmpty()) {
                    LcdLine("ANS", state.ans, big = true)
                } else {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        TextButton(onClick = { onCursor(Action.op("cursorLeft")) }) { Text("◀") }
                        TextButton(onClick = { onCursor(Action.op("cursorRight")) }) { Text("▶") }
                        Spacer(Modifier.weight(1f))
                        Text(state.beforeCursor + "│" + state.afterCursor, fontFamily = FontFamily.Monospace, fontSize = 20.sp, maxLines = 1, overflow = TextOverflow.StartEllipsis)
                    }
                    LcdLine("=", state.preview ?: " ", big = true)
                }
            }
            Text(
                state.error ?: "",
                color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.semantics { contentDescription = state.error ?: "" },
            )
        }
    }
}

@Composable
private fun LcdLine(label: String, value: String, big: Boolean) {
    Row(verticalAlignment = Alignment.Bottom) {
        Text(label, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
        Spacer(Modifier.weight(1f))
        Text(
            value,
            fontFamily = FontFamily.Monospace,
            fontSize = if (big) 36.sp else 20.sp,
            maxLines = 1,
            overflow = TextOverflow.StartEllipsis,
        )
    }
}

internal enum class KeyStyle { Digit, Function, Operator, Primary, Shift }

/** A key and its optional 2nd function. */
internal data class Key(
    val label: String,
    val action: String,
    val style: KeyStyle = KeyStyle.Function,
    val shiftLabel: String? = null,
    val shiftAction: String? = null,
)

@Composable
private fun Keypad(state: DisplayState, vm: CalculatorViewModel) {
    // 2nd applies to one key press, as on iOS.
    var shifted by rememberSaveable { mutableStateOf(false) }
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val view = LocalView.current
    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
        keypadRows(state.isRpn).forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                row.forEach { key ->
                    KeyButton(key, shifted) {
                        if (prefs.haptics) view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                        if (prefs.keyClick) view.playSoundEffect(SoundEffectConstants.CLICK)
                        when {
                            key.style == KeyStyle.Shift -> shifted = !shifted
                            shifted && key.shiftAction != null -> { vm.perform(key.shiftAction); shifted = false }
                            else -> { vm.perform(key.action); shifted = false }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun RowScope.KeyButton(key: Key, shifted: Boolean, onClick: () -> Unit) {
    val modifier = Modifier.weight(1f).height(48.dp)
    val padding = PaddingValues(horizontal = 2.dp)
    val showShift = shifted && key.shiftLabel != null
    val label: @Composable () -> Unit = {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            if (key.shiftLabel != null && !showShift) {
                Text(key.shiftLabel, fontSize = 10.sp, lineHeight = 11.sp, maxLines = 1, color = MaterialTheme.colorScheme.primary)
            }
            val text = if (showShift) key.shiftLabel!! else key.label
            Text(text, fontSize = if (text.length > 3) 13.sp else 17.sp, lineHeight = 18.sp, maxLines = 1)
        }
    }
    when {
        key.style == KeyStyle.Shift && shifted -> Button(onClick, modifier, contentPadding = padding) { label() }
        key.style == KeyStyle.Shift -> OutlinedButton(onClick, modifier, contentPadding = padding) { label() }
        showShift -> FilledTonalButton(onClick, modifier, contentPadding = padding) { label() }
        key.style == KeyStyle.Primary -> Button(onClick, modifier, contentPadding = padding) { label() }
        key.style == KeyStyle.Operator -> FilledTonalButton(onClick, modifier, contentPadding = padding) { label() }
        key.style == KeyStyle.Digit -> OutlinedButton(onClick, modifier, contentPadding = padding) { label() }
        else -> TextButton(onClick, modifier, contentPadding = padding) { label() }
    }
}

private fun fn(label: String, op: String, shiftLabel: String? = null, shiftOp: String? = null) =
    Key(label, Action.op(op), KeyStyle.Function, shiftLabel, shiftOp?.let(Action::op))

private fun digit(n: String, shiftLabel: String? = null, shiftAction: String? = null) =
    Key(n, Action.digit(n), KeyStyle.Digit, shiftLabel, shiftAction)

/** The 2nd key itself; it has no action of its own. */
internal val ShiftKey = Key("2nd", "", KeyStyle.Shift)

/** Every key, top row first, with the same 2nd functions as the iOS keypad. Some keys differ by mode. */
internal fun keypadRows(isRpn: Boolean): List<List<Key>> = listOf(
    listOf(
        fn("sinh", "sinh", "sinh⁻¹", "asinh"), fn("cosh", "cosh", "cosh⁻¹", "acosh"), fn("tanh", "tanh", "tanh⁻¹", "atanh"),
        fn("|x|", "abs", "%", "percent"),
        Key("i", Action.constant("i"), KeyStyle.Function, "φ", Action.constant("φ")),
    ),
    listOf(
        fn("GCD", "gcd", "LCM", "lcm"), fn("HYP", "hypot", "Δ%", "percentChange"), fn("FIB", "fibonacci", "P≥x", "nextPrime"),
        fn("FLR", "floor", "CEIL", "ceil"), fn("FP", "fracPart", "IP", "intPart"),
    ),
    listOf(
        ShiftKey, fn("sin", "sin", "sin⁻¹", "asin"), fn("cos", "cos", "cos⁻¹", "acos"), fn("tan", "tan", "tan⁻¹", "atan"),
        Key("π", Action.constant("π"), KeyStyle.Function, "e", Action.constant("e")),
    ),
    listOf(
        fn("ln", "ln", "eˣ", "exp"), fn("log", "log10", "10ˣ", "pow10"), fn("x²", "square", "√x", "sqrt"),
        fn("yˣ", "power", "ʸ√x", "nthRoot"), fn("1/x", "reciprocal", "x!", "factorial"),
    ),
    if (isRpn) {
        listOf(
            fn("x⇄y", "swapXY", "R↑", "rollUp"), fn("R↓", "rollDown", "DROP", "drop"),
            Key("STO", Action.store("M"), KeyStyle.Function, "RCL", Action.recall("M")),
            fn("RND", "round", "RAN", "random"), fn("⌫", "backspace", "LASTx", "lastX"),
        )
    } else {
        listOf(
            fn("(", "leftParen", ",", "comma"), fn(")", "rightParen"),
            Key("STO", Action.store("M"), KeyStyle.Function, "RCL", Action.recall("M")),
            fn("RND", "round", "RAN", "random"),
            Key("⌫", Action.op("backspace"), KeyStyle.Function, "ANS", Action.constant("ANS")),
        )
    },
    listOf(
        digit("7", "x³", Action.op("cube")), digit("8", "∛x", Action.op("cbrt")), digit("9", "logᵧx", Action.op("logBase")),
        Key("÷", Action.op("divide"), KeyStyle.Operator), fn("C", "clearEntry"),
    ),
    listOf(
        digit("4", "nPr", Action.op("nPr")), digit("5", "nCr", Action.op("nCr")), digit("6", "mod", Action.op("modulo")),
        Key("×", Action.op("multiply"), KeyStyle.Operator), fn("AC", "clearAll"),
    ),
    listOf(
        digit("1", "M+", Action.memoryAdd("M")), digit("2", "M−", Action.memorySubtract("M")), digit("3", "R↔P", Action.op("togglePolarRect")),
        Key("−", Action.op("subtract"), KeyStyle.Operator), fn("EE", "exponent"),
    ),
    listOf(
        digit("0"), digit("."), fn("±", "toggleSign"),
        Key("+", Action.op("add"), KeyStyle.Operator),
        if (isRpn) Key("ENTER", Action.op("enter"), KeyStyle.Primary) else Key("=", Action.op("evaluate"), KeyStyle.Primary),
    ),
)

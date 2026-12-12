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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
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
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(Modifier.safeDrawingPadding().padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            ModeBar(state, vm)
            Lcd(state, Modifier.weight(1f))
            Keypad(state, vm)
        }
    }
}

@Composable
private fun ModeBar(state: DisplayState, vm: CalculatorViewModel) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Segments(listOf("RPN", "ALG"), state.mode, vm::setInputMode, Modifier.weight(1f))
        Segments(listOf("DEG", "RAD", "GRAD"), state.angle, vm::setAngleMode, Modifier.weight(1.4f))
        TextButton(onClick = vm::undo, enabled = state.canUndo) { Text("Undo") }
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
            ) { Text(option, fontSize = 12.sp) }
        }
    }
}

@Composable
private fun Lcd(state: DisplayState, modifier: Modifier) {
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
                    LcdLine("", state.beforeCursor + "│" + state.afterCursor, big = false)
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

internal enum class KeyStyle { Digit, Function, Operator, Primary }

internal data class Key(val label: String, val action: String, val style: KeyStyle = KeyStyle.Function)

@Composable
private fun Keypad(state: DisplayState, vm: CalculatorViewModel) {
    val rows = keypadRows(state.isRpn)
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        rows.forEach { row ->
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                row.forEach { key -> KeyButton(key) { vm.perform(key.action) } }
            }
        }
    }
}

@Composable
private fun RowScope.KeyButton(key: Key, onClick: () -> Unit) {
    val modifier = Modifier.weight(1f).height(52.dp)
    val padding = PaddingValues(horizontal = 2.dp)
    val label: @Composable () -> Unit = { Text(key.label, fontSize = if (key.label.length > 3) 14.sp else 18.sp, maxLines = 1) }
    when (key.style) {
        KeyStyle.Primary -> Button(onClick, modifier, contentPadding = padding) { label() }
        KeyStyle.Operator -> FilledTonalButton(onClick, modifier, contentPadding = padding) { label() }
        KeyStyle.Digit -> OutlinedButton(onClick, modifier, contentPadding = padding) { label() }
        KeyStyle.Function -> TextButton(onClick, modifier, contentPadding = padding) { label() }
    }
}

/** Every key, top row first. The keys that differ between modes are chosen by [isRpn]. */
internal fun keypadRows(isRpn: Boolean): List<List<Key>> {
    val d = { n: String -> Key(n, Action.digit(n), KeyStyle.Digit) }
    return listOf(
        listOf(Key("sin", Action.op("sin")), Key("cos", Action.op("cos")), Key("tan", Action.op("tan")), Key("ln", Action.op("ln")), Key("log", Action.op("log10"))),
        listOf(Key("√x", Action.op("sqrt")), Key("x²", Action.op("square")), Key("1/x", Action.op("reciprocal")), Key("yˣ", Action.op("power")), Key("π", Action.constant("π"))),
        if (isRpn) {
            listOf(Key("x⇄y", Action.op("swapXY")), Key("R↓", Action.op("rollDown")), Key("LASTx", Action.op("lastX")), Key("DROP", Action.op("drop")), Key("⌫", Action.op("backspace")))
        } else {
            listOf(Key("(", Action.op("leftParen")), Key(")", Action.op("rightParen")), Key("◀", Action.op("cursorLeft")), Key("▶", Action.op("cursorRight")), Key("⌫", Action.op("backspace")))
        },
        listOf(d("7"), d("8"), d("9"), Key("÷", Action.op("divide"), KeyStyle.Operator), Key("C", Action.op("clearEntry"))),
        listOf(d("4"), d("5"), d("6"), Key("×", Action.op("multiply"), KeyStyle.Operator), Key("AC", Action.op("clearAll"))),
        listOf(d("1"), d("2"), d("3"), Key("−", Action.op("subtract"), KeyStyle.Operator), Key("EE", Action.op("exponent"))),
        listOf(
            d("0"), Key(".", Action.digit("."), KeyStyle.Digit), Key("±", Action.op("toggleSign")),
            Key("+", Action.op("add"), KeyStyle.Operator),
            if (isRpn) Key("ENTER", Action.op("enter"), KeyStyle.Primary) else Key("=", Action.op("evaluate"), KeyStyle.Primary),
        ),
    )
}

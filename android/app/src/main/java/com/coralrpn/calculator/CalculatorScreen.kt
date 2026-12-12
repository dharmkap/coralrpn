package com.coralrpn.calculator

import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.History
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.filled.FiberManualRecord
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.automirrored.filled.Undo
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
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
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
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
import kotlinx.coroutines.delay
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.graphics.Color
import androidx.compose.foundation.background
import androidx.compose.ui.Modifier
import androidx.compose.foundation.horizontalScroll
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.foundation.focusable
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.ui.unit.min
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.runtime.remember
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.DropdownMenu
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.platform.LocalView
import android.view.HapticFeedbackConstants
import android.view.SoundEffectConstants
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun CalculatorScreen(vm: CalculatorViewModel = viewModel()) {
    val state by vm.state.collectAsStateWithLifecycle()
    var screen by rememberSaveable { mutableStateOf("calculator") }
    when (screen) {
        "settings" -> { SettingsScreen(vm) { screen = "calculator" }; return }
        "history" -> { HistoryScreen(vm) { screen = "calculator" }; return }
        "variables" -> { VariablesScreen(vm) { screen = "calculator" }; return }
        "units" -> { UnitsScreen(vm) { screen = "calculator" }; return }
        "stats" -> { StatsScreen(vm) { screen = "calculator" }; return }
        "matrix" -> { MatrixScreen(vm) { screen = "calculator" }; return }
        "finance" -> { FinanceScreen(vm) { screen = "calculator" }; return }
        "graph" -> { GraphScreen(vm) { screen = "calculator" }; return }
        "programs" -> { ProgramsScreen(vm) { screen = "calculator" }; return }
        "ai" -> { AiScreen(vm) { screen = "calculator" }; return }
    }
    // Hardware keyboard (Chromebooks, Bluetooth keyboards) while the calculator is showing.
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    val keyboard = Modifier.focusRequester(focus).focusable().onPreviewKeyEvent { e ->
        if (e.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
        val n = e.nativeKeyEvent
        val char = n.unicodeChar.takeIf { it != 0 }?.toChar()
        when (val k = hardwareKey(n.keyCode, char, n.isCtrlPressed || n.isMetaPressed, state.isRpn)) {
            is HardwareKey.Perform -> { vm.perform(k.actionJson); true }
            HardwareKey.Undo -> { vm.undo(); true }
            null -> false
        }
    }
    Surface(Modifier.fillMaxSize().then(keyboard), color = MaterialTheme.colorScheme.background) {
        BoxWithConstraints(Modifier.safeDrawingPadding().padding(12.dp)) {
            // Full-size keys where they fit; on short phones the keypad shrinks to 68% of the
            // height so the LCD keeps room for X.
            val modeBar = @Composable { ModeBar(state, vm) { screen = it } }
            if (maxWidth > maxHeight) {
                // Landscape, as on iOS: display on the left 37%, compact keypad on the right.
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Column(Modifier.weight(0.37f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        modeBar()
                        Lcd(state, Modifier.weight(1f), vm::perform)
                    }
                    Keypad(state, vm, Modifier.weight(0.63f).fillMaxHeight(), compact = true, onOpen = { screen = it })
                }
            } else {
                val keypadHeight = min(KeypadFullHeight, maxHeight * 0.68f)
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    modeBar()
                    Lcd(state, Modifier.weight(1f), vm::perform)
                    Keypad(state, vm, Modifier.height(keypadHeight), compact = keypadHeight < KeypadFullHeight * 0.85f, onOpen = { screen = it })
                }
            }
        }
    }
}

@Composable
private fun ModeBar(state: DisplayState, vm: CalculatorViewModel, onOpen: (String) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Segments(listOf("RPN", "ALG"), state.mode, vm::setInputMode, Modifier.weight(1f))
        Segments(listOf("DEG", "RAD", "GRAD"), state.angle, vm::setAngleMode, Modifier.weight(1.6f))
        IconButton(onClick = vm::undo, enabled = state.canUndo, modifier = Modifier.width(40.dp)) {
            Icon(Icons.AutoMirrored.Filled.Undo, contentDescription = "Undo")
        }
        Box {
            var menu by remember { mutableStateOf(false) }
            IconButton(onClick = { menu = true }, modifier = Modifier.width(36.dp)) {
                Icon(Icons.Default.MoreVert, contentDescription = "More")
            }
            DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
                DropdownMenuItem(text = { Text("History") }, leadingIcon = { Icon(Icons.Default.History, null) }, onClick = { menu = false; onOpen("history") })
                DropdownMenuItem(text = { Text("Variables & Memory") }, leadingIcon = { Icon(Icons.Default.Memory, null) }, onClick = { menu = false; onOpen("variables") })
                DropdownMenuItem(text = { Text("Settings") }, leadingIcon = { Icon(Icons.Default.Settings, null) }, onClick = { menu = false; onOpen("settings") })
            }
        }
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
                contentPadding = PaddingValues(horizontal = 4.dp),
            ) { Text(option, maxLines = 1, softWrap = false, autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = 12.sp)) }
        }
    }
}

@Composable
private fun Lcd(state: DisplayState, modifier: Modifier, onCursor: (String) -> Unit) {
    Card(
        modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant),
    ) {
        state.recording?.let { (name, steps) -> RecordingBar(name, steps, onCursor) }
        StatusBanner(state)
        // Bottom-anchored: when the LCD is short, upper stack levels scroll off, never X.
        Box(Modifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 10.dp), contentAlignment = Alignment.BottomCenter) {
        Column(
            Modifier.verticalScroll(rememberScrollState(), reverseScrolling = true),
            verticalArrangement = Arrangement.spacedBy(4.dp),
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
                        IconButton(onClick = { onCursor(Action.op("cursorLeft")) }) { Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, "Cursor left") }
                        IconButton(onClick = { onCursor(Action.op("cursorRight")) }) { Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, "Cursor right") }
                        Spacer(Modifier.weight(1f))
                        Text(state.beforeCursor + "│" + state.afterCursor, fontFamily = FontFamily.Monospace, fontSize = 20.sp, maxLines = 1, overflow = TextOverflow.StartEllipsis)
                    }
                    LcdLine("=", state.preview ?: " ", big = true)
                }
            }
            state.error?.let { Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium) }
        }
        }
    }
}

/** iOS's red REC strip: the macro being recorded, its step count, Save and Cancel. */
@Composable
private fun RecordingBar(name: String, steps: Int, perform: (String) -> Unit) {
    Row(
        Modifier.fillMaxWidth().background(Color(0xFFD32F2F)).padding(horizontal = 12.dp, vertical = 2.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.FiberManualRecord, null, tint = Color.White, modifier = Modifier.size(12.dp))
        Spacer(Modifier.width(6.dp))
        Text("REC $name ($steps)", color = Color.White, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold,
            style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        TextButton({ perform("""{"finishRecording":{}}""") }) { Text("Save", color = Color.White, fontWeight = FontWeight.Bold) }
        TextButton({ perform("""{"cancelRecording":{}}""") }) { Text("Cancel", color = Color.White) }
    }
}

/** The engine's one-shot message (SAVED AREA, REC CANCELLED…), shown for two seconds as iOS's status banner. */
@Composable
private fun StatusBanner(state: DisplayState) {
    var shown by remember(state) { mutableStateOf(state.message) }
    LaunchedEffect(state) { delay(2000); shown = null }
    shown?.let {
        Text(it, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.onPrimary,
            maxLines = 2, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.primary).padding(horizontal = 12.dp, vertical = 4.dp))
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

/** Four 42 dp and four 50 dp rows plus the divider and gaps, the divider and gaps: the keypad's height on a roomy phone. */
private val KeypadFullHeight = (PaletteStripHeight + 34 + 4 * 42 + 4 * 50 + 10 * 5 + 5).dp

internal enum class KeyStyle { Digit, Function, Operator, Primary, Shift, Clear }

/** A key and its optional 2nd function. */
internal data class Key(
    val label: String,
    val action: String,
    val style: KeyStyle = KeyStyle.Function,
    val shiftLabel: String? = null,
    /** Null with a [shiftLabel]: the 2nd function opens a workspace that isn't on Android yet. */
    val shiftAction: String? = null,
    /** A workspace the 2nd function opens instead of performing an action (UNIT, STAT, …). */
    val shiftScreen: String? = null,
    /** Columns the key spans (ENTER spans two, as on iOS). */
    val span: Int = 1,
)

/** The keypad as on iOS: four 6-column scientific rows, a divider, four 5-column number rows. */
internal data class KeypadLayout(val scientific: List<List<Key>>, val numeric: List<List<Key>>) {
    val allKeys get() = (scientific + numeric).flatten()
}

@Composable
private fun Keypad(state: DisplayState, vm: CalculatorViewModel, modifier: Modifier, compact: Boolean, onOpen: (String) -> Unit) {
    // 2nd applies to one key press, as on iOS.
    var shifted by rememberSaveable { mutableStateOf(false) }
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val view = LocalView.current
    val layout = keypadLayout(state.isRpn)
    // CPLX and BASE swap the soft row, as on iOS; the other palettes open their workspace.
    var palette by rememberSaveable { mutableStateOf("SCI") }
    val press = { key: Key ->
        if (prefs.haptics) view.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
        if (prefs.keyClick) view.playSoundEffect(SoundEffectConstants.CLICK)
        when {
            key.style == KeyStyle.Shift -> shifted = !shifted
            shifted -> {
                key.shiftScreen?.let(onOpen) ?: key.shiftAction?.let(vm::perform)
                shifted = false
            }
            else -> vm.perform(key.action)
        }
    }
    // Row heights keep the iOS proportions (number rows taller) at any keypad height.
    val gap = if (compact) 3.dp else 5.dp
    Column(modifier, verticalArrangement = Arrangement.spacedBy(gap)) {
        PaletteStrip(palette) { p ->
            when (p) {
                "SCI" -> palette = "SCI"
                "CPLX", "BASE" -> palette = if (palette == p) "SCI" else p
                else -> PaletteScreens[p]?.let(onOpen)
            }
            shifted = false
        }
        val soft = softRow(palette, state.base, state.wordSize, state.signed)
        when {
            soft == null -> BlankSoftRow(Modifier.weight(34f))
            palette == "BASE" -> Row(Modifier.weight(34f).horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                soft.forEach { key -> Box(Modifier.width(58.dp)) { Row { KeyButton(key, false, compact) { press(key.copy(shiftLabel = null)) } } } }
            }
            else -> KeyRow(soft, false, compact, Modifier.weight(34f)) { press(it) }
        }
        layout.scientific.forEach { row -> KeyRow(row, shifted, compact, Modifier.weight(42f), press) }
        HorizontalDivider(Modifier.padding(vertical = if (compact) 0.dp else 2.dp))
        layout.numeric.forEach { row -> KeyRow(row, shifted, compact, Modifier.weight(50f), press) }
    }
}

/** Palette strip above the keys, in the iOS order. */
internal val Palettes = listOf("SCI", "CPLX", "MAT", "UNIT", "BASE", "STAT", "GRAPH", "FIN", "PROG", "AI")
/** Palettes that open a workspace. */
private val PaletteScreens = mapOf("MAT" to "matrix", "UNIT" to "units", "STAT" to "stats", "FIN" to "finance", "GRAPH" to "graph", "PROG" to "programs", "AI" to "ai")
private const val PaletteStripHeight = 30

@Composable
private fun PaletteStrip(selected: String, onSelect: (String) -> Unit) {
    Row(Modifier.height(PaletteStripHeight.dp).horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(2.dp)) {
        Palettes.forEach { p ->
            val opens = p in PaletteScreens || p == "SCI" || p == "CPLX" || p == "BASE"
            TextButton(
                onClick = { onSelect(p) }, enabled = opens, contentPadding = PaddingValues(horizontal = 10.dp),
                colors = if (p == selected) ButtonDefaults.textButtonColors(containerColor = MaterialTheme.colorScheme.secondaryContainer) else ButtonDefaults.textButtonColors(),
            ) { Text(p, fontFamily = FontFamily.Monospace, fontSize = 12.sp) }
        }
    }
}

/** The 6-key soft row: complex functions, base-N tools, hex digits A–F, or blank (null). */
internal fun softRow(palette: String, base: Int, wordSize: Int, signed: Boolean): List<Key>? {
    val hexDigits = "ABCDEF".map { Key(it.toString(), Action.digit(it.toString()), KeyStyle.Digit) }
    return when {
        palette == "CPLX" -> listOf(
            Key("i", Action.constant("i")), fn("conj", "conjugate"), fn("Re", "realPart"), fn("Im", "imagPart"),
            fn("arg", "argument"), fn("R↔P", "togglePolarRect"),
        )
        palette == "BASE" -> (if (base == 16) hexDigits else emptyList()) +
            listOf(2 to "BIN", 8 to "OCT", 10 to "DEC", 16 to "HEX").map { (b, label) ->
                Key(label, Action.convertBase(b), if (b == base) KeyStyle.Primary else KeyStyle.Function)
            } + listOf(
                Key("${wordSize}b", Action.op("cycleWordSize")), Key(if (signed) "SGN" else "UNS", Action.op("toggleSignedBaseN")),
                fn("AND", "bitwiseAnd"), fn("OR", "bitwiseOr"), fn("XOR", "bitwiseXor"), fn("NOT", "bitwiseNot"),
                fn("<<", "shiftLeft"), fn(">>", "shiftRight"),
            )
        base == 16 -> hexDigits
        else -> null
    }
}

@Composable
private fun BlankSoftRow(modifier: Modifier) {
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        repeat(6) {
            Surface(Modifier.weight(1f).fillMaxHeight(), shape = MaterialTheme.shapes.small,
                color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)) {}
        }
    }
}

@Composable
private fun KeyRow(row: List<Key>, shifted: Boolean, compact: Boolean, modifier: Modifier, press: (Key) -> Unit) {
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        row.forEach { key -> KeyButton(key, shifted, compact) { press(key) } }
    }
}

@Composable
private fun RowScope.KeyButton(key: Key, shifted: Boolean, compact: Boolean, onClick: () -> Unit) {
    val modifier = Modifier.weight(key.span.toFloat()).fillMaxHeight()
    val enabled = !(shifted && key.shiftLabel != null && key.shiftAction == null && key.shiftScreen == null)
    val padding = PaddingValues(horizontal = 2.dp)
    val showShift = shifted && key.shiftLabel != null
    val label: @Composable () -> Unit = {
        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            if (key.shiftLabel != null && !showShift) {
                Text(key.shiftLabel, fontSize = if (compact) 9.sp else 10.sp, lineHeight = if (compact) 9.sp else 11.sp, maxLines = 1, color = MaterialTheme.colorScheme.primary)
            }
            val text = if (showShift) key.shiftLabel!! else key.label
            val size = if (text.length > 3) 13 else 17
            Text(text, fontSize = (if (compact) size - 2 else size).sp, lineHeight = if (compact) 15.sp else 18.sp, maxLines = 1)
        }
    }
    when {
        key.style == KeyStyle.Shift && shifted -> Button(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        key.style == KeyStyle.Shift -> OutlinedButton(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        showShift -> FilledTonalButton(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        key.style == KeyStyle.Primary -> Button(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        key.style == KeyStyle.Operator -> FilledTonalButton(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        key.style == KeyStyle.Clear -> OutlinedButton(onClick, modifier, enabled = enabled, contentPadding = padding,
            colors = ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error)) { label() }
        key.style == KeyStyle.Digit -> OutlinedButton(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
        else -> TextButton(onClick, modifier, enabled = enabled, contentPadding = padding) { label() }
    }
}

private fun fn(label: String, op: String, shiftLabel: String? = null, shiftOp: String? = null, style: KeyStyle = KeyStyle.Function) =
    Key(label, Action.op(op), style, shiftLabel, shiftOp?.let(Action::op))

private fun digit(n: String, shiftLabel: String? = null, shiftAction: String? = null) =
    Key(n, Action.digit(n), KeyStyle.Digit, shiftLabel, shiftAction)

/** The 2nd key itself; it has no action of its own. */
internal val ShiftKey = Key("2nd", "", KeyStyle.Shift)

/** Same keys, positions and 2nd functions as the iOS keypad (KeypadView.swift). */
internal fun keypadLayout(isRpn: Boolean): KeypadLayout {
    val pi = Key("π", Action.constant("π"), KeyStyle.Function, "e", Action.constant("e"))
    val sto = Key("STO", Action.store("M"), KeyStyle.Function, "RCL", Action.recall("M"))
    val exactDecimal = Key("S↔D", Action.op("toggleExactDecimal"), KeyStyle.Function, "φ", Action.constant("φ"))
    val scientific = listOf(
        listOf(
            fn("GCD", "gcd", "LCM", "lcm"), fn("HYP", "hypot", "Δ%", "percentChange"), fn("FIB", "fibonacci", "P≥x", "nextPrime"),
            fn("FLR", "floor", "CEIL", "ceil"), fn("FP", "fracPart", "IP", "intPart"), fn("RND", "round", "RAN", "random"),
        ),
        listOf(
            fn("sinh", "sinh", "sinh⁻¹", "asinh"), fn("cosh", "cosh", "cosh⁻¹", "acosh"), fn("tanh", "tanh", "tanh⁻¹", "atanh"),
            fn("sin", "sin", "sin⁻¹", "asin"), fn("cos", "cos", "cos⁻¹", "acos"), fn("tan", "tan", "tan⁻¹", "atan"),
        ),
        listOf(
            ShiftKey, fn("ln", "ln", "eˣ", "exp"), fn("log", "log10", "10ˣ", "pow10"), fn("x²", "square", "√x", "sqrt"),
            fn("xʸ", "power", "ʸ√x", "nthRoot"), fn("1/x", "reciprocal", "x!", "factorial"),
        ),
        if (isRpn) {
            listOf(
                Key("ENTER", Action.op("enter"), KeyStyle.Primary, "LASTx", Action.op("lastX"), span = 2),
                fn("x↔y", "swapXY", "R↑", "rollUp"), fn("R↓", "rollDown", "DROP", "drop"), pi, sto,
            )
        } else {
            listOf(
                fn("(", "leftParen"), fn(")", "rightParen", ",", "comma"),
                Key("ANS", Action.constant("ANS"), KeyStyle.Function, "AC", Action.op("clearAll")),
                pi, sto, exactDecimal,
            )
        },
    )
    val numeric = listOf(
        listOf(
            digit("7", "x³", Action.op("cube")), digit("8", "∛x", Action.op("cbrt")), digit("9", "logᵧx", Action.op("logBase")),
            fn("÷", "divide", "2ˣ", "pow2", KeyStyle.Operator), fn("⌫", "backspace", "AC", "clearAll", KeyStyle.Clear),
        ),
        listOf(
            digit("4", "nPr", Action.op("nPr")), digit("5", "nCr", Action.op("nCr")), digit("6", "mod", Action.op("modulo")),
            Key("×", Action.op("multiply"), KeyStyle.Operator, "i", Action.constant("i")),
            Key(if (isRpn) "CLx" else "C", Action.op("clearEntry"), KeyStyle.Clear, "MC", Action.memoryClear("M")),
        ),
        listOf(
            digit("1", "M+", Action.memoryAdd("M")), digit("2", "M−", Action.memorySubtract("M")), digit("3", "R↔P", Action.op("togglePolarRect")),
            Key("−", Action.op("subtract"), KeyStyle.Operator, "HEX", Action.convertBase(16)),
            fn("EE", "exponent", "%", "percent"),
        ),
        listOf(
            Key("±", Action.op("toggleSign"), KeyStyle.Digit, "|x|", Action.op("abs")),
            Key("0", Action.digit("0"), KeyStyle.Digit, "MAT", shiftScreen = "matrix"), Key(".", Action.digit("."), KeyStyle.Digit, "UNIT", shiftScreen = "units"),
            Key("+", Action.op("add"), KeyStyle.Operator, "STAT", shiftScreen = "stats"),
            if (isRpn) exactDecimal else Key("=", Action.op("evaluate"), KeyStyle.Primary, "ANS", Action.constant("ANS")),
        ),
    )
    return KeypadLayout(scientific, numeric)
}

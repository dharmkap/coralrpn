package com.coralrpn.calculator

import androidx.compose.material3.AlertDialog

import androidx.compose.ui.draw.drawWithContent

import androidx.compose.foundation.layout.offset

import androidx.compose.foundation.interaction.collectIsPressedAsState

import androidx.compose.foundation.interaction.MutableInteractionSource

import androidx.compose.material.icons.filled.Warning

import androidx.compose.ui.graphics.graphicsLayer

import androidx.compose.animation.core.FastOutSlowInEasing

import androidx.compose.animation.core.RepeatMode

import androidx.compose.animation.core.tween

import androidx.compose.animation.core.infiniteRepeatable

import androidx.compose.animation.core.animateFloat

import androidx.compose.animation.core.rememberInfiniteTransition

import androidx.compose.runtime.MutableState

import org.json.JSONObject

import androidx.compose.material.icons.filled.ContentPaste

import androidx.compose.material.icons.filled.ContentCopy

import androidx.compose.material.icons.filled.ArrowDownward

import androidx.compose.material3.DropdownMenuItem

import androidx.compose.material3.DropdownMenu

import androidx.compose.ui.platform.LocalContext

import androidx.compose.ui.input.pointer.pointerInput

import androidx.compose.foundation.gestures.detectTapGestures

import androidx.compose.foundation.gestures.detectHorizontalDragGestures

import android.content.Context

import android.content.ClipboardManager

import android.content.ClipData

import androidx.compose.material3.LocalTextStyle

import androidx.compose.ui.text.font.Font

import androidx.compose.foundation.shape.CircleShape

import androidx.compose.material.icons.filled.Settings
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material3.IconButtonDefaults
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.filled.ArrowUpward
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.History
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.filled.FiberManualRecord
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowLeft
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
import androidx.compose.foundation.clickable
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.SubcomposeLayout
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
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.platform.LocalView
import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.SoundEffectConstants
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.unit.em
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel

@Composable
fun CalculatorScreen(vm: CalculatorViewModel = viewModel()) {
    val state by vm.state.collectAsStateWithLifecycle()
    var screen by rememberSaveable { mutableStateOf("calculator") }
    // POLY's Graph button: the polynomial GRAPH plots when it opens.
    var graphSeed by rememberSaveable { mutableStateOf<String?>(null) }
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    // iOS's welcome splash, once per launch until "Don't show this splash screen again".
    var splash by rememberSaveable { mutableStateOf(vm.prefs.values.value.showSplash) }
    if (splash && screen == "calculator") WelcomeSplash { hide ->
        splash = false
        if (hide) vm.prefs.update(vm.prefs.values.value.copy(showSplash = false))
    }
    // iOS's Storage Unavailable alert, after the splash so the two never compete.
    val storageProblem by vm.storageProblem.collectAsStateWithLifecycle()
    if (storageProblem && !splash) AlertDialog(
        onDismissRequest = vm::dismissStorageProblem,
        title = { Text("Storage Unavailable") },
        text = { Text("Coral couldn't open its saved data, so it started fresh. The unreadable copy is kept on this device. New history, variables, formulas, and macros will be saved as usual.") },
        confirmButton = { TextButton(vm::dismissStorageProblem) { Text("OK") } },
    )
    when (screen) {
        "settings" -> { SettingsScreen(vm) { screen = "calculator" }; return }
        "history" -> { HistoryScreen(vm) { screen = "calculator" }; return }
        "variables" -> { VariablesScreen(vm) { screen = "calculator" }; return }
        "units" -> { UnitsScreen(vm) { screen = "calculator" }; return }
        "stats" -> { StatsScreen(vm) { screen = "calculator" }; return }
        "matrix" -> { MatrixScreen(vm) { screen = "calculator" }; return }
        "finance" -> { FinanceScreen(vm) { screen = "calculator" }; return }
        "poly" -> { PolyScreen(vm, onClose = { screen = "calculator" }, onGraph = { graphSeed = it; screen = "graph" }); return }
        "graph" -> { GraphScreen(vm, graphSeed) { graphSeed = null; screen = "calculator" }; return }
        "programs" -> { ProgramsScreen(vm) { screen = "calculator" }; return }
        "ai" -> { AiScreen(vm, onClose = { screen = "calculator" }, onScan = { screen = "scanner" }); return }
        "scanner" -> { ScannerScreen(vm, onClose = { screen = "ai" }, onDone = { screen = "calculator" }); return }
    }
    // Hardware keyboard (Chromebooks, Bluetooth keyboards) while the calculator is showing.
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    val keyboard = Modifier.focusRequester(focus).focusable().onPreviewKeyEvent { e ->
        if (e.type != KeyEventType.KeyDown) return@onPreviewKeyEvent false
        val n = e.nativeKeyEvent
        val char = n.unicodeChar.takeIf { it != 0 }?.toChar()
        when (val k = hardwareKey(n.keyCode, char, n.isCtrlPressed || n.isMetaPressed, state.isRpn, hex = state.base == 16)) {
            is HardwareKey.Perform -> { vm.perform(k.actionJson); true }
            HardwareKey.Undo -> { vm.undo(); true }
            null -> false
        }
    }
    // iOS's ? mode: while on, a key or palette tap opens its help instead of running it.
    var helpMode by rememberSaveable { mutableStateOf(false) }
    // 2nd applies to one key press, as on iOS; the LCD shows a 2ND badge while it's armed.
    val shiftState = rememberSaveable { mutableStateOf(false) }
    var inspected by remember { mutableStateOf<Pair<String, String?>?>(null) }
    var guide by rememberSaveable { mutableStateOf(false) }
    inspected?.let { (primary, secondary) ->
        KeyHelpSheet(primary, secondary, state.isRpn, onQuickGuide = { inspected = null; guide = true }) { inspected = null }
    }
    if (guide) QuickGuideSheet { guide = false }
    val inspect = { primary: String, secondary: String? -> inspected = primary to secondary }
    Surface(Modifier.fillMaxSize().then(keyboard), color = MaterialTheme.colorScheme.background) {
        BoxWithConstraints(Modifier.safeDrawingPadding().padding(12.dp)) {
            // Full-size keys where they fit; on short phones the keypad shrinks to 72% of the
            // height so the LCD keeps room for X.
            val modeBar = @Composable { ModeBar(state, vm, helpMode, { helpMode = !helpMode }, inspect) { screen = it } }
            val helpBanner = HelpBanner(onGuide = { helpMode = false; guide = true }, onDone = { helpMode = false })
            if (maxWidth > maxHeight) {
                // Landscape, as on iOS: display on the left 37%, compact keypad on the right.
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Column(Modifier.weight(0.37f), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        modeBar()
                        Lcd(state, Modifier.weight(1f), helpMode, shiftState.value, vm, inspect, helpBanner)
                    }
                    Keypad(state, vm, Modifier.weight(0.63f).fillMaxHeight().keypadDeck(toLeftEdge = false), compact = true, helpMode, shiftState, inspect, onOpen = { screen = it })
                }
            } else {
                // The LCD keeps room for the strip and all four stack levels; the keypad gives way.
                val fontBoost = (prefs.registerFont - 24).coerceAtLeast(0) * 3.5f
                val keypadHeight = min(min(KeypadFullHeight, maxHeight * 0.72f - fontBoost.dp), maxHeight - ModeBarHeight - LcdMinHeight - fontBoost.dp - 16.dp)
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    modeBar()
                    Lcd(state, Modifier.weight(1f), helpMode, shiftState.value, vm, inspect, helpBanner)
                    Keypad(state, vm, Modifier.height(keypadHeight).keypadDeck(toLeftEdge = true), compact = keypadHeight < KeypadFullHeight * 0.85f, helpMode, shiftState, inspect, onOpen = { screen = it })
                }
            }
        }
    }
}

@Composable
private fun ModeBar(state: DisplayState, vm: CalculatorViewModel, helpMode: Boolean, onHelp: () -> Unit, inspect: (String, String?) -> Unit, onOpen: (String) -> Unit) {
    // As iOS: RPN/ALG on the left, the tools in one capsule on the right; the angle mode is the LCD's chip.
    val colors = CoralColors.current
    Row(verticalAlignment = Alignment.CenterVertically) {
        Segments(listOf("RPN", "ALG"), state.mode, { if (helpMode) inspect(it, null) else vm.setInputMode(it) }, Modifier.width(116.dp))
        Spacer(Modifier.weight(1f))
        Row(
            Modifier.clip(CircleShape).background(colors.pillTrack).border(1.dp, colors.keyBorder, CircleShape).padding(horizontal = 2.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            val tool = Modifier.size(40.dp)
            IconButton(onClick = vm::undo, enabled = state.canUndo, modifier = tool) {
                Icon(Icons.AutoMirrored.Filled.Undo, contentDescription = "Undo")
            }
            IconButton(onClick = { onOpen("history") }, modifier = tool) { Icon(Icons.Default.History, contentDescription = "History") }
            IconButton(onClick = { onOpen("variables") }, modifier = tool) { Icon(Icons.Default.Memory, contentDescription = "Variables & Memory") }
            IconButton(
                onClick = onHelp, modifier = tool,
                colors = if (helpMode) IconButtonDefaults.filledIconButtonColors(containerColor = ShiftAmber, contentColor = Color.White) else IconButtonDefaults.iconButtonColors(),
            ) {
                Icon(Icons.AutoMirrored.Filled.HelpOutline, contentDescription = if (helpMode) "Finish key help" else "Key help")
            }
            IconButton(onClick = { onOpen("settings") }, modifier = tool) { Icon(Icons.Default.Settings, contentDescription = "Settings") }
        }
    }
}

@Composable
private fun Segments(options: List<String>, selected: String, onSelect: (String) -> Unit, modifier: Modifier) {
    val colors = CoralColors.current
    val segmentColors = SegmentedButtonDefaults.colors(
        activeContainerColor = colors.pillSelected, activeContentColor = colors.pillInk, activeBorderColor = colors.keyBorder,
        inactiveContainerColor = colors.pillTrack, inactiveContentColor = colors.pillInk.copy(alpha = 0.65f), inactiveBorderColor = colors.keyBorder,
    )
    SingleChoiceSegmentedButtonRow(modifier) {
        options.forEachIndexed { i, option ->
            SegmentedButton(
                selected = option == selected,
                onClick = { onSelect(option) },
                shape = SegmentedButtonDefaults.itemShape(i, options.size),
                icon = {},
                colors = segmentColors,
                contentPadding = PaddingValues(horizontal = 4.dp),
            ) { Text(option, maxLines = 1, softWrap = false, autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = 12.sp)) }
        }
    }
}

@Composable
private fun Lcd(state: DisplayState, modifier: Modifier, helpMode: Boolean, shifted: Boolean, vm: CalculatorViewModel, inspect: (String, String?) -> Unit, helpBanner: HelpBanner) {
    val onCursor: (String) -> Unit = vm::perform
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val colors = CoralColors.current
    val shape = RoundedCornerShape(10.dp)
    Column(
        modifier.fillMaxWidth().clip(shape).background(Brush.verticalGradient(
            if (prefs.tint == AppPrefs.Tint.Sage) listOf(colors.lcdSageTop, colors.lcdSageBottom) else listOf(colors.lcdTop, colors.lcdBottom)))
            .border(2.dp, colors.lcdBezel, shape),
    ) { CompositionLocalProvider(
        LocalContentColor provides colors.lcdInk,
        // iOS's SF Mono slashes its zeros; IBM Plex Mono does with its 'zero' feature.
        LocalTextStyle provides LocalTextStyle.current.copy(fontFamily = LcdFont, fontFeatureSettings = "zero"),
    ) {
        state.recording?.let { (name, steps) -> RecordingBar(name, steps, onCursor) }
        StatusBanner(state, vm)
        if (helpMode) {
            // iOS's help banner: Guide opens the Quick Guide, Done leaves help mode.
            Row(
                Modifier.fillMaxWidth().background(ShiftAmber).padding(horizontal = 10.dp, vertical = 4.dp),
                verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(Icons.AutoMirrored.Filled.HelpOutline, null, Modifier.size(14.dp), tint = Color.White)
                Text("Tap any key for help", fontSize = 12.sp, lineHeight = 1.2.em, fontWeight = FontWeight.SemiBold, color = Color.White,
                    maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
                BannerButton("Guide", Color.White.copy(alpha = 0.22f), helpBanner.onGuide)
                BannerButton("Done", Color.Black.copy(alpha = 0.22f), helpBanner.onDone)
            }
        }
        Annunciators(state, vm, helpMode, shifted, inspect)
        // iOS's hairline under the strip.
        Box(Modifier.fillMaxWidth().padding(top = 4.dp).height(0.75.dp).background(colors.lcdDivider))
        // Bottom-anchored: when the LCD is short, upper stack levels scroll off, never X. The classic
        // four-level stack instead shrinks to fit, so T stays on screen whatever the banners leave.
        val clip = rememberLcdClipboard(vm)
        val current = if (state.isRpn) state.stack.lastOrNull()?.second ?: "0" else state.ans
        Box(Modifier.fillMaxSize()) {
        FitHeight(
            Modifier.fillMaxSize().padding(horizontal = 16.dp, vertical = 6.dp)
                .then(if (helpMode) Modifier else Modifier.lcdGestures(state.isRpn, vm) { clip.copy(current) }),
            enabled = state.isRpn && state.stack.size <= 4,
        ) { scale ->
        Column(
            Modifier.verticalScroll(rememberScrollState(), reverseScrolling = true),
            verticalArrangement = Arrangement.spacedBy(1.dp),
        ) {
            if (state.isRpn) {
                state.stack.forEach { (label, value) ->
                    val isX = label == "X"
                    // iOS's hairline above X.
                    if (isX) Box(Modifier.fillMaxWidth().padding(vertical = 2.dp).height(0.75.dp).background(colors.lcdDivider))
                    RegisterLine(label, if (isX) state.entry ?: value else value, isX, scale, clip.takeUnless { helpMode }, caret = isX && state.entry != null, fontSize = prefs.registerFont)
                }
            } else {
                if (state.lastExpression.isNotEmpty()) LcdLine("", state.lastExpression, big = false)
                if (state.expression.isEmpty()) {
                    ResultMenuBox(clip.takeUnless { helpMode }, state.ans) { LcdLine("ANS", state.ans, big = true) }
                } else {
                    val exprSize = (prefs.registerFont - 2).coerceAtLeast(18)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        IconButton(onClick = { onCursor(Action.op("cursorLeft")) }, Modifier.size(28.dp)) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowLeft, "Cursor left", tint = colors.lcdMutedInk)
                        }
                        Row(Modifier.weight(1f), horizontalArrangement = Arrangement.End, verticalAlignment = Alignment.CenterVertically) {
                            Text(state.beforeCursor, fontFamily = LcdFont, fontWeight = FontWeight.Medium, fontSize = exprSize.sp, maxLines = 1, overflow = TextOverflow.StartEllipsis, modifier = Modifier.weight(1f, fill = false))
                            BlinkingCaret((exprSize * 0.92f).dp)
                            Text(state.afterCursor, fontFamily = LcdFont, fontWeight = FontWeight.Medium, fontSize = exprSize.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        IconButton(onClick = { onCursor(Action.op("cursorRight")) }, Modifier.size(28.dp)) {
                            Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, "Cursor right", tint = colors.lcdMutedInk)
                        }
                    }
                    LcdLine("=", state.preview ?: " ", big = true)
                }
            }
        }
        }
        state.error?.let { ErrorCapsule(it, Modifier.align(Alignment.TopStart).padding(start = 12.dp, top = 6.dp)) }
        }
    } }
}

internal class HelpBanner(val onGuide: () -> Unit, val onDone: () -> Unit)

@Composable
private fun BannerButton(text: String, fill: Color, onClick: () -> Unit) {
    Text(text, fontSize = 11.sp, lineHeight = 1.2.em, fontWeight = FontWeight.Bold, color = Color.White,
        modifier = Modifier.clip(RoundedCornerShape(4.dp)).background(fill).clickable(onClick = onClick).padding(horizontal = 8.dp, vertical = 3.dp))
}

/** iOS's error capsule: white text and a warning sign on red, over the top of the display. */
@Composable
private fun ErrorCapsule(text: String, modifier: Modifier) {
    Row(
        modifier.clip(CircleShape).background(Color(0xD9E53935)).padding(horizontal = 9.dp, vertical = 4.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Icon(Icons.Default.Warning, null, Modifier.size(11.dp), tint = Color.White)
        Text(text, color = Color.White, fontFamily = LcdFont, fontSize = 11.sp, lineHeight = 1.2.em, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

/** iOS's blinking caret: a 2 dp bar fading between full and 15%. */
@Composable
private fun BlinkingCaret(height: Dp) {
    val alpha by rememberInfiniteTransition(label = "caret").animateFloat(
        1f, 0.15f, infiniteRepeatable(tween(550, easing = FastOutSlowInEasing), RepeatMode.Reverse), label = "caret",
    )
    Box(Modifier.width(2.dp).height(height).graphicsLayer { this.alpha = alpha }.background(CoralColors.current.lcdAccentInk))
}

/**
 * iOS's keypad faceplate: a gradient a little darker than the chassis, behind the keypad and out to
 * the screen's edges and bottom (under the navigation bar). In landscape it stops at the keypad's left.
 */
@Composable
private fun Modifier.keypadDeck(toLeftEdge: Boolean): Modifier {
    val colors = CoralColors.current
    return drawBehind {
        val over = 200.dp.toPx()  // past the screen padding and system bars; the window clips it
        val top = -6.dp.toPx()
        val left = if (toLeftEdge) -over else -6.dp.toPx()
        drawRect(Brush.verticalGradient(listOf(colors.deckTop, colors.deckBottom), startY = top, endY = size.height),
            topLeft = Offset(left, top), size = Size(size.width - left + over, size.height - top + over))
        drawRect(colors.deckDivider, topLeft = Offset(left, top), size = Size(size.width - left + over, 1.dp.toPx()))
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
        Text("REC $name ($steps)", color = Color.White, fontFamily = LcdFont, fontWeight = FontWeight.Bold,
            style = MaterialTheme.typography.labelLarge, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.weight(1f))
        TextButton({ perform("""{"finishRecording":{}}""") }) { Text("Save", color = Color.White, fontWeight = FontWeight.Bold) }
        TextButton({ perform("""{"cancelRecording":{}}""") }) { Text("Cancel", color = Color.White) }
    }
}

/** The engine's one-shot message (SAVED AREA, REC CANCELLED…), shown for two seconds as iOS's status banner. */
@Composable
private fun StatusBanner(state: DisplayState, vm: CalculatorViewModel) {
    // Each message shows once, as on iOS: not again when the display returns from another screen.
    var shown by remember(state) { mutableStateOf(state.message.takeIf { vm.bannerShownFor !== state }) }
    LaunchedEffect(state) { vm.bannerShownFor = state; delay(2000); shown = null }
    shown?.let {
        Text(it, style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.onPrimary,
            maxLines = 2, overflow = TextOverflow.Ellipsis,
            modifier = Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.primary).padding(horizontal = 12.dp, vertical = 4.dp))
    }
}

/**
 * iOS's annunciator strip: angle, number format, EXACT/FLT and base, each a chip that cycles its
 * setting (or opens its help in ? mode).
 */
@Composable
private fun Annunciators(state: DisplayState, vm: CalculatorViewModel, helpMode: Boolean, shifted: Boolean, inspect: (String, String?) -> Unit) {
    val colors = CoralColors.current
    val s = state.settings
    @Composable
    fun Chip(text: String, helpKey: String, highlighted: Boolean = false, action: () -> Unit) {
        Text(
            text, fontFamily = LcdFont, fontSize = 10.sp, lineHeight = 1.2.em, fontWeight = FontWeight.Bold, letterSpacing = 0.5.sp,
            color = if (highlighted) colors.lcdAccentInk else colors.lcdSecondaryInk,
            modifier = Modifier.clip(RoundedCornerShape(4.dp))
                .background(if (highlighted) colors.lcdAccentInk.copy(alpha = 0.14f) else colors.lcdChipFill)
                .clickable { if (helpMode) inspect(helpKey, null) else action() }
                .padding(horizontal = 5.dp, vertical = 2.dp),
        )
    }
    fun next(all: List<String>, cur: String) = all[(all.indexOf(cur) + 1) % all.size]
    val bases = listOf(10 to "DEC", 16 to "HEX", 8 to "OCT", 2 to "BIN")
    val base = bases.firstOrNull { it.first == state.base }?.second ?: "DEC"
    Row(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 5.dp), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
        Chip(state.angle, state.angle) { vm.setAngleMode(next(listOf("DEG", "RAD", "GRAD"), state.angle)) }
        Chip(if (s.format == "NORM") "NORM" else "${s.format} ${s.places}", "FMT_${s.format}") {
            vm.configure(s.copy(format = next(listOf("NORM", "FIX", "SCI", "ENG"), s.format)))
        }
        Chip(if (s.preferExact) "EXACT" else "FLT", if (s.preferExact) "EXACT" else "DEC_MODE", highlighted = state.exact) { vm.configure(s.copy(preferExact = !s.preferExact)) }
        Chip(base, base, highlighted = state.base != 10) {
            vm.perform(Action.convertBase(bases[(bases.indexOfFirst { it.first == state.base } + 1) % bases.size].first))
        }
        Spacer(Modifier.weight(1f))
        if (shifted) {
            Text("2ND", fontFamily = LcdFont, fontSize = 10.sp, lineHeight = 1.2.em, fontWeight = FontWeight.Bold, letterSpacing = 0.6.sp, color = colors.lcdInk,
                modifier = Modifier.clip(RoundedCornerShape(4.dp)).background(colors.amberBright).padding(horizontal = 6.dp, vertical = 2.dp))
        } else {
            Text(if (state.isRpn) "STACK" else "EXPR", fontFamily = LcdFont, fontSize = 10.sp, lineHeight = 1.2.em, fontWeight = FontWeight.SemiBold, color = colors.lcdMutedInk)
        }
    }
}

/** An RPN register as iOS draws it: every level the same 24 sp, X set apart by its darker ink. */
@Composable
private fun RegisterLine(label: String, value: String, isX: Boolean, scale: Float, clip: LcdClipboard?, caret: Boolean = false, fontSize: Int = 24) {
    val colors = CoralColors.current
    var menu by remember { mutableStateOf(false) }
    // As iOS: tap Y, Z or T to pull a copy into X; press and hold any register for its menu.
    val actions = if (clip == null) Modifier else Modifier.combinedClickable(
        onClick = { if (!isX) clip.pull(label) }, onLongClick = { menu = true },
    )
    Box {
    Row(actions, verticalAlignment = Alignment.CenterVertically) {
        Text(label, fontFamily = LcdFont, fontWeight = FontWeight.Bold, fontSize = (if (isX) 11.sp else 10.sp) * scale, lineHeight = 1.15.em,
            color = if (isX) colors.lcdAccentInk else colors.lcdMutedInk)
        Spacer(Modifier.weight(1f))
        val ink = if (isX) colors.lcdInk else colors.lcdSecondaryInk
        // Typed digits stay plain beside the caret; values are typeset as iOS's MathPrettyView.
        if (caret) Text(value, fontFamily = LcdFont, fontWeight = FontWeight.Medium, fontSize = fontSize.sp * scale, lineHeight = 1.15.em,
            color = ink, maxLines = 1, overflow = TextOverflow.StartEllipsis)
        else MathPretty(value, fontSize.sp * scale, color = ink)
        if (caret) { Spacer(Modifier.width(2.dp)); BlinkingCaret((fontSize * 0.88f * scale).dp) }
    }
    if (clip != null) DropdownMenu(menu, { menu = false }) {
        if (!isX) DropdownMenuItem({ Text("Pull $label to X") }, { menu = false; clip.pull(label) }, leadingIcon = { Icon(Icons.Default.ArrowDownward, null) })
        DropdownMenuItem({ Text("Copy Value") }, { menu = false; clip.copy(value) }, leadingIcon = { Icon(Icons.Default.ContentCopy, null) })
        if (isX) DropdownMenuItem({ Text("Paste into X") }, { menu = false; clip.paste() }, leadingIcon = { Icon(Icons.Default.ContentPaste, null) })
        DropdownMenuItem({ Text("Store to Memory (M)") }, { menu = false; clip.store(label) }, leadingIcon = { Icon(Icons.Default.Memory, null) })
    }
    }
}

/** ALG's result line with iOS's menu: Copy Value, Paste, Store to Memory (M). */
@Composable
private fun ResultMenuBox(clip: LcdClipboard?, value: String, content: @Composable () -> Unit) {
    var menu by remember { mutableStateOf(false) }
    Box(if (clip == null) Modifier else Modifier.combinedClickable(onClick = {}, onLongClick = { menu = true })) {
        content()
        if (clip != null) DropdownMenu(menu, { menu = false }) {
            DropdownMenuItem({ Text("Copy Value") }, { menu = false; clip.copy(value) }, leadingIcon = { Icon(Icons.Default.ContentCopy, null) })
            DropdownMenuItem({ Text("Paste") }, { menu = false; clip.paste() }, leadingIcon = { Icon(Icons.Default.ContentPaste, null) })
            DropdownMenuItem({ Text("Store to Memory (M)") }, { menu = false; clip.store("ANS") }, leadingIcon = { Icon(Icons.Default.Memory, null) })
        }
    }
}

/** The display's clipboard and register actions; banners (COPIED, PASTED, PULLED…) come from the engine. */
internal class LcdClipboard(private val context: Context, private val vm: CalculatorViewModel) {
    private val board get() = context.getSystemService(ClipboardManager::class.java)
    fun copy(text: String) {
        board.setPrimaryClip(ClipData.newPlainText("Coral RPN", text))
        vm.perform("""{"flash":{"text":"COPIED"}}""")
    }
    fun paste() {
        val text = board.primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
        vm.perform("""{"paste":{"text":${JSONObject.quote(text)}}}""")
    }
    fun pull(label: String) = vm.perform("""{"pullRegister":{"label":${JSONObject.quote(label)}}}""")
    fun store(label: String) = vm.perform("""{"storeRegister":{"label":${JSONObject.quote(label)},"name":"M"}}""")
}

@Composable
private fun rememberLcdClipboard(vm: CalculatorViewModel): LcdClipboard {
    val context = LocalContext.current
    return remember(vm) { LcdClipboard(context, vm) }
}

/**
 * iOS's display gestures: press and hold copies the current value; swipe left is backspace; swipe
 * right is x↔y in RPN and undo in ALG.
 */
private fun Modifier.lcdGestures(isRpn: Boolean, vm: CalculatorViewModel, onCopy: () -> Unit): Modifier =
    pointerInput(isRpn) { detectTapGestures(onLongPress = { onCopy() }) }
        .pointerInput(isRpn) {
            val threshold = 36.dp.toPx()
            var dx = 0f
            detectHorizontalDragGestures(
                onDragStart = { dx = 0f },
                onHorizontalDrag = { _, d -> dx += d },
                onDragEnd = {
                    when {
                        dx < -threshold -> vm.perform(Action.op("backspace"))
                        dx > threshold -> if (isRpn) vm.perform(Action.op("swapXY")) else vm.undo()
                    }
                },
            )
        }

/**
 * Lays [content] out at full size and, when [enabled] and it's taller than the space, again scaled
 * down (to 60% at most) so it fits; bottom-aligned.
 */
@Composable
private fun FitHeight(modifier: Modifier, enabled: Boolean, content: @Composable (scale: Float) -> Unit) {
    SubcomposeLayout(modifier) { c ->
        val loose = c.copy(minWidth = 0, minHeight = 0)
        // Measured with room to spare: the stack's own scroll would otherwise cap it at the LCD.
        fun height(scale: Float, slot: Int) = subcompose(slot) { content(scale) }.maxOf { it.measure(loose.copy(maxHeight = c.maxHeight * 4)).height }
        var scale = 1f
        if (enabled) {
            // Gaps and dividers don't scale with the text, so refine the guess a few times.
            for (pass in 0 until 3) {
                val h = height(scale, pass)
                if (h <= c.maxHeight) break
                scale = (scale * c.maxHeight / h).coerceAtLeast(0.6f)
            }
        }
        val placeables = subcompose("fit") { content(scale) }.map { it.measure(loose) }
        layout(c.maxWidth, c.maxHeight) {
            placeables.forEach { it.place((c.maxWidth - it.width) / 2, c.maxHeight - it.height) }
        }
    }
}

@Composable
private fun LcdLine(label: String, value: String, big: Boolean) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        val colors = CoralColors.current
        Text(label, style = MaterialTheme.typography.labelLarge, fontFamily = LcdFont,
            color = if (label == "X" || label == "ANS") colors.lcdAccentInk else colors.lcdSecondaryInk)
        Spacer(Modifier.weight(1f))
        MathPretty(value, if (big) 32.sp else 20.sp, weight = FontWeight.Normal)
    }
}

/** The LCD's typeface: IBM Plex Mono (SIL OFL, assets/licenses), the closest free match to iOS's SF Mono. */
internal val LcdFont = FontFamily(
    Font(R.font.ibm_plex_mono_regular, FontWeight.Normal),
    Font(R.font.ibm_plex_mono_medium, FontWeight.Medium),
    Font(R.font.ibm_plex_mono_semibold, FontWeight.SemiBold),
    Font(R.font.ibm_plex_mono_bold, FontWeight.Bold),
)

/** The annunciator strip, T, Z, Y and X with their padding. */
private val LcdMinHeight = 172.dp
private val ModeBarHeight = 48.dp

/** Eight 57 dp rows plus the divider and gaps, the divider and gaps: the keypad's height on a roomy phone. */
private val KeypadFullHeight = (PaletteStripHeight + 34 + 8 * 57 + 10 * 5 + 5).dp

/** iOS's keycap groups (KeypadKeyStyle); Primary is the black ENTER / = key. */
internal enum class KeyStyle { Digit, Function, Trig, Power, Memory, Operator, Primary, Shift, Clear }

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
private fun Keypad(
    state: DisplayState, vm: CalculatorViewModel, modifier: Modifier, compact: Boolean,
    helpMode: Boolean, shiftState: MutableState<Boolean>, inspect: (String, String?) -> Unit, onOpen: (String) -> Unit,
) {
    var shifted by shiftState
    LaunchedEffect(helpMode) { if (helpMode) shifted = false }
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val view = LocalView.current
    val layout = keypadLayout(state.isRpn)
    // CPLX and BASE swap the soft row, as on iOS; the other palettes open their workspace.
    var palette by rememberSaveable { mutableStateOf("SCI") }
    LaunchedEffect(state.error) {
        if (state.error != null && prefs.haptics) view.performHapticFeedback(if (Build.VERSION.SDK_INT >= 30) HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS)
    }
    // long: pressed and held, which runs the 2nd function directly, as on iOS.
    val press = { key: Key, long: Boolean ->
        // iOS's four strengths: light for digits, firmer for functions, a confirm for ENTER / =, a reject on errors (below).
        if (prefs.haptics) view.performHapticFeedback(when {
            long -> HapticFeedbackConstants.LONG_PRESS
            key.style == KeyStyle.Digit -> HapticFeedbackConstants.KEYBOARD_TAP
            key.style == KeyStyle.Primary && Build.VERSION.SDK_INT >= 30 -> HapticFeedbackConstants.CONFIRM
            else -> HapticFeedbackConstants.VIRTUAL_KEY
        })
        if (prefs.keyClick) view.playSoundEffect(SoundEffectConstants.CLICK)
        when {
            helpMode -> inspect(key.label, key.shiftLabel)
            key.style == KeyStyle.Shift && !long -> if (shifted) { shifted = false; onOpen("ai") } else shifted = true
            shifted || long -> {
                key.shiftScreen?.let(onOpen) ?: key.shiftAction?.let(vm::perform)
                shifted = false
            }
            else -> vm.perform(key.action)
        }
    }
    // Every row the same height, so ENTER and the number keys have the same caps, as on iOS.
    val gap = if (compact) 3.dp else 5.dp
    Column(modifier, verticalArrangement = Arrangement.spacedBy(gap)) {
        PaletteStrip(palette) { p ->
            if (helpMode) { inspect(p, null); return@PaletteStrip }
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
                soft.forEach { key -> Box(Modifier.width(58.dp)) { Row { KeyButton(key, false, compact) { press(key.copy(shiftLabel = null), it) } } } }
            }
            else -> KeyRow(soft, false, compact, Modifier.weight(34f), press)
        }
        layout.scientific.forEach { row -> KeyRow(row, shifted, compact, Modifier.weight(57f), press, state.base) }
        HorizontalDivider(Modifier.padding(vertical = if (compact) 0.dp else 2.dp), color = CoralColors.current.deckDivider)
        layout.numeric.forEach { row -> KeyRow(row, shifted, compact, Modifier.weight(57f), press, state.base) }
    }
}

/** Palette strip above the keys, in the iOS order. */
internal val Palettes = listOf("SCI", "CPLX", "MAT", "POLY", "UNIT", "BASE", "STAT", "GRAPH", "FIN", "PROG", "AI")
/** Palettes that open a workspace. */
private val PaletteScreens = mapOf("MAT" to "matrix", "POLY" to "poly", "UNIT" to "units", "STAT" to "stats", "FIN" to "finance", "GRAPH" to "graph", "PROG" to "programs", "AI" to "ai")
private const val PaletteStripHeight = 30

@Composable
private fun PaletteStrip(selected: String, onSelect: (String) -> Unit) {
    val colors = CoralColors.current
    Row(
        Modifier.height(PaletteStripHeight.dp).fillMaxWidth().background(colors.pillTrack, RoundedCornerShape(8.dp)).padding(2.dp)
            .horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(2.dp),
    ) {
        Palettes.forEach { p ->
            val opens = p in PaletteScreens || p == "SCI" || p == "CPLX" || p == "BASE"
            TextButton(
                onClick = { onSelect(p) }, enabled = opens, contentPadding = PaddingValues(horizontal = 10.dp), shape = RoundedCornerShape(6.dp),
                modifier = Modifier.fillMaxHeight(),
                colors = ButtonDefaults.textButtonColors(containerColor = if (p == selected) colors.pillSelected else Color.Transparent, contentColor = colors.pillInk),
            ) { Text(p, fontFamily = FontFamily.Monospace, fontSize = 12.sp, fontWeight = if (p == selected) FontWeight.Bold else FontWeight.Medium) }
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
    val colors = CoralColors.current
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        repeat(6) {
            Box(Modifier.weight(1f).fillMaxHeight().alpha(0.5f).background(Brush.verticalGradient(colors.cap(KeyStyle.Function).gradient), RoundedCornerShape(5.dp))
                .border(0.75.dp, colors.keyBorder, RoundedCornerShape(5.dp)))
        }
    }
}

@Composable
private fun KeyRow(row: List<Key>, shifted: Boolean, compact: Boolean, modifier: Modifier, press: (Key, Boolean) -> Unit, base: Int = 10) {
    // As on iOS, a row with any 2nd legend reserves legend space above every key, so the caps line up.
    val legends = row.any { it.shiftLabel != null }
    Row(modifier, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
        row.forEach { key -> KeyButton(key, shifted, compact, legends, dimmed = !shifted && key.style == KeyStyle.Digit && !validInBase(key.label, base)) { press(key, it) } }
    }
}

/** Upper-deck caps (the scientific rows) are a little squarer, as on iOS. */
private val UpperDeck = setOf(KeyStyle.Function, KeyStyle.Trig, KeyStyle.Power, KeyStyle.Memory, KeyStyle.Shift)

/** iOS's isDigitEnabledInCurrentBase. */
private fun validInBase(label: String, base: Int) = label.length != 1 || label[0] !in "0123456789." || when (base) {
    16 -> label != "."
    8 -> label in listOf("0", "1", "2", "3", "4", "5", "6", "7")
    2 -> label == "0" || label == "1"
    else -> true
}

/** iOS's HardwareKeyButton: the amber 2nd legend above a sculpted, colour-grouped cap. */
@Composable
private fun RowScope.KeyButton(key: Key, shifted: Boolean, compact: Boolean, reserveLegend: Boolean = key.shiftLabel != null, dimmed: Boolean = false, onPress: (long: Boolean) -> Unit) {
    val colors = CoralColors.current
    val enabled = !(shifted && key.shiftLabel != null && key.shiftAction == null && key.shiftScreen == null)
    val cap = colors.cap(key.style)
    val shape = RoundedCornerShape(if (key.style in UpperDeck) 5.dp else 6.dp)
    Column(
        Modifier.weight(key.span.toFloat()).fillMaxHeight().alpha(if (!enabled) 0.4f else if (dimmed) 0.42f else 1f),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(if (compact) 1.dp else 2.dp),
    ) {
        if (reserveLegend) {
            Box(Modifier.height(if (compact) 13.dp else 16.dp), contentAlignment = Alignment.Center) {
                key.shiftLabel?.let {
                    // While 2nd is armed every legend lights up, as on iOS.
                    Text(it, fontSize = if (compact) 11.sp else 13.sp, lineHeight = if (compact) 12.sp else 14.sp, maxLines = 1,
                        fontWeight = FontWeight.Bold, color = if (shifted) colors.amberBright else colors.amber)
                }
            }
        }
        val interaction = remember { MutableInteractionSource() }
        val pressed by interaction.collectIsPressedAsState()
        Box(
            Modifier.fillMaxWidth().weight(1f).offset(y = if (pressed) 1.4.dp else 0.dp).shadow(if (enabled && !pressed) 1.5.dp else 0.dp, shape).clip(shape)
                .background(Brush.verticalGradient(cap.gradient)).border(0.75.dp, colors.keyBorder, shape)
                .then(if (key.style == KeyStyle.Shift && shifted) Modifier.border(1.35.dp, colors.amberBright.copy(alpha = 0.85f), shape) else Modifier)
                .drawWithContent { drawContent(); if (pressed) drawRect(Color.Black.copy(alpha = 0.08f)) }
                .combinedClickable(
                    interactionSource = interaction, indication = null,
                    enabled = enabled, onClick = { onPress(false) },
                    // Press and hold runs the 2nd function, when the key has one Android can run.
                    onLongClick = if (key.shiftAction != null || key.shiftScreen != null) ({ onPress(true) }) else null,
                ),
            contentAlignment = Alignment.Center,
        ) {
            val size = when (key.style) {
                KeyStyle.Digit -> 22
                KeyStyle.Operator -> if (key.label.length > 1) 16 else 24
                KeyStyle.Primary -> 16
                else -> 16
            }
            val text: @Composable () -> Unit = {
                Text(key.label, color = cap.glyph, maxLines = 1, softWrap = false,
                    fontWeight = if (key.style == KeyStyle.Shift || key.style == KeyStyle.Primary) FontWeight.ExtraBold else FontWeight.SemiBold,
                    fontFamily = if (key.style == KeyStyle.Primary) FontFamily.Monospace else FontFamily.Default,
                    autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = (if (compact) size - 3 else size).sp),
                    // In em, so it shrinks with the font: a fixed 24 sp line forced the minimum size on short caps.
                    lineHeight = 1.15.em,
                    modifier = Modifier.padding(horizontal = 3.dp))
            }
            if (key.label == "ENTER") {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    text(); Icon(Icons.Default.ArrowUpward, null, Modifier.size(if (compact) 14.dp else 16.dp), tint = cap.glyph)
                }
            } else text()
            // The 2nd key's white LED while armed.
            if (key.style == KeyStyle.Shift && shifted) {
                Box(Modifier.align(Alignment.TopCenter).padding(top = 3.dp).size(14.dp, 2.dp).background(Color.White.copy(alpha = 0.95f), RoundedCornerShape(1.dp)))
            }
        }
    }
}

private fun fn(label: String, op: String, shiftLabel: String? = null, shiftOp: String? = null, style: KeyStyle = KeyStyle.Function) =
    Key(label, Action.op(op), style, shiftLabel, shiftOp?.let(Action::op))

private fun digit(n: String, shiftLabel: String? = null, shiftAction: String? = null) =
    Key(n, Action.digit(n), KeyStyle.Digit, shiftLabel, shiftAction)

/** The 2nd key: tap arms 2nd; press and hold opens the AI solver, as on iOS. */
internal val ShiftKey = Key("2nd", "", KeyStyle.Shift, "AI", shiftScreen = "ai")

/** Same keys, positions and 2nd functions as the iOS keypad (KeypadView.swift). */
internal fun keypadLayout(isRpn: Boolean): KeypadLayout {
    val pi = Key("π", Action.constant("π"), KeyStyle.Memory, "e", Action.constant("e"))
    val sto = Key("STO", Action.store("M"), KeyStyle.Memory, "RCL", Action.recall("M"))
    val exactDecimal = Key("S↔D", Action.op("toggleExactDecimal"), KeyStyle.Memory, "φ", Action.constant("φ"))
    val scientific = listOf(
        listOf(
            fn("GCD", "gcd", "LCM", "lcm"), fn("HYP", "hypot", "Δ%", "percentChange"), fn("FIB", "fibonacci", "P≥x", "nextPrime"),
            fn("FLR", "floor", "CEIL", "ceil"), fn("FP", "fracPart", "IP", "intPart"), fn("RND", "round", "RAN", "random"),
        ),
        listOf(
            fn("sinh", "sinh", "sinh⁻¹", "asinh"), fn("cosh", "cosh", "cosh⁻¹", "acosh"), fn("tanh", "tanh", "tanh⁻¹", "atanh"),
            fn("sin", "sin", "sin⁻¹", "asin", KeyStyle.Trig), fn("cos", "cos", "cos⁻¹", "acos", KeyStyle.Trig), fn("tan", "tan", "tan⁻¹", "atan", KeyStyle.Trig),
        ),
        listOf(
            ShiftKey, fn("ln", "ln", "eˣ", "exp"), fn("log", "log10", "10ˣ", "pow10"), fn("x²", "square", "√x", "sqrt", KeyStyle.Power),
            fn("xʸ", "power", "ʸ√x", "nthRoot", KeyStyle.Power), fn("1/x", "reciprocal", "x!", "factorial", KeyStyle.Power),
        ),
        if (isRpn) {
            listOf(
                Key("ENTER", Action.op("enter"), KeyStyle.Primary, "LASTx", Action.op("lastX"), span = 2),
                fn("x↔y", "swapXY", "R↑", "rollUp", KeyStyle.Memory), fn("R↓", "rollDown", "DROP", "drop", KeyStyle.Memory), pi, sto,
            )
        } else {
            listOf(
                fn("(", "leftParen", style = KeyStyle.Memory), fn(")", "rightParen", ",", "comma", KeyStyle.Memory),
                Key("ANS", Action.constant("ANS"), KeyStyle.Memory, "AC", Action.op("clearAll")),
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
            fn("EE", "exponent", "%", "percent", KeyStyle.Operator),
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

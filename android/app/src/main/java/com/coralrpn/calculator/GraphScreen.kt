package com.coralrpn.calculator

import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.Spacer
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.AddCircleOutline
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.RestartAlt
import androidx.compose.material.icons.filled.ZoomOut
import androidx.compose.material.icons.filled.ZoomIn
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.MutableState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

private val DefaultBounds = listOf(-8.0, 8.0, -5.0, 5.0)

/** GRAPH, as on iOS: plot functions of x (pan, pinch, tap to trace) and a numerical solver. */
@Composable
fun GraphScreen(vm: CalculatorViewModel, seed: String? = null, onClose: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(0) }
    // Up here so the solver tab can use the plotted functions and the visible range.
    val functions = rememberSaveable { mutableStateOf(listOf((seed ?: "") to true)) }
    val bounds = rememberSaveable { mutableStateOf(DefaultBounds) }
    Workspace("Graphing & Solver", onClose, help = WorkspaceHelp.Graph) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
            listOf("2D Graph", "Numerical Solver").forEachIndexed { i, label ->
                SegmentedButton(selected = tab == i, onClick = { tab = i }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
            }
        }
        if (tab == 0) GraphTab(vm, functions, bounds) else SolverTab(vm, functions.value, bounds.value, onClose)
    }
}

@Composable
private fun GraphTab(
    vm: CalculatorViewModel, functionsState: MutableState<List<Pair<String, Boolean>>>, boundsState: MutableState<List<Double>>,
) {
    val palette = graphPalette()
    // Each function: expression and whether it's plotted.
    var functions by functionsState
    var bounds by boundsState
    var traceX by rememberSaveable { mutableStateOf<Double?>(null) }
    var ys by remember { mutableStateOf<List<List<Double?>>>(emptyList()) }
    var traceY by remember { mutableStateOf<Double?>(null) }
    val plotted = functions.filter { it.second && it.first.isNotBlank() }.map { it.first }
    val plottedColors = functions.withIndex().filter { it.value.second && it.value.first.isNotBlank() }.map { palette[it.index % palette.size] }
    val samples = 300

    LaunchedEffect(plotted, bounds) {
        val q = JSONObject().put("expressions", JSONArray(plotted)).put("xMin", bounds[0]).put("xMax", bounds[1]).put("samples", samples)
        val r = vm.query(JSONObject().put("plot", q).toString()).getJSONArray("ys")
        ys = (0 until r.length()).map { i -> r.getJSONArray(i).let { a -> (0 until a.length()).map { if (a.isNull(it)) null else a.getDouble(it) } } }
    }
    LaunchedEffect(plotted.firstOrNull(), traceX) {
        val x = traceX; val f = plotted.firstOrNull()
        traceY = if (x == null || f == null) null else vm.query(JSONObject().put("evaluate", JSONObject().put("expression", f).put("x", x)).toString())
            .let { if (it.isNull("y")) null else it.getDouble("y") }
    }

    val grid = MaterialTheme.colorScheme.onSurfaceVariant
    val axis = MaterialTheme.colorScheme.onSurface
    val accent = MaterialTheme.colorScheme.primary
    Box(Modifier.fillMaxWidth().height(300.dp)) {
        Canvas(
            Modifier.fillMaxWidth().height(300.dp).clip(RoundedCornerShape(16.dp))
                .background(MaterialTheme.colorScheme.surfaceVariant)
                .pointerInput(Unit) {
                    detectTapGestures { p -> bounds.let { b -> traceX = b[0] + (b[1] - b[0]) * p.x / size.width } }
                }
                .pointerInput(Unit) {
                    detectTransformGestures { centroid, pan, zoom, _ ->
                        val (x0, x1, y0, y1) = bounds
                        val w = x1 - x0; val h = y1 - y0
                        val nw = (w / zoom).coerceIn(1e-9, 1e9); val nh = (h / zoom).coerceIn(1e-9, 1e9)
                        val ax = centroid.x / size.width; val ay = centroid.y / size.height
                        val px = x0 + w * ax - pan.x / size.width * w
                        val py = y1 - h * ay + pan.y / size.height * h
                        bounds = listOf(px - nw * ax, px - nw * ax + nw, py + nh * ay - nh, py + nh * ay)
                    }
                }
                .semantics { contentDescription = "Graph" },
        ) {
            gridAndAxes(bounds, grid, axis)
            ys.forEachIndexed { f, values -> curve(values, bounds, plottedColors.getOrElse(f) { accent }) }
            fun sx(x: Double) = point(x, 0.0, bounds).x
            traceX?.let { tx ->
                drawLine(accent.copy(alpha = 0.5f), Offset(sx(tx), 0f), Offset(sx(tx), size.height), 2f,
                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(10f, 8f)))
            }
        }
        Row(Modifier.align(Alignment.TopEnd).padding(8.dp).background(MaterialTheme.colorScheme.surface.copy(alpha = 0.8f), CircleShape)) {
            fun zoom(k: Double) {
                val (x0, x1, y0, y1) = bounds
                val cx = (x0 + x1) / 2; val rx = (x1 - x0) / 2 * k; val cy = (y0 + y1) / 2; val ry = (y1 - y0) / 2 * k
                bounds = listOf(cx - rx, cx + rx, cy - ry, cy + ry)
            }
            IconButton({ zoom(0.7) }) { Icon(Icons.Default.ZoomIn, "Zoom in") }
            IconButton({ zoom(1.4) }) { Icon(Icons.Default.ZoomOut, "Zoom out") }
            IconButton({ bounds = DefaultBounds; traceX = null }) { Icon(Icons.Default.RestartAlt, "Reset view") }
        }
    }
    traceX?.let { tx ->
        Row(Modifier.fillMaxWidth().padding(horizontal = 2.dp, vertical = 6.dp)) {
            Text("x = %.4f".format(tx), fontFamily = FontFamily.Monospace, modifier = Modifier.weight(1f))
            Text(traceY?.let { "f₁(x) = %.4f".format(it) } ?: "undefined", fontFamily = FontFamily.Monospace, color = accent)
        }
    }

    Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        SectionTitle("Functions f(x)")
        functions.forEachIndexed { i, (expr, on) ->
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Box(Modifier.size(10.dp).clip(CircleShape).background(palette[i % palette.size]))
                Text("f${subscript(i + 1)}(x) =", fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.onSurfaceVariant)
                OutlinedTextField(
                    expr, { v -> functions = functions.toMutableList().also { it[i] = v to on } }, singleLine = true,
                    placeholder = { Text("e.g. sin(x)") }, modifier = Modifier.weight(1f),
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.None, autoCorrectEnabled = false, keyboardType = KeyboardType.Ascii),
                    textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
                )
                Switch(on, { v -> functions = functions.toMutableList().also { it[i] = expr to v } })
                IconButton({ functions = functions.filterIndexed { j, _ -> j != i }.ifEmpty { listOf("" to true) } }) {
                    Icon(Icons.Default.Close, "Delete f${i + 1}")
                }
            }
        }
        Row(verticalAlignment = Alignment.CenterVertically) {
            TextButton({ functions = functions + ("" to true) }) { Icon(Icons.Default.AddCircleOutline, null); Spacer(Modifier.width(6.dp)); Text("Add Function") }
            Box(Modifier.weight(1f))
            var open by remember { mutableStateOf(false) }
            Box {
                TextButton({ open = true }) { Icon(Icons.Default.AutoAwesome, null); Spacer(Modifier.width(6.dp)); Text("Examples") }
                DropdownMenu(open, { open = false }) {
                    listOf(
                        "sin(x) & 0.25x² − 1" to listOf("sin(x)", "0.25*x^2 - 1"),
                        "sin(x) & cos(x)" to listOf("sin(x)", "cos(x)"),
                        "x³ − 3x (Cubic)" to listOf("x^3 - 3*x"),
                    ).forEach { (label, fs) -> DropdownMenuItem({ Text(label) }, { functions = fs.map { it to true }; open = false }) }
                    HorizontalDivider()
                    DropdownMenuItem({ Text("Clear All", color = MaterialTheme.colorScheme.error) }, {
                        functions = listOf("" to true); traceX = null; open = false
                    })
                }
            }
        }
    }
}

/** The solver's last result, for marking on its plot. */
private data class SolverMarks(
    val op: String, val expression: String, val roots: List<Double>, val a: Double?, val b: Double?,
    val x0: Double?, val value: Double?, val y0: Double?,
)

@Composable
private fun SolverTab(vm: CalculatorViewModel, functions: List<Pair<String, Boolean>>, view: List<Double>, onClose: () -> Unit) {
    // -2: the first plotted function; -1: the custom expression; n: functions[n].
    var source by rememberSaveable { mutableStateOf(-2) }
    var expr by rememberSaveable { mutableStateOf("x^2 - 2") }
    var a by rememberSaveable { mutableStateOf("0") }
    var b by rememberSaveable { mutableStateOf("3") }
    var x0 by rememberSaveable { mutableStateOf("1") }
    // a and b as last filled from the visible range; they follow the view until the user edits them.
    var autoA by rememberSaveable { mutableStateOf("0") }
    var autoB by rememberSaveable { mutableStateOf("3") }
    var output by rememberSaveable { mutableStateOf("") }
    // The result with π/2, √2, 1/3 in place of their decimals (null when none has such a form), and the
    // Decimal / Exact switch, kept across Compute taps like the main display's S↔D.
    var exactOutput by rememberSaveable { mutableStateOf<String?>(null) }
    var showExact by rememberSaveable { mutableStateOf(false) }
    var value by rememberSaveable { mutableStateOf<Double?>(null) }
    var marks by remember { mutableStateOf<SolverMarks?>(null) }
    // Bumped on every Compute tap, so the screen scrolls to the result even when it reads the same as before.
    var solveCount by remember { mutableStateOf(0) }
    val scroll = rememberScrollState()
    val scope = rememberCoroutineScope()
    val palette = graphPalette()

    val named = functions.indices.filter { functions[it].first.isNotBlank() }
    val index = when {
        source == -1 -> null
        source in named -> source
        else -> named.firstOrNull()
    }
    val expression = index?.let { functions[it].first } ?: expr
    val color = index?.let { palette[it % palette.size] } ?: MaterialTheme.colorScheme.primary
    fun label(i: Int) = "f${subscript(i + 1)}(x) = ${functions[i].first}"

    suspend fun useVisibleRange() {
        a = vm.query(JSONObject().put("rangeText", JSONObject().put("x", view[0])).toString()).getString("text")
        b = vm.query(JSONObject().put("rangeText", JSONObject().put("x", view[1])).toString()).getString("text")
        autoA = a; autoB = b
    }
    LaunchedEffect(Unit) { if (a == autoA && b == autoB) useVisibleRange() }

    fun run(op: String) = scope.launch {
        val q = JSONObject().put("op", op).put("expression", expression).put("a", a).put("b", b).put("x0", x0)
        val r = vm.query(JSONObject().put("graphSolve", q).toString())
        if (r.isNull("output")) return@launch
        output = r.getString("output")
        exactOutput = if (r.isNull("exactOutput")) null else r.getString("exactOutput")
        value = if (r.isNull("value")) null else r.getDouble("value")
        val roots = r.optJSONArray("roots")?.let { arr -> (0 until arr.length()).map(arr::getDouble) } ?: emptyList()
        val px = x0.trim().toDoubleOrNull()
        val y0 = if (op == "derivative" && px != null) vm.query(JSONObject().put("evaluate", JSONObject().put("expression", expression).put("x", px)).toString())
            .let { if (it.isNull("y")) null else it.getDouble("y") } else null
        marks = SolverMarks(op, expression, roots, a.trim().toDoubleOrNull(), b.trim().toDoubleOrNull(), px, value, y0)
        solveCount++
    }
    // The result is below the Compute buttons, often off screen: bring it into view once it's laid out.
    LaunchedEffect(solveCount) {
        if (solveCount == 0) return@LaunchedEffect
        withFrameNanos { }
        scroll.animateScrollTo(scroll.maxValue)
    }

    // The plot: the chosen function over a, b and x₀, with the last result marked.
    var window by remember { mutableStateOf(view) }
    var ys by remember { mutableStateOf<List<Double?>>(emptyList()) }
    val samples = 300
    // After Find Roots the plot zooms to the roots, so ones close together aren't drawn on top of each other.
    val focusRoots = marks?.takeIf { it.expression == expression }?.roots ?: emptyList()
    LaunchedEffect(expression, a, b, x0, view, focusRoots) {
        val w = vm.query(JSONObject().put("solverWindow", JSONObject().put("expression", expression).put("a", a).put("b", b)
            .put("x0", x0).put("xMin", view[0]).put("xMax", view[1]).put("roots", JSONArray(focusRoots))).toString())
        val win = listOf(w.getDouble("xMin"), w.getDouble("xMax"), w.getDouble("yMin"), w.getDouble("yMax"))
        val q = JSONObject().put("expressions", JSONArray(listOf(expression))).put("xMin", win[0]).put("xMax", win[1]).put("samples", samples)
        val r = vm.query(JSONObject().put("plot", q).toString()).getJSONArray("ys").getJSONArray(0)
        ys = (0 until r.length()).map { if (r.isNull(it)) null else r.getDouble(it) }
        window = win
    }

    Column(Modifier.verticalScroll(scroll), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        SectionTitle("Function f(x)")
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("Solve", Modifier.weight(1f))
            Picker(named.map(::label) + "Custom", index?.let(::label) ?: "Custom") { picked ->
                source = named.firstOrNull { label(it) == picked } ?: -1
                marks = null
            }
        }
        if (index == null) NumberField("f(x)", expr, KeyboardType.Ascii) { expr = it }

        val grid = MaterialTheme.colorScheme.onSurfaceVariant
        val axis = MaterialTheme.colorScheme.onSurface
        val m = marks?.takeIf { it.expression == expression }
        Canvas(
            Modifier.fillMaxWidth().height(200.dp).clip(RoundedCornerShape(16.dp)).background(MaterialTheme.colorScheme.surfaceVariant)
                .semantics { contentDescription = "Plot of $expression. $output" },
        ) {
            val win = window
            gridAndAxes(win, grid, axis)
            if (m != null && m.op == "integral" && m.a != null && m.b != null && ys.isNotEmpty()) {
                val lo = min(m.a, m.b); val hi = max(m.a, m.b); val span = win[3] - win[2]
                val area = Path()
                area.moveTo(point(lo, 0.0, win).x, point(lo, 0.0, win).y)
                ys.forEachIndexed { i, y ->
                    val x = win[0] + (win[1] - win[0]) * i / samples
                    if (y != null && x in lo..hi) point(x, y.coerceIn(win[2] - span, win[3] + span), win).let { area.lineTo(it.x, it.y) }
                }
                area.lineTo(point(hi, 0.0, win).x, point(hi, 0.0, win).y)
                area.close()
                drawPath(area, color.copy(alpha = 0.25f))
            }
            curve(ys, win, color)
            if (m != null && m.op == "derivative" && m.x0 != null && m.value != null && m.y0 != null) {
                val start = point(win[0], m.y0 + m.value * (win[0] - m.x0), win)
                val end = point(win[1], m.y0 + m.value * (win[1] - m.x0), win)
                drawLine(TangentColor, start, end, 3f, pathEffect = PathEffect.dashPathEffect(floatArrayOf(14f, 9f)))
                dot(point(m.x0, m.y0, win), TangentColor)
            }
            m?.roots?.forEach { dot(point(it, 0.0, win), color) }
        }

        SectionTitle("Interval / Point")
        NumberField("Lower bound a", a) { a = it }
        NumberField("Upper bound b", b) { b = it }
        NumberField("Derivative point x₀", x0) { x0 = it }
        TextButton({ scope.launch { useVisibleRange() } }) { Text("Use Visible Range") }
        SectionTitle("Compute")
        Button({ run("roots") }, Modifier.fillMaxWidth()) { Text("Find Roots f(x) = 0 in [a, b]") }
        Button({ run("integral") }, Modifier.fillMaxWidth()) { Text("Definite Integral ∫ₐᵇ f(x) dx") }
        Button({ run("derivative") }, Modifier.fillMaxWidth()) { Text("Derivative f'(x₀)") }
        if (output.isNotEmpty()) {
            SectionTitle("Result")
            val exact = exactOutput?.takeIf { showExact }
            if (exactOutput != null) {
                SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                    listOf("Decimal", "Exact").forEachIndexed { i, label ->
                        SegmentedButton(showExact == (i == 1), { showExact = i == 1 }, SegmentedButtonDefaults.itemShape(i, 2)) { Text(label) }
                    }
                }
            }
            Text(exact ?: output, fontFamily = FontFamily.Monospace)
            value?.let { v ->
                OutlinedButton({
                    vm.perform(JSONObject().put("pushNumber", JSONObject().put("value", v).put("exact", exact != null)).toString()); onClose()
                }) { Text("Push Result to Calculator") }
            }
        }
    }
}

@Composable
private fun graphPalette() = listOf(MaterialTheme.colorScheme.primary, Color(0xFF2E9E50), Color(0xFF8A4FD8), Color(0xFFE08A1E), Color(0xFFD9417F))

private val TangentColor = Color(0xFFE08A1E)

/** Graph coordinates (window: xMin, xMax, yMin, yMax) to canvas pixels. */
private fun DrawScope.point(x: Double, y: Double, w: List<Double>) =
    Offset(((x - w[0]) / (w[1] - w[0]) * size.width).toFloat(), (size.height - (y - w[2]) / (w[3] - w[2]) * size.height).toFloat())

private fun DrawScope.gridAndAxes(w: List<Double>, grid: Color, axis: Color) {
    val (x0, x1, y0, y1) = w
    val stepX = niceStep((x1 - x0) / 6); val stepY = niceStep((y1 - y0) / 6)
    var g = ceil(x0 / stepX) * stepX
    while (g <= x1) { val x = point(g, 0.0, w).x; drawLine(grid.copy(alpha = 0.18f), Offset(x, 0f), Offset(x, size.height), 1.5f); g += stepX }
    g = ceil(y0 / stepY) * stepY
    while (g <= y1) { val y = point(0.0, g, w).y; drawLine(grid.copy(alpha = 0.18f), Offset(0f, y), Offset(size.width, y), 1.5f); g += stepY }
    val o = point(0.0, 0.0, w)
    if (o.y in 0f..size.height) drawLine(axis.copy(alpha = 0.5f), Offset(0f, o.y), Offset(size.width, o.y), 2.5f)
    if (o.x in 0f..size.width) drawLine(axis.copy(alpha = 0.5f), Offset(o.x, 0f), Offset(o.x, size.height), 2.5f)
}

/** Evenly spaced samples over the window's x-range, lifting the pen where undefined or at a jump (asymptote). */
private fun DrawScope.curve(values: List<Double?>, w: List<Double>, color: Color) {
    if (values.size < 2) return
    val path = Path()
    var penDown = false
    var prev = 0f
    val n = values.size - 1
    values.forEachIndexed { i, y ->
        if (y != null && abs(y) < 1e6) {
            val p = point(w[0] + (w[1] - w[0]) * i / n, y, w)
            if (penDown && abs(p.y - prev) < size.height * 1.5f) path.lineTo(p.x, p.y) else { path.moveTo(p.x, p.y); penDown = true }
            prev = p.y
        } else penDown = false
    }
    drawPath(path, color, style = Stroke(width = 5f))
}

private fun DrawScope.dot(p: Offset, color: Color) {
    drawCircle(Color.White, 9f, p)
    drawCircle(color, 6.5f, p)
}

private fun niceStep(raw: Double): Double {
    val e = 10.0.pow(floor(log10(max(raw, 1e-9))))
    val f = raw / e
    return when {
        f < 1.5 -> e
        f < 3.5 -> 2 * e
        f < 7.5 -> 5 * e
        else -> 10 * e
    }
}

private fun subscript(n: Int) = n.toString().map { '₀' + (it - '0') }.joinToString("")

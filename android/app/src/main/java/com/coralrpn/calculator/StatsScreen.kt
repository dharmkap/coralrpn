package com.coralrpn.calculator

import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONArray
import org.json.JSONObject

/** One result row from the bridge: label, formatted value, and the number Push sends back. */
internal data class ResultRow(val label: String, val value: String, val push: Double?)

internal fun JSONArray?.resultRows(): List<ResultRow>? = this?.let { a ->
    (0 until a.length()).map { a.getJSONObject(it) }.map {
        ResultRow(it.getString("label"), it.getString("value"), if (it.has("push") && !it.isNull("push")) it.getDouble("push") else null)
    }
}

/** STAT, as on iOS: data lists with a 1-variable summary and regression, and distributions. */
@Composable
fun StatsScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(0) }
    val push = { v: Double -> vm.perform(JSONObject().put("pushNumber", JSONObject().put("value", v)).toString()); onClose() }
    Workspace("Statistics & Probability", onClose, help = WorkspaceHelp.Stats) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
            listOf("Data & Fit", "Distributions").forEachIndexed { i, label ->
                SegmentedButton(selected = tab == i, onClick = { tab = i }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
            }
        }
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (tab == 0) DataTab(vm, push) else DistributionsTab(vm, push)
        }
    }
}

@Composable
private fun DataTab(vm: CalculatorViewModel, push: (Double) -> Unit) {
    var xs by rememberSaveable { mutableStateOf("1, 2, 3, 4, 5") }
    var ys by rememberSaveable { mutableStateOf("2.1, 3.9, 6.2, 8.0, 9.8") }
    var model by rememberSaveable { mutableStateOf("Linear (a + bx)") }
    val reply by produceState<JSONObject?>(null, xs, ys, model) {
        value = vm.query(JSONObject().put("stats", JSONObject().put("xs", xs).put("ys", ys).put("model", model)).toString())
    }
    SectionTitle("Data Lists (comma-separated)")
    NumberField("X values", xs, KeyboardType.Text) { xs = it }
    NumberField("Y values (for 2-var regression)", ys, KeyboardType.Text) { ys = it }
    val r = reply ?: return
    r.optJSONArray("summary").resultRows()?.let { rows ->
        SectionTitle("1-Variable Summary (X)")
        rows.forEach { ResultLine(it, push) }
    }
    SectionTitle("Regression")
    val models = r.getJSONArray("models").let { a -> (0 until a.length()).map(a::getString) }
    Picker(models, model) { model = it }
    r.optJSONArray("regression").resultRows()?.forEach { ResultLine(it, push) }
        ?: Text("Provide matching X & Y lists (positive values for log/exp/power).",
            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
private fun DistributionsTab(vm: CalculatorViewModel, push: (Double) -> Unit) {
    var kind by rememberSaveable { mutableStateOf(0) }
    var x by rememberSaveable { mutableStateOf("1.96") }
    var p1 by rememberSaveable { mutableStateOf("0") }
    var p2 by rememberSaveable { mutableStateOf("1") }
    val rows by produceState<List<ResultRow>?>(null, kind, x, p1, p2) {
        val q = JSONObject().put("kind", kind).put("x", x).put("p1", p1).put("p2", p2)
        value = vm.query(JSONObject().put("distribution", q).toString()).optJSONArray("rows").resultRows()
    }
    SectionTitle("Distribution")
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        listOf("Normal", "Binomial", "Poisson").forEachIndexed { i, label ->
            SegmentedButton(selected = kind == i, onClick = { kind = i }, shape = SegmentedButtonDefaults.itemShape(i, 3), icon = {}) { Text(label) }
        }
    }
    NumberField(if (kind == 0) "x" else "k", x) { x = it }
    NumberField(listOf("Mean (μ)", "Trials (n)", "Rate (λ)")[kind], p1) { p1 = it }
    if (kind != 2) NumberField(if (kind == 0) "Std Dev (σ)" else "Prob (p)", p2) { p2 = it }
    SectionTitle("Results")
    rows?.forEach { ResultLine(it, push) } ?: Text("Enter valid numeric parameters.", color = MaterialTheme.colorScheme.onSurfaceVariant)
}

@Composable
internal fun SectionTitle(title: String) {
    Text(title, style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary, modifier = Modifier.padding(top = 8.dp))
}

@Composable
internal fun NumberField(label: String, value: String, keyboard: KeyboardType = KeyboardType.Number, onChange: (String) -> Unit) {
    OutlinedTextField(
        value, onChange, label = { Text(label) }, singleLine = true, modifier = Modifier.fillMaxWidth(),
        keyboardOptions = KeyboardOptions(keyboardType = keyboard),
        textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
    )
}

/** A result with an optional push button (↗), as iOS's statRow. */
@Composable
internal fun ResultLine(row: ResultRow, push: (Double) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(row.label, Modifier.weight(1f))
        Text(row.value, fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.onSurfaceVariant)
        row.push?.let { v ->
            IconButton(onClick = { push(v) }) { Icon(Icons.Default.NorthEast, contentDescription = "Push ${row.label}", tint = MaterialTheme.colorScheme.primary) }
        }
    }
}

@Composable
internal fun Picker(options: List<String>, selected: String, onSelect: (String) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        OutlinedButton(onClick = { open = true }) { Text(selected) }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            options.forEach { DropdownMenuItem(text = { Text(it) }, onClick = { onSelect(it); open = false }) }
        }
    }
}

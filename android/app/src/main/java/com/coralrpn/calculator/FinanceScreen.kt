package com.coralrpn.calculator

import androidx.compose.material.icons.filled.NorthEast
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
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
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.launch
import org.json.JSONObject

/** FIN, as on iOS: TVM solver (solve any field from the others) and quadratic/cubic roots. */
@Composable
fun FinanceScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(0) }
    Workspace("Finance & Polynomial", onClose, help = WorkspaceHelp.Finance) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
            listOf("TVM Finance", "Polynomial").forEachIndexed { i, label ->
                SegmentedButton(selected = tab == i, onClick = { tab = i }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
            }
        }
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (tab == 0) TvmTab(vm, onClose) else PolynomialTab(vm, onClose)
        }
    }
}

@Composable
private fun TvmTab(vm: CalculatorViewModel, onClose: () -> Unit) {
    val fields = rememberSaveable { mutableStateOf(mapOf("n" to "360", "iy" to "6.5", "pv" to "400000", "pmt" to "-2528.27", "fv" to "0")) }
    var perYear by rememberSaveable { mutableStateOf(12) }
    var begin by rememberSaveable { mutableStateOf(false) }
    var status by rememberSaveable { mutableStateOf("") }
    val scope = rememberCoroutineScope()
    fun solve(unknown: String) = scope.launch {
        val q = JSONObject().put("unknown", unknown).put("periodsPerYear", perYear).put("begin", begin)
        fields.value.forEach { (k, v) -> q.put(k, v) }
        val r = vm.query(JSONObject().put("tvm", q).toString())
        status = r.getString("status")
        if (!r.isNull("text")) fields.value = fields.value + (unknown to r.getString("text"))
    }
    SectionTitle("Time Value of Money")
    listOf(Triple("n", "N", "Periods"), Triple("iy", "I/Y", "Annual %"), Triple("pv", "PV", "Present Val"),
        Triple("pmt", "PMT", "Payment"), Triple("fv", "FV", "Future Val")).forEach { (key, label, subtitle) ->
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Column(Modifier.width(72.dp)) {
                Text(label, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.titleMedium)
                Text(subtitle, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            OutlinedTextField(
                fields.value.getValue(key), { fields.value = fields.value + (key to it) }, singleLine = true, modifier = Modifier.weight(1f),
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace, textAlign = TextAlign.End),
            )
            Button(onClick = { solve(key) }) { Text("Solve") }
            IconButton(onClick = {
                fields.value.getValue(key).trim().toDoubleOrNull()?.let {
                    vm.perform(JSONObject().put("pushNumber", JSONObject().put("value", it)).toString()); onClose()
                }
            }) { Icon(Icons.Default.NorthEast, contentDescription = "Push $label to stack", tint = MaterialTheme.colorScheme.primary) }
        }
    }
    SectionTitle("Compounding")
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Payments / Year", Modifier.weight(1f))
        Picker(listOf("1 (Annual)", "4 (Quarterly)", "12 (Monthly)"), "$perYear (${mapOf(1 to "Annual", 4 to "Quarterly", 12 to "Monthly")[perYear]})") {
            perYear = it.substringBefore(" ").toInt()
        }
    }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Begin of Period (BGN)", Modifier.weight(1f))
        Switch(begin, { begin = it })
    }
    if (status.isNotEmpty()) {
        SectionTitle("Result")
        Text(status, fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.primary)
    }
}

@Composable
private fun PolynomialTab(vm: CalculatorViewModel, onClose: () -> Unit) {
    var degree by rememberSaveable { mutableStateOf(2) }
    val coeffs = rememberSaveable { mutableStateOf(mapOf("a" to "1", "b" to "-3", "c" to "2", "d" to "0")) }
    var roots by rememberSaveable { mutableStateOf<List<String>>(emptyList()) }
    var error by rememberSaveable { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    fun request() = JSONObject().put("degree", degree).also { q -> coeffs.value.forEach { (k, v) -> q.put(k, v) } }
    SectionTitle("Degree")
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        listOf(2 to "Quadratic", 3 to "Cubic").forEachIndexed { i, (d, label) ->
            SegmentedButton(selected = degree == d, onClick = { degree = d }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
        }
    }
    Text(if (degree == 2) "ax² + bx + c" else "ax³ + bx² + cx + d", fontFamily = FontFamily.Monospace,
        color = MaterialTheme.colorScheme.onSurfaceVariant)
    SectionTitle("Coefficients")
    (if (degree == 2) listOf("a", "b", "c") else listOf("a", "b", "c", "d")).forEach { k ->
        NumberField("$k =", coeffs.value.getValue(k)) { coeffs.value = coeffs.value + (k to it) }
    }
    Button(
        onClick = {
            scope.launch {
                val r = vm.query(JSONObject().put("polynomial", request()).toString())
                error = r.optString("error").ifEmpty { null }
                roots = r.optJSONArray("roots")?.let { a -> (0 until a.length()).map(a::getString) } ?: emptyList()
            }
        },
        modifier = Modifier.fillMaxWidth(),
    ) { Text("Solve Roots") }
    error?.let { Text(it, color = MaterialTheme.colorScheme.error) }
    if (roots.isNotEmpty()) {
        SectionTitle("Roots")
        roots.forEachIndexed { i, root ->
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("x${i + 1} =", fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text(root, fontFamily = FontFamily.Monospace, modifier = Modifier.weight(1f).padding(start = 8.dp))
                OutlinedButton(onClick = {
                    vm.perform(JSONObject().put("pushRoot", request().put("index", i)).toString()); onClose()
                }) { Text("Push") }
            }
        }
    }
}

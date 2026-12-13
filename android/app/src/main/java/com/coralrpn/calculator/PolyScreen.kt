package com.coralrpn.calculator

import androidx.compose.material.icons.Icons
import androidx.compose.material3.Icon
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.automirrored.filled.ShowChart
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import org.json.JSONObject

/** POLY, as on iOS: quadratic and cubic roots (real and complex), Push to the stack, Graph to GRAPH. */
@Composable
fun PolyScreen(vm: CalculatorViewModel, onClose: () -> Unit, onGraph: (String) -> Unit) {
    Workspace("Polynomial", onClose, help = WorkspaceHelp.Poly) {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            PolynomialForm(vm, onClose, onGraph)
        }
    }
}

@Composable
private fun PolynomialForm(vm: CalculatorViewModel, onClose: () -> Unit, onGraph: (String) -> Unit) {
    // The last entry is kept in AppPrefs (also across launches), so reopening POLY after Push or Graph shows it again.
    val saved = remember { runCatching { JSONObject(vm.prefs.polyEntry) }.getOrNull() }
    var degree by rememberSaveable { mutableStateOf(saved?.optInt("degree", 2) ?: 2) }
    val coeffs = rememberSaveable {
        mutableStateOf(mapOf("a" to "1", "b" to "-3", "c" to "2", "d" to "0").mapValues { (k, v) -> saved?.optString(k, v) ?: v })
    }
    LaunchedEffect(degree, coeffs.value) {
        vm.prefs.polyEntry = JSONObject(coeffs.value).put("degree", degree).toString()
    }
    var roots by rememberSaveable { mutableStateOf<List<String>>(emptyList()) }
    var error by rememberSaveable { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    fun request() = JSONObject().put("degree", degree).also { q -> coeffs.value.forEach { (k, v) -> q.put(k, v) } }
    SectionTitle("Degree")
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        listOf(2 to "Quadratic", 3 to "Cubic").forEachIndexed { i, (d, label) ->
            SegmentedButton(selected = degree == d, onClick = { degree = d; roots = emptyList(); error = null }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
        }
    }
    Text(if (degree == 2) "ax² + bx + c = 0" else "ax³ + bx² + cx + d = 0", fontFamily = FontFamily.Monospace,
        color = MaterialTheme.colorScheme.onSurfaceVariant)
    SectionTitle("Coefficients")
    (if (degree == 2) listOf("a", "b", "c") else listOf("a", "b", "c", "d")).forEach { k ->
        NumberField("$k =", coeffs.value.getValue(k)) { coeffs.value = coeffs.value + (k to it) }
    }
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button(
            onClick = {
                scope.launch {
                    val r = vm.query(JSONObject().put("polynomial", request()).toString())
                    error = r.optString("error").ifEmpty { null }
                    roots = r.optJSONArray("roots")?.let { a -> (0 until a.length()).map(a::getString) } ?: emptyList()
                }
            },
            modifier = Modifier.weight(1f),
        ) { Text("Solve Roots") }
        OutlinedButton(onClick = {
            scope.launch {
                val r = vm.query(JSONObject().put("polynomialGraph", request()).toString())
                if (r.isNull("expression")) error = "Enter valid coefficients, with a non-zero, to graph." else onGraph(r.getString("expression"))
            }
        }) {
            Icon(Icons.AutoMirrored.Filled.ShowChart, contentDescription = null)
            Spacer(Modifier.width(6.dp))
            Text("Graph")
        }
    }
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

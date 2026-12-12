package com.coralrpn.calculator

import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Remove
import androidx.compose.material.icons.filled.SwapHoriz
import androidx.compose.material.icons.Icons
import androidx.compose.material3.Icon
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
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
import kotlinx.coroutines.launch
import org.json.JSONArray
import org.json.JSONObject

private val Operations = listOf(
    "det(A)" to "det", "A⁻¹" to "inv", "RREF(A)" to "rref", "Aᵀ" to "transpose",
    "A + B" to "add", "A − B" to "sub", "A × B" to "mul", "Ax = B" to "solve",
    "A · B" to "dot", "A ×₃ B" to "cross", "‖A‖" to "norm", "tr(A)" to "trace",
)

private fun resized(grid: List<List<String>>, rows: Int, cols: Int) =
    List(rows) { r -> List(cols) { c -> grid.getOrNull(r)?.getOrNull(c) ?: "0" } }

/** MAT, as on iOS: edit A and B (up to 4 × 4), run an operation, push the result. */
@Composable
fun MatrixScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    var a by rememberSaveable { mutableStateOf(listOf(listOf("1", "2"), listOf("3", "4"))) }
    var b by rememberSaveable { mutableStateOf(listOf(listOf("5", "6"), listOf("7", "8"))) }
    var editingB by rememberSaveable { mutableStateOf(false) }
    var lastOp by rememberSaveable { mutableStateOf<String?>(null) }
    var result by rememberSaveable { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    fun request(op: String) = JSONObject().put("op", op)
        .put("a", JSONArray(a.map(::JSONArray))).put("b", JSONArray(b.map(::JSONArray)))

    Workspace("Matrices & Vectors", onClose, help = WorkspaceHelp.Matrix) {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                SingleChoiceSegmentedButtonRow(Modifier.weight(1f)) {
                    listOf("Matrix A", "Matrix B").forEachIndexed { i, label ->
                        SegmentedButton(selected = editingB == (i == 1), onClick = { editingB = i == 1 },
                            shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
                    }
                }
                OutlinedButton(onClick = { val t = a; a = b; b = t },
                    modifier = Modifier.semantics { contentDescription = "Swap matrices A and B" }) { Icon(Icons.Default.SwapHoriz, null) }
            }
            val grid = if (editingB) b else a
            val set = { g: List<List<String>> -> if (editingB) b = g else a = g }
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Stepper("Rows", grid.size) { set(resized(grid, it, grid[0].size)) }
                Stepper("Cols", grid[0].size) { set(resized(grid, grid.size, it)) }
            }
            grid.forEachIndexed { r, row ->
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    row.forEachIndexed { c, cell ->
                        OutlinedTextField(
                            cell, { v -> set(grid.mapIndexed { i, rr -> if (i == r) rr.mapIndexed { j, x -> if (j == c) v else x } else rr }) },
                            singleLine = true, modifier = Modifier.weight(1f),
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace, textAlign = TextAlign.Center),
                        )
                    }
                }
            }
            SectionTitle("Operations")
            Operations.chunked(4).forEach { row ->
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    row.forEach { (label, op) ->
                        FilledTonalButton(
                            onClick = {
                                scope.launch {
                                    lastOp = op
                                    result = vm.query(JSONObject().put("matrix", request(op)).toString()).optString("result")
                                        .takeIf { it.isNotEmpty() && it != "null" } ?: ""
                                }
                            },
                            modifier = Modifier.weight(1f),
                            contentPadding = androidx.compose.foundation.layout.PaddingValues(horizontal = 2.dp),
                        ) { Text(label, maxLines = 1) }
                    }
                }
            }
            result?.let { r ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    SectionTitle("Result")
                    Text("", Modifier.weight(1f))
                    if (r.isNotEmpty()) Button(onClick = {
                        vm.perform(JSONObject().put("pushMatrix", request(lastOp!!)).toString()); onClose()
                    }) { Text("Push to Calculator") }
                }
                Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
                    Text(r.ifEmpty { "Dimension mismatch or singular matrix" }, fontFamily = FontFamily.Monospace, modifier = Modifier.padding(12.dp))
                }
            }
        }
    }
}

@Composable
private fun Stepper(label: String, value: Int, onChange: (Int) -> Unit) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("$label: $value")
        OutlinedButton(onClick = { onChange(value - 1) }, enabled = value > 1,
            modifier = Modifier.padding(start = 6.dp).semantics { contentDescription = "Fewer ${label.lowercase()}" }) { Icon(Icons.Default.Remove, null) }
        OutlinedButton(onClick = { onChange(value + 1) }, enabled = value < 4,
            modifier = Modifier.semantics { contentDescription = "More ${label.lowercase()}" }) { Icon(Icons.Default.Add, null) }
    }
}

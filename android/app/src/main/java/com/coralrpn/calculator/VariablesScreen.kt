package com.coralrpn.calculator

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp

/** Variables & Memory, as on iOS: store the current value under a name, tap one to recall it. */
@Composable
fun VariablesScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    val state by vm.state.collectAsState()
    var current by remember { mutableStateOf("") }
    var items by remember { mutableStateOf<List<Pair<String, String>>>(emptyList()) }
    var name by rememberSaveable { mutableStateOf("") }

    // Every action returns a new state, so the list refreshes after each store or delete.
    LaunchedEffect(state) {
        val r = vm.query("""{"variables":{}}""")
        current = r.getString("current")
        items = r.getJSONArray("items").let { a -> List(a.length()) { a.getJSONObject(it).let { o -> o.getString("name") to o.getString("value") } } }
    }
    fun store() {
        val clean = name.trim()
        if (clean.isEmpty()) return
        vm.perform(Action.store(clean))
        name = ""
    }

    Workspace("Variables", onClose) {
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            SectionTitle("Store Current Value ($current)")
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    name, { name = it }, Modifier.weight(1f), singleLine = true,
                    placeholder = { Text("Variable name (e.g. mass, v0)") },
                    keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.None, autoCorrectEnabled = false, imeAction = ImeAction.Done),
                    keyboardActions = KeyboardActions(onDone = { store() }),
                )
                Button(::store, enabled = name.isNotBlank()) { Text("Store") }
            }
            SectionTitle("Stored Variables & Registers")
            if (items.isEmpty()) {
                Text("No variables stored yet.", color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            items.forEach { (key, value) ->
                Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
                    Row(
                        Modifier.clickable(onClickLabel = "Recall $key") { vm.perform(Action.recall(key)); onClose() }.padding(start = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(key, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
                        Text(value, fontFamily = FontFamily.Monospace, maxLines = 1, overflow = TextOverflow.StartEllipsis,
                            modifier = Modifier.weight(1f).padding(horizontal = 12.dp), textAlign = androidx.compose.ui.text.style.TextAlign.End)
                        IconButton({ vm.perform(Action.memoryClear(key)) }) { Icon(Icons.Outlined.Delete, "Delete $key", tint = MaterialTheme.colorScheme.error) }
                    }
                }
            }
        }
    }
}

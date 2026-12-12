package com.coralrpn.calculator

import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.filled.SwapHoriz
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import org.json.JSONArray
import org.json.JSONObject

private data class UnitItem(val symbol: String, val name: String, val category: String)
private data class ConstantItem(val symbol: String, val name: String, val value: String)
private class UnitCatalogData(val categories: List<String>, val units: List<UnitItem>, val constants: List<ConstantItem>, val x: String)

private fun JSONArray.objects() = (0 until length()).map { getJSONObject(it) }

/** UNIT, as on iOS: category chips, a quick converter, unit list (applies the unit to X), constants. */
@Composable
fun UnitsScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    val catalog by produceState<UnitCatalogData?>(null) {
        val o = vm.query("""{"units":{}}""")
        value = UnitCatalogData(
            o.getJSONArray("categories").let { a -> (0 until a.length()).map(a::getString) },
            o.getJSONArray("units").objects().map { UnitItem(it.getString("symbol"), it.getString("name"), it.getString("category")) },
            o.getJSONArray("constants").objects().map { ConstantItem(it.getString("symbol"), it.getString("name"), it.getString("value")) },
            o.getString("x"),
        )
    }
    var tab by rememberSaveable { mutableStateOf(0) }
    var search by rememberSaveable { mutableStateOf("") }
    Workspace("Units & Constants", onClose, help = WorkspaceHelp.Units) {
        val data = catalog ?: return@Workspace
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
            listOf("Units", "Constants").forEachIndexed { i, label ->
                SegmentedButton(selected = tab == i, onClick = { tab = i }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
            }
        }
        OutlinedTextField(
            search, { search = it }, singleLine = true, modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp),
            placeholder = { Text(if (tab == 0) "Search units" else "Search constants") },
            leadingIcon = { Icon(Icons.Default.Search, null) },
        )
        if (tab == 0) UnitsTab(vm, data, search, onClose) else ConstantsTab(vm, data, search, onClose)
    }
}

@Composable
private fun UnitsTab(vm: CalculatorViewModel, data: UnitCatalogData, search: String, onClose: () -> Unit) {
    var category by rememberSaveable { mutableStateOf(data.categories.first()) }
    val shown = if (search.isNotBlank()) {
        data.units.filter { it.name.contains(search, true) || it.symbol.contains(search, true) }
    } else data.units.filter { it.category == category }
    if (search.isBlank()) {
        LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            items(data.categories) { c -> FilterChip(selected = c == category, onClick = { category = c }, label = { Text(c) }) }
        }
        QuickConverter(vm, data.units.filter { it.category == category }, data.x, onClose)
    }
    LazyColumn {
        items(shown, key = { it.symbol }) { u ->
            Row(
                Modifier.fillMaxWidth().clickable { vm.perform(Action.applyUnit(u.symbol)); onClose() }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) {
                    Text(u.name)
                    Text(u.category, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Text(u.symbol, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary)
            }
            HorizontalDivider()
        }
    }
}

@Composable
private fun QuickConverter(vm: CalculatorViewModel, units: List<UnitItem>, x: String, onClose: () -> Unit) {
    var value by rememberSaveable { mutableStateOf(x.ifEmpty { "1" }) }
    // Reset the pair when the category changes, as iOS does: first unit to second.
    var from by remember(units) { mutableStateOf(units.first().symbol) }
    var to by remember(units) { mutableStateOf(units.getOrElse(1) { units.first() }.symbol) }
    var result by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(value, from, to) {
        val q = JSONObject().put("value", value).put("from", from).put("to", to)
        result = vm.query(JSONObject().put("convert", q).toString()).optString("result").takeIf { it.isNotEmpty() && it != "null" }
    }
    Card(Modifier.fillMaxWidth().padding(vertical = 8.dp)) {
        Column(Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value, { value = it }, singleLine = true, modifier = Modifier.width(120.dp),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                    textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
                )
                UnitPicker(units, from) { from = it }
                IconButton(onClick = { val t = from; from = to; to = t }) { Icon(Icons.Default.SwapHoriz, "Swap units") }
                UnitPicker(units, to) { to = it }
            }
            result?.let { r ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("= $r", fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold,
                        color = MaterialTheme.colorScheme.primary, maxLines = 1, modifier = Modifier.weight(1f))
                    Button(onClick = {
                        val q = JSONObject().put("value", value).put("from", from).put("to", to)
                        vm.perform(JSONObject().put("pushConversion", q).toString()); onClose()
                    }) { Text("Push") }
                }
            }
        }
    }
}

@Composable
private fun UnitPicker(units: List<UnitItem>, selected: String, onSelect: (String) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        OutlinedButton(onClick = { open = true }) { Text(selected, fontFamily = FontFamily.Monospace) }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            units.forEach { u -> DropdownMenuItem(text = { Text("${u.symbol}  ${u.name}") }, onClick = { onSelect(u.symbol); open = false }) }
        }
    }
}

@Composable
private fun ConstantsTab(vm: CalculatorViewModel, data: UnitCatalogData, search: String, onClose: () -> Unit) {
    val shown = if (search.isBlank()) data.constants else data.constants.filter { it.name.contains(search, true) || it.symbol.contains(search, true) }
    LazyColumn {
        items(shown, key = { it.symbol }) { c ->
            Row(
                Modifier.fillMaxWidth().clickable {
                    vm.perform(JSONObject().put("pushConstant", JSONObject().put("symbol", c.symbol)).toString()); onClose()
                }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(Modifier.weight(1f)) {
                    Text(c.name)
                    Text(c.value, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                Text(c.symbol, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary)
            }
            HorizontalDivider()
        }
    }
}

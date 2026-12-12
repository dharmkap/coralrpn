package com.coralrpn.calculator

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import kotlin.math.roundToInt

@Composable
fun SettingsScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    BackHandler(onBack = onClose)
    val state by vm.state.collectAsStateWithLifecycle()
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val s = state.settings
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(
            Modifier.safeDrawingPadding().verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Settings", style = MaterialTheme.typography.headlineSmall, modifier = Modifier.weight(1f))
                TextButton(onClick = onClose) { Text("Done") }
            }

            Section("Display")
            Choice("Number format", listOf("NORM", "FIX", "SCI", "ENG"), s.format) { vm.configure(s.copy(format = it)) }
            if (s.format != "NORM") {
                Text("Decimal places: ${s.places}")
                Slider(
                    value = s.places.toFloat(), valueRange = 0f..12f, steps = 11,
                    onValueChange = { if (it.roundToInt() != s.places) vm.configure(s.copy(places = it.roundToInt())) },
                )
            }
            Toggle("Prefer exact symbolic display", s.preferExact) { vm.configure(s.copy(preferExact = it)) }
            Toggle("Thousands separator", s.thousandsSeparator) { vm.configure(s.copy(thousandsSeparator = it)) }
            Toggle("SI prefixes in ENG mode (k, M, µ, n)", s.siPrefixes) { vm.configure(s.copy(siPrefixes = it)) }
            Toggle("Unlimited RPN stack", s.unlimitedStack) { vm.configure(s.copy(unlimitedStack = it)) }

            Section("Feedback")
            Toggle("Haptic feedback", prefs.haptics) { vm.prefs.update(prefs.copy(haptics = it)) }
            Toggle("Key-click sound", prefs.keyClick) { vm.prefs.update(prefs.copy(keyClick = it)) }

            Section("Appearance")
            Choice("Theme", AppPrefs.Theme.entries.map { it.name }, prefs.theme.name) {
                vm.prefs.update(prefs.copy(theme = AppPrefs.Theme.valueOf(it)))
            }
        }
    }
}

@Composable
private fun Section(title: String) {
    HorizontalDivider()
    Text(title, style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
}

@Composable
private fun Toggle(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        Spacer(Modifier.padding(4.dp))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}

@Composable
private fun Choice(label: String, options: List<String>, selected: String, onSelect: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(label)
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
            options.forEachIndexed { i, option ->
                SegmentedButton(
                    selected = option == selected,
                    onClick = { onSelect(option) },
                    shape = SegmentedButtonDefaults.itemShape(i, options.size),
                    icon = {},
                ) { Text(option) }
            }
        }
    }
}

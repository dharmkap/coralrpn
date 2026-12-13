package com.coralrpn.calculator

import androidx.compose.material.icons.filled.Restore

import androidx.compose.material.icons.filled.Check

import androidx.compose.material.icons.filled.Remove

import androidx.compose.material.icons.filled.Add

import androidx.compose.material3.OutlinedIconButton

import androidx.compose.material3.AlertDialog

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.KeyboardArrowRight
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Shield
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.core.content.pm.PackageInfoCompat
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

@Composable
fun SettingsScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    BackHandler(onBack = onClose)
    val state by vm.state.collectAsStateWithLifecycle()
    val prefs by vm.prefs.values.collectAsStateWithLifecycle()
    val s = state.settings
    val version = rememberAppVersion()
    var about by rememberSaveable { mutableStateOf(false) }
    if (about) AboutSheet(version) { about = false }
    var confirmReset by rememberSaveable { mutableStateOf(false) }
    if (confirmReset) AlertDialog(
        onDismissRequest = { confirmReset = false },
        title = { Text("Reset all settings to their default values?") },
        text = { Text("This restores theme, LCD tint, font size, startup mode, stack model, angle unit, and display formatting. Your saved variables, formulas, and history will not be deleted.") },
        confirmButton = {
            TextButton({ confirmReset = false; vm.resetSettings(); onClose() }) { Text("Reset to Defaults", color = MaterialTheme.colorScheme.error) }
        },
        dismissButton = { TextButton({ confirmReset = false }) { Text("Cancel") } },
    )
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(
            Modifier.safeDrawingPadding().verticalScroll(rememberScrollState()).padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Settings", style = MaterialTheme.typography.headlineSmall, modifier = Modifier.weight(1f))
                TextButton(onClick = onClose) { Text("Done") }
            }

            Section("Appearance")
            Choice("Theme", AppPrefs.Theme.entries.map { it.name }, prefs.theme.name) {
                vm.prefs.update(prefs.copy(theme = AppPrefs.Theme.valueOf(it)))
            }
            Choice("LCD tint", AppPrefs.Tint.entries.map { it.label }, prefs.tint.label) { label ->
                vm.prefs.update(prefs.copy(tint = AppPrefs.Tint.entries.first { it.label == label }))
            }
            Stepper("Register font size: ${prefs.registerFont} pt", prefs.registerFont, 16..28, step = 2) {
                vm.prefs.update(prefs.copy(registerFont = it))
            }

            Section("Startup Mode")
            Text("Choose which mode Coral RPN opens in on launch. You can still switch between RPN and ALG anytime from the top bar.",
                style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Choice("Default startup mode", listOf("RPN", "Algebraic (ALG)"), if (prefs.startupMode == "ALG") "Algebraic (ALG)" else "RPN") {
                vm.prefs.update(prefs.copy(startupMode = if (it == "RPN") "RPN" else "ALG"))
            }

            if (prefs.startupMode == "RPN") {
                Section("RPN Stack Model")
                StackModel("Classic 4-level", "X, Y, Z, T registers with T-replication", !s.unlimitedStack) { vm.configure(s.copy(unlimitedStack = false)) }
                StackModel("Unlimited", "Scrollable L1…Ln unlimited depth", s.unlimitedStack) { vm.configure(s.copy(unlimitedStack = true)) }
            }

            Section("Math & Display")
            Choice("Angle unit", listOf("DEG", "RAD", "GRAD"), state.angle) { vm.setAngleMode(it) }
            Choice("Number format", listOf("NORM", "FIX", "SCI", "ENG"), s.format) { vm.configure(s.copy(format = it)) }
            if (s.format != "NORM") {
                Stepper("Decimal places: ${s.places}", s.places, 0..12) { vm.configure(s.copy(places = it)) }
            }
            Toggle("Prefer exact symbolic display (S↔D)", s.preferExact) { vm.configure(s.copy(preferExact = it)) }
            Toggle("Thousands separator", s.thousandsSeparator) { vm.configure(s.copy(thousandsSeparator = it)) }
            Toggle("SI prefixes in ENG mode (k, M, µ, n)", s.siPrefixes) { vm.configure(s.copy(siPrefixes = it)) }

            Section("Feedback")
            Toggle("Haptic feedback", prefs.haptics) { vm.prefs.update(prefs.copy(haptics = it)) }
            Toggle("Key-click sound", prefs.keyClick) { vm.prefs.update(prefs.copy(keyClick = it)) }

            Section("About")
            Toggle("Show splash screen on launch", prefs.showSplash) { vm.prefs.update(prefs.copy(showSplash = it)) }
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)).clickable { about = true }.padding(vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Outlined.Info, null, tint = MaterialTheme.colorScheme.primary)
                Spacer(Modifier.width(12.dp))
                Text("About Coral RPN", Modifier.weight(1f))
                Text("v${version.name}", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Icon(Icons.AutoMirrored.Filled.KeyboardArrowRight, null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
            }

            HorizontalDivider()
            TextButton({ confirmReset = true }, Modifier.fillMaxWidth()) {
                Icon(Icons.Default.Restore, null, tint = MaterialTheme.colorScheme.error)
                Spacer(Modifier.width(8.dp))
                Text("Reset Settings to Defaults", color = MaterialTheme.colorScheme.error)
            }
        }
    }
}

/** The installed version name and code, as Play shows them. */
private data class AppVersion(val name: String, val code: Long)

@Composable
private fun rememberAppVersion(): AppVersion {
    val context = LocalContext.current
    return remember {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        AppVersion(info.versionName ?: "?", PackageInfoCompat.getLongVersionCode(info))
    }
}

/** iOS's About Coral RPN sheet: logo, version and build, what the engine does, and privacy. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun AboutSheet(version: AppVersion, onDismiss: () -> Unit) {
    val uri = LocalUriHandler.current
    ModalBottomSheet(onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 20.dp).padding(bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Image(painterResource(R.drawable.ic_launcher_art), null, Modifier.size(88.dp).clip(RoundedCornerShape(20.dp)))
                Text("Coral RPN", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.SemiBold)
                Text("Scientific RPN & Algebraic Calculator", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Text("Version ${version.name} · Build ${version.code}", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            Section("Precision Engine")
            listOf(
                "Arithmetic" to "38-digit decimal + exact symbolic",
                "Input modes" to "4-level / unlimited RPN & Algebraic",
                "Capabilities" to "Complex, Base-N, units, matrix, stats, graph, TVM, programs",
                "AI assistant" to "On-device solver & camera scanner",
            ).forEach { (k, v) ->
                Row {
                    Text(k, Modifier.width(110.dp), style = MaterialTheme.typography.bodyMedium)
                    Text(v, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            Section("Privacy")
            Row(verticalAlignment = Alignment.Top) {
                Icon(Icons.Outlined.Shield, null, tint = MaterialTheme.colorScheme.primary)
                Spacer(Modifier.width(10.dp))
                Text(
                    "Calculations, history and AI answers stay on your device, with no ads, account or analytics in Coral. " +
                        "The Math Scanner recognizes text on your device with Google's ML Kit, which sends Google usage diagnostics (not your photos).",
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
            TextButton({ uri.openUri("https://coralrpn.com/privacy") }) { Text("Privacy Policy") }
        }
    }
}

@Composable
private fun Section(title: String) {
    HorizontalDivider()
    Text(title, style = MaterialTheme.typography.titleMedium, color = MaterialTheme.colorScheme.primary)
}

/** iOS's Stepper: a label with − and + buttons. */
@Composable
private fun Stepper(label: String, value: Int, range: IntRange, step: Int = 1, onChange: (Int) -> Unit) {
    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
        Text(label, Modifier.weight(1f))
        OutlinedIconButton({ onChange(value - step) }, enabled = value - step >= range.first) { Icon(Icons.Default.Remove, "Decrease") }
        Spacer(Modifier.width(8.dp))
        OutlinedIconButton({ onChange(value + step) }, enabled = value + step <= range.last) { Icon(Icons.Default.Add, "Increase") }
    }
}

/** One of iOS's RPN Stack Model rows: name, description, and a checkmark when chosen. */
@Composable
private fun StackModel(title: String, detail: String, selected: Boolean, onSelect: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(8.dp)).clickable(onClick = onSelect).padding(vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            Text(title)
            Text(detail, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        if (selected) Icon(Icons.Default.Check, "Selected", tint = MaterialTheme.colorScheme.primary)
    }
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

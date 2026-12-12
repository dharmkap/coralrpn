package com.coralrpn.calculator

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
    val version = rememberAppVersion()
    var about by rememberSaveable { mutableStateOf(false) }
    if (about) AboutSheet(version) { about = false }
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

            Section("About")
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

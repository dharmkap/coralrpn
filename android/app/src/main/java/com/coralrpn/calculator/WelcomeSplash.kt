package com.coralrpn.calculator

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Functions
import androidx.compose.material.icons.filled.Layers
import androidx.compose.material.icons.filled.TouchApp
import androidx.compose.material3.Button
import androidx.compose.material3.Checkbox
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

/**
 * iOS's WelcomeSplashView: logo, version, four feature highlights, a "Don't show this splash screen
 * again" checkbox and Get Started. [onContinue] gets whether the box was ticked.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WelcomeSplash(onContinue: (hide: Boolean) -> Unit) {
    var hide by rememberSaveable { mutableStateOf(false) }
    val context = LocalContext.current
    val version = context.packageManager.getPackageInfo(context.packageName, 0).versionName ?: ""
    ModalBottomSheet({ onContinue(hide) }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(Modifier.padding(horizontal = 22.dp).padding(bottom = 22.dp)) {
            Column(
                Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState()),
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(22.dp),
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Image(painterResource(R.drawable.ic_launcher_art), null, Modifier.size(84.dp).clip(RoundedCornerShape(20.dp)))
                    Text("Welcome to Coral RPN", style = MaterialTheme.typography.headlineSmall, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
                    Text("Precision RPN & Algebraic Scientific Calculator · v$version", style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center)
                }
                Column(
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(16.dp)).background(MaterialTheme.colorScheme.surfaceContainerHighest).padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    Feature(Icons.Default.Layers, Color(0xFFFF9500), "Classic RPN & Algebraic",
                        "Switch seamlessly between 4-level / unlimited RPN and Algebraic modes with live X ↔ ANS carry-over.")
                    Feature(Icons.Default.Functions, Color(0xFF30B0C7), "38-Digit Exact Symbolic Engine",
                        "Exact fractions, radicals, and π combinations (e.g. (15π + 8)/10) with instant S↔D toggling.")
                    Feature(Icons.Default.TouchApp, Color(0xFF007AFF), "Long-Press Shifted Keys & ? Help",
                        "Press and hold any key to trigger its amber function directly, or tap ? in the top bar to inspect any key.")
                    Feature(Icons.Default.AutoAwesome, Color(0xFFAF52DE), "On-Device AI & Workspaces",
                        "Long-press 2nd for the AI Solver & Camera Scanner, or use Graph, Polynomial, Matrix, Units, Stats, Finance, and Macros.")
                }
            }
            Row(
                Modifier.fillMaxWidth().padding(top = 12.dp).clip(RoundedCornerShape(8.dp)).clickable { hide = !hide },
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Checkbox(hide, { hide = it })
                Text("Don't show this splash screen again", style = MaterialTheme.typography.bodyMedium)
            }
            Button({ onContinue(hide) }, Modifier.fillMaxWidth().padding(top = 8.dp)) {
                Text("Get Started", style = MaterialTheme.typography.titleMedium, modifier = Modifier.padding(vertical = 6.dp))
            }
        }
    }
}

@Composable
private fun Feature(icon: ImageVector, color: Color, title: String, detail: String) {
    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
        Icon(icon, null, Modifier.size(28.dp).clip(RoundedCornerShape(7.dp)).background(color.copy(alpha = 0.14f)).padding(5.dp), tint = color)
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = MaterialTheme.typography.titleSmall, fontWeight = FontWeight.SemiBold)
            Text(detail, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

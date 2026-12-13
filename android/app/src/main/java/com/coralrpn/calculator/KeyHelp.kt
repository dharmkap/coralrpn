package com.coralrpn.calculator

import android.content.Context
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import org.json.JSONObject

/** One function's help (CoralCore's FunctionHelpDetail). */
data class KeyHelpDetail(val label: String, val title: String, val summary: String, val rpnUsage: String, val algUsage: String, val example: String)

/** Key help from key-help.json, the file iOS reads (copied into the assets at build time). */
object KeyHelpCatalog {
    @Volatile private var entries: Map<String, KeyHelpDetail>? = null

    private fun load(context: Context): Map<String, KeyHelpDetail> = entries ?: synchronized(this) {
        entries ?: runCatching {
            val o = JSONObject(context.assets.open("key-help.json").bufferedReader().readText())
            o.keys().asSequence().associateWith { k ->
                o.getJSONObject(k).let { KeyHelpDetail(it.getString("label"), it.getString("title"), it.getString("summary"), it.getString("rpnUsage"), it.getString("algUsage"), it.getString("example")) }
            }
        }.getOrDefault(emptyMap()).also { entries = it }
    }

    /** The key's help, or iOS's generic text for a key the file doesn't cover. */
    fun detail(context: Context, key: String) = load(context)[key] ?: KeyHelpDetail(
        key, key, "Executes the $key operation.", "Applies $key to the current stack register(s).", "Inserts $key into the expression.", "Tap $key to apply.",
    )
}

/** The amber of 2nd-function labels and caps on iOS. */
internal val ShiftAmber = Color(0xFFC77C02)

/** iOS's Key Reference sheet: the primary function, the 2nd function if any, and the 2nd tip. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun KeyHelpSheet(primary: String, secondary: String?, isRpn: Boolean, onQuickGuide: () -> Unit, onDismiss: () -> Unit) {
    val context = LocalContext.current
    ModalBottomSheet(onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).navigationBarsPadding().padding(start = 16.dp, end = 16.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("Key Reference", style = MaterialTheme.typography.titleLarge, modifier = Modifier.weight(1f))
                TextButton(onQuickGuide) { Text("Quick Guide") }
            }
            FunctionCard(KeyHelpCatalog.detail(context, primary), isSecondary = false, isRpn)
            secondary?.let { FunctionCard(KeyHelpCatalog.detail(context, it), isSecondary = true, isRpn) }
            Row(
                Modifier.fillMaxWidth().background(ShiftAmber.copy(alpha = 0.12f), RoundedCornerShape(10.dp)).padding(12.dp),
                verticalAlignment = Alignment.Top,
            ) {
                Icon(Icons.Default.Lightbulb, null, Modifier.size(16.dp), tint = ShiftAmber)
                Spacer(Modifier.width(8.dp))
                Text("Tip: trigger any 2nd function by tapping 2nd first, or by pressing and holding the key directly.",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

@Composable
private fun FunctionCard(d: KeyHelpDetail, isSecondary: Boolean, isRpn: Boolean) {
    Card(
        Modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant),
        border = if (isSecondary) BorderStroke(1.dp, ShiftAmber.copy(alpha = 0.45f)) else null,
    ) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    d.label, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold, fontSize = 14.sp,
                    color = if (isSecondary) Color(0xFF241402) else MaterialTheme.colorScheme.onPrimary,
                    modifier = Modifier.background(if (isSecondary) Color(0xFFF2B33D) else MaterialTheme.colorScheme.primary, RoundedCornerShape(6.dp))
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                )
                Spacer(Modifier.width(10.dp))
                Column {
                    Text(if (isSecondary) "2ND FUNCTION (AMBER)" else "PRIMARY FUNCTION", fontFamily = FontFamily.Monospace, fontSize = 10.sp,
                        fontWeight = FontWeight.Bold, color = if (isSecondary) ShiftAmber else MaterialTheme.colorScheme.onSurfaceVariant)
                    Text(d.title, style = MaterialTheme.typography.titleMedium)
                }
            }
            Text(d.summary, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            Column(
                Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceContainerHighest, RoundedCornerShape(8.dp)).padding(10.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                UsageRow("RPN", d.rpnUsage, emphasized = isRpn)
                UsageRow("ALG", d.algUsage, emphasized = !isRpn)
                UsageRow("EX", d.example, emphasized = false)
            }
        }
    }
}

@Composable
private fun UsageRow(tag: String, text: String, emphasized: Boolean) {
    Row(verticalAlignment = Alignment.Top) {
        Text(tag, fontFamily = FontFamily.Monospace, fontSize = 11.sp, fontWeight = FontWeight.Bold,
            color = if (emphasized) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.widthIn(min = 36.dp))
        Text(text, fontFamily = FontFamily.Monospace, fontSize = 13.sp,
            fontWeight = if (emphasized) FontWeight.SemiBold else FontWeight.Normal, color = MaterialTheme.colorScheme.onSurface)
    }
}

/** iOS's Quick Guide (HelpView), with Android's gestures and without the iOS-only features. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun QuickGuideSheet(onDismiss: () -> Unit) {
    val sections = listOf(
        "Secondary Functions" to listOf(
            "Every small label above a key (like x!, √x, sin⁻¹, nCr or %) is a 2nd function. Tap 2nd, then the key: for example 5, 2nd, 1/x computes 5!.",
            "Press and hold any key with a 2nd label to run its 2nd function directly, without tapping 2nd first.",
            "Tap the ? in the top bar, then any key or palette, to see what it does. Tap ? again to finish.",
        ),
        "Display Controls" to listOf(
            "Tap **DEG / RAD / GRAD**, **NORM / FIX / SCI / ENG**, **EXACT / FLT** or **DEC / HEX / OCT / BIN** in the top strip of the display to cycle modes.",
            "**Press and hold** the display to copy the current value; press and hold a register for Copy, Paste and Store to M.",
            "**Tap any upper stack row** (`Y`, `Z`, `T`, `L2+`) to pull a copy down into `X`. **Swipe left** on the display to backspace, **swipe right** to swap `x↔y` (or undo in ALG), and use the **Undo** arrow in the top bar anytime.",
        ),
        "RPN vs. Algebraic Mode" to listOf(
            "**RPN:** enter numbers first, then the operator. Example: `3`, `ENTER`, `4`, `+` gives `7`. Use `x↔y`, `R↓` and `2nd` + `ENTER` (`LASTx`) to work the stack.",
            "**ALG:** type full expressions with parentheses and live preview, then tap `=`. Example: `sin(30) + 5!`",
        ),
        "Workspaces, AI, Scanner & Explanations" to listOf(
            "The palette strip above the keys opens MAT, POLY, UNIT, STAT, GRAPH, FIN, PROG and AI; CPLX and BASE swap in extra keys. Each workspace has its own ? help.",
            "Open **AI** to ask math, unit or finance questions in plain English, see the RPN keystrokes, and push verified results to `X`.",
            "Tap the **scanner icon** inside **AI** to read a printed or handwritten equation from the camera or a photo. On phones with **Gemini Nano**, Google's on-device AI model reads it, fractions, π and √ included; otherwise text recognition does. Check the recognized expression before using it: handwriting can be misread.",
            "Tap the **✨ button** next to any entry in **History** for an explanation: written by **Gemini Nano** on phones that have it, otherwise a step-by-step breakdown.",
        ),
        "Calculate Anywhere, Widget, Backup & Sharing" to listOf(
            "Select math in any app, such as `12×7` or `convert 100 km to mi`, and choose **Calculate with Coral** from the selection menu.",
            "Add the **Last Result** widget to your home screen to see your latest answer at a glance.",
            "With Android backup on, your history, variables, formulas and programs come back when you reinstall or move to a new phone.",
            "In **Programs & Formulas**, tap **⋮** to share, export or import formulas and programs as a file, the same format as Coral on iPhone and iPad.",
        ),
    )
    ModalBottomSheet(onDismiss, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).navigationBarsPadding().padding(start = 20.dp, end = 20.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Text("Quick Guide", style = MaterialTheme.typography.titleLarge)
            sections.forEach { (heading, items) ->
                Text(heading, style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary)
                items.forEach { Text(codeSpans("• $it"), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant) }
            }
        }
    }
}

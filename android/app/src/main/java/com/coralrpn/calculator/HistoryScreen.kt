package com.coralrpn.calculator

import androidx.compose.material3.CircularProgressIndicator
import org.json.JSONObject
import androidx.compose.ui.unit.sp

import androidx.compose.ui.draw.clip

import androidx.compose.foundation.shape.RoundedCornerShape

import androidx.compose.foundation.background

import androidx.compose.foundation.rememberScrollState

import androidx.compose.foundation.verticalScroll

import androidx.compose.material3.ModalBottomSheet

import androidx.compose.material3.ExperimentalMaterial3Api

import androidx.compose.material.icons.filled.AutoAwesome

import androidx.compose.material3.IconButtonDefaults

import androidx.compose.material3.IconButton

import androidx.compose.foundation.layout.size

import androidx.compose.foundation.layout.width

import androidx.compose.foundation.layout.Spacer

import androidx.compose.material.icons.filled.Search
import androidx.compose.material.icons.Icons
import androidx.compose.material3.Icon
import android.content.Intent
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/** The History Tape, as on iOS: tap a result to push it, search, share, clear. */
@Composable
fun HistoryScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    BackHandler(onBack = onClose)
    LaunchedEffect(Unit) { vm.refreshHistory() }
    val history by vm.history.collectAsStateWithLifecycle()
    var query by rememberSaveable { mutableStateOf("") }
    var confirmClear by remember { mutableStateOf(false) }
    var explained by remember { mutableStateOf<HistoryItem?>(null) }
    explained?.let { ExplainSheet(vm, it) { explained = null } }
    val context = LocalContext.current
    val shown = if (query.isBlank()) history else history.filter {
        it.expression.contains(query, ignoreCase = true) || it.result.contains(query, ignoreCase = true)
    }

    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Column(Modifier.safeDrawingPadding().padding(horizontal = 16.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                TextButton(onClick = { confirmClear = true }, enabled = history.isNotEmpty()) { Text("Clear") }
                Text("History Tape", style = MaterialTheme.typography.titleMedium, modifier = Modifier.weight(1f).padding(start = 8.dp))
                TextButton(
                    enabled = history.isNotEmpty(),
                    onClick = {
                        val tape = history.joinToString("\n") { "[${it.mode}] ${it.expression} = ${it.result}" }
                        val send = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, tape)
                        context.startActivity(Intent.createChooser(send, null))
                    },
                ) { Text("Share") }
                TextButton(onClick = onClose) { Text("Done") }
            }
            OutlinedTextField(
                value = query, onValueChange = { query = it }, singleLine = true,
                placeholder = { Text("Search history") }, modifier = Modifier.fillMaxWidth(),
                leadingIcon = { Icon(Icons.Default.Search, null) },
            )
            if (shown.isEmpty()) {
                Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("No History Yet", style = MaterialTheme.typography.titleMedium)
                        Text("Completed RPN and Algebraic calculations appear here.", color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            } else {
                LazyColumn(Modifier.fillMaxSize()) {
                    items(shown, key = { it.id }) { item ->
                        Row(
                            Modifier.fillMaxWidth().clickable { vm.useHistory(item.id); onClose() }.padding(vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(Modifier.weight(1f)) {
                                Text(item.expression, fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                Text(item.result, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.SemiBold, style = MaterialTheme.typography.titleMedium)
                            }
                            Text(item.mode, style = MaterialTheme.typography.labelSmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            Spacer(Modifier.width(10.dp))
                            // iOS's ✨: explain this calculation.
                            IconButton({ explained = item }, Modifier.size(30.dp), colors = IconButtonDefaults.iconButtonColors(
                                containerColor = MaterialTheme.colorScheme.primary.copy(alpha = 0.12f), contentColor = MaterialTheme.colorScheme.primary,
                            )) { Icon(Icons.Default.AutoAwesome, "Explain calculation", Modifier.size(16.dp)) }
                        }
                        HorizontalDivider()
                    }
                }
            }
        }
    }

    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("Clear all calculation history?") },
            text = { Text("This permanently deletes all saved calculations from your History Tape.") },
            confirmButton = {
                TextButton(onClick = { vm.clearHistory(); confirmClear = false }) {
                    Text("Clear History", color = MaterialTheme.colorScheme.error)
                }
            },
            dismissButton = { TextButton(onClick = { confirmClear = false }) { Text("Cancel") } },
        )
    }
}

/** iOS's Explain Result sheet: Gemini Nano explains when the phone has it (iOS asks Apple Intelligence), else the Step-by-Step Breakdown. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ExplainSheet(vm: CalculatorViewModel, item: HistoryItem, onDismiss: () -> Unit) {
    // Null while asking; then the text and whether Gemini Nano wrote it.
    var explanation by remember(item.id) { mutableStateOf<Pair<String, Boolean>?>(null) }
    LaunchedEffect(item.id) {
        // iOS's instructions and prompt, word for word.
        val reply = GeminiNano.ask(
            "Explain the following scientific calculator computation clearly in 2-4 short steps.\n" +
                "Be accurate, concise, and helpful for an engineering/math student.\n" +
                "Write plain text with Unicode math (×, ÷, √, π, x², fractions as a/b). Do not use LaTeX.\n\n" +
                "Mode: ${item.mode}\nExpression: ${item.expression}\nResult: ${item.result}",
            temperature = 0.3f,
        )
        // The model writes LaTeX anyway at times.
        explanation = reply?.let { vm.query("""{"readable":{"text":${JSONObject.quote(it)}}}""").optString("text", it) to true }
            ?: (explainCalculation(item) to false)
    }
    ModalBottomSheet(onDismiss) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 16.dp).padding(bottom = 24.dp), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Text("Explain Result", style = MaterialTheme.typography.titleMedium, modifier = Modifier.align(Alignment.CenterHorizontally))
            Card {
                Text(item.expression, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                MathPretty(item.result, 28.sp, weight = FontWeight.SemiBold)
            }
            Card {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    Icon(Icons.Default.AutoAwesome, null, Modifier.size(14.dp), tint = MaterialTheme.colorScheme.primary)
                    Text(if (explanation?.second == true) "Gemini Nano Explanation" else "Step-by-Step Breakdown",
                        style = MaterialTheme.typography.labelMedium, fontWeight = FontWeight.Bold, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                explanation?.let { Text(codeSpans(it.first), style = MaterialTheme.typography.bodyMedium) } ?: Row(verticalAlignment = Alignment.CenterVertically) {
                    CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp); Spacer(Modifier.width(10.dp))
                    Text("Explaining…", style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
        }
    }
}

@Composable
private fun Card(content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).background(MaterialTheme.colorScheme.surfaceContainerHighest).padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) { content() }
}

/** iOS's explainCalculation fallback (CoralAIService.swift), word for word. */
internal fun explainCalculation(item: HistoryItem): String {
    val modeNote = if (item.mode == "RPN") "Evaluated in **RPN (Reverse Polish Notation)** mode using the stack registers (Y and X)."
    else "Evaluated in **Algebraic** mode respecting standard operator precedence (parentheses → exponents → multiply/divide → add/subtract)."
    val r = item.result
    val last = when {
        "/" in r -> "• **Exact Form:** Coral preserved an exact rational/symbolic fraction. Tap `S↔D` (`EXACT / DEC`) on the display to inspect its decimal approximation."
        "i" in r || "∠" in r -> "• **Complex Value:** Tap `R↔P` (or `2nd` + `3`) to toggle between rectangular (`a + bi`) and polar (`r ∠ θ`) forms."
        else -> "• **Tip:** Tap this entry in History to recall `$r` back onto your active register."
    }
    return "$modeNote\n\n• **Input:** `${item.expression}`\n• **Result:** `$r`\n$last"
}

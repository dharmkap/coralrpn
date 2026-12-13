package com.coralrpn.calculator

import androidx.lifecycle.compose.collectAsStateWithLifecycle

import androidx.compose.material3.CircularProgressIndicator

import androidx.compose.material.icons.filled.DocumentScanner

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.Edit
import androidx.compose.material.icons.filled.History
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.NorthWest
import androidx.compose.material3.Button
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import org.json.JSONObject

/** One Coral AI answer (the bridge's AnswerReply). */
data class AiAnswer(
    val prompt: String,
    val result: String?,
    val rpnSteps: List<String>,
    val explanation: String,
    val canPush: Boolean,
) {
    companion object {
        fun parse(o: JSONObject) = AiAnswer(
            prompt = o.getString("prompt"),
            result = o.optString("result").takeIf { o.has("result") },
            rpnSteps = o.getJSONArray("rpnSteps").let { a -> List(a.length()) { a.getString(it) } },
            explanation = o.getString("explanation"),
            canPush = o.getBoolean("canPush"),
        )
    }
}

private val SamplePrompts = listOf(
    "3*pi/2 + 4/5",
    "Convert 100 km to mi",
    "Monthly payment on 400000 at 6.5% for 30 years",
    "GCD of 48 and 18",
    "Log base 3 of 81",
    "Hypotenuse of 5 and 12",
    "15% of 240",
)


/** Coral AI, as on iOS: plain-English questions answered by Coral's own solver, with RPN keystrokes. */
@Composable
fun AiScreen(vm: CalculatorViewModel, onClose: () -> Unit, onScan: () -> Unit = {}) {
    val answers by vm.aiAnswers.collectAsState()
    val recent by vm.prefs.recentPrompts.collectAsState()
    var input by rememberSaveable { mutableStateOf("") }
    var examplesOpen by rememberSaveable { mutableStateOf(false) }
    fun run(q: String) { vm.ask(q); input = ""; examplesOpen = false }

    Workspace("Coral AI", onClose, help = WorkspaceHelp.Ai, actions = {
        if (answers.isNotEmpty()) TextButton(vm::clearAnswers) { Text("Clear") }
        IconButton(onScan) { Icon(Icons.Default.DocumentScanner, contentDescription = "Scan an equation") }
    }) {
        Row(
            Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(10.dp)).padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Default.AutoAwesome, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.primary)
            Spacer(Modifier.width(6.dp))
            Text("On-Device Coral Smart Solver (100% Offline)", style = MaterialTheme.typography.labelMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()).padding(vertical = 12.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            if (answers.isEmpty()) {
                Text("Ask in Plain English", style = MaterialTheme.typography.titleMedium)
                Text(
                    "Coral translates your question into an expression, computes it with the exact CoralCore engine (never LLM guesswork) and shows the expression and RPN keystrokes so you can check it.",
                    style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                if (recent.isNotEmpty()) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text("Recent", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                        TextButton(vm.prefs::clearPrompts) { Text("Clear Recent") }
                    }
                    recent.forEach { q -> RecentRow(q, onRun = { run(q) }, onEdit = { input = q }, onDelete = { vm.prefs.removePrompt(q) }) }
                }
                Text("Try an example", style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant)
                SamplePrompts.forEach { ExampleRow(it) { run(it) } }
            } else {
                answers.forEach { AnswerCard(it, onEdit = { input = it.prompt }, onPush = { vm.perform(JSONObject().put("pushAnswer", JSONObject().put("prompt", it.prompt)).toString()); onClose() }) }
                Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
                    TextButton({ examplesOpen = !examplesOpen }, Modifier.fillMaxWidth()) {
                        Icon(Icons.Default.Lightbulb, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp))
                        Text("Examples", Modifier.weight(1f))
                        Text(if (examplesOpen) "▲" else "▼", style = MaterialTheme.typography.labelSmall)
                    }
                    if (examplesOpen) Column(Modifier.padding(start = 10.dp, end = 10.dp, bottom = 10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        SamplePrompts.forEach { ExampleRow(it) { run(it) } }
                    }
                }
            }
        }
        Row(Modifier.padding(bottom = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedTextField(
                input, { input = it }, Modifier.weight(1f), singleLine = true,
                placeholder = { Text("Ask math, units, finance, or RPN…") },
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Send),
                keyboardActions = KeyboardActions(onSend = { run(input) }),
            )
            val solving by vm.solving.collectAsStateWithLifecycle()
            if (solving) CircularProgressIndicator(Modifier.padding(12.dp).size(24.dp), strokeWidth = 2.5.dp)
            else IconButton({ run(input) }, enabled = input.isNotBlank()) {
                Icon(Icons.AutoMirrored.Filled.Send, "Ask", tint = if (input.isNotBlank()) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun RecentRow(q: String, onRun: () -> Unit, onEdit: () -> Unit, onDelete: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(10.dp))
            .combinedClickable(onClick = onRun, onLongClick = onEdit, onLongClickLabel = "Edit in input")
            .padding(start = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(Icons.Default.History, null, Modifier.size(18.dp), tint = MaterialTheme.colorScheme.primary)
        Text(q, Modifier.weight(1f).padding(horizontal = 8.dp), maxLines = 2, overflow = TextOverflow.Ellipsis)
        IconButton(onDelete) { Icon(Icons.Default.Cancel, "Delete $q", tint = MaterialTheme.colorScheme.outline) }
    }
}

@Composable
private fun ExampleRow(text: String, onClick: () -> Unit) {
    Card(onClick, Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceContainerHigh)) {
        Row(Modifier.padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(text, Modifier.weight(1f))
            Icon(Icons.Default.NorthWest, null, Modifier.size(16.dp), tint = MaterialTheme.colorScheme.outline)
        }
    }
}

@Composable
private fun AnswerCard(a: AiAnswer, onEdit: () -> Unit, onPush: () -> Unit) {
    Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
        Column(Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(a.prompt, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                TextButton(onEdit) { Icon(Icons.Default.Edit, null, Modifier.size(14.dp)); Spacer(Modifier.width(4.dp)); Text("Edit", style = MaterialTheme.typography.labelMedium) }
            }
            a.result?.let { result ->
                Row(verticalAlignment = Alignment.CenterVertically) {
                    MathPretty(result, 24.sp, Modifier.weight(1f).padding(end = 8.dp), weight = FontWeight.SemiBold)
                    if (a.canPush) Button(onPush) { Text("Push to X") }
                }
            }
            if (a.rpnSteps.isNotEmpty()) {
                Text("RPN KEYSTROKES", fontFamily = FontFamily.Monospace, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = ShiftAmber)
                Row(Modifier.horizontalScroll(rememberScrollState()), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    a.rpnSteps.forEachIndexed { i, step ->
                        if (i > 0) Icon(Icons.AutoMirrored.Filled.ArrowForward, null, Modifier.size(12.dp), tint = MaterialTheme.colorScheme.outline)
                        Text(step, fontFamily = FontFamily.Monospace, fontSize = 12.sp, fontWeight = FontWeight.SemiBold,
                            modifier = Modifier.background(MaterialTheme.colorScheme.surfaceContainerHighest, RoundedCornerShape(5.dp)).padding(horizontal = 7.dp, vertical = 3.dp))
                    }
                }
            }
            Text(codeSpans(a.explanation), style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

/** `code` in monospace and **bold** in bold, without the marks, as iOS's Markdown text shows them. */
internal fun codeSpans(text: String) = buildAnnotatedString {
    text.split('`').forEachIndexed { i, part ->
        if (i % 2 == 1) withStyle(SpanStyle(fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Medium)) { append(part) }
        else part.split("**").forEachIndexed { j, run ->
            if (j % 2 == 1) withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(run) } else append(run)
        }
    }
}

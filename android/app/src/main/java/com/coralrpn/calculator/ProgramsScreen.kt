package com.coralrpn.calculator

import androidx.compose.material.icons.filled.Share
import java.io.File
import androidx.core.content.FileProvider
import android.content.Intent
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.size
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.filled.FiberManualRecord
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.Upload
import androidx.compose.material.icons.filled.MoreVert
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilledTonalButton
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
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONObject

private data class Formula(val id: String, val signature: String, val body: String)
private data class Program(val id: String, val name: String, val steps: String)

/** Import files are user-supplied; CoralBackup refuses anything bigger, so don't read more than this. */
private const val MaxImportBytes = 1_000_000

private fun command(name: String, vararg fields: Pair<String, Any>) =
    JSONObject().put(name, JSONObject().apply { fields.forEach { (k, v) -> put(k, v) } }).toString()

/** PROG, as on iOS: formulas & scripts, RPN keystroke programs with live recording, export and import. */
@Composable
fun ProgramsScreen(vm: CalculatorViewModel, onClose: () -> Unit) {
    val state by vm.state.collectAsState()
    var tab by rememberSaveable { mutableStateOf(0) }
    var formulas by remember { mutableStateOf<List<Formula>>(emptyList()) }
    var programs by remember { mutableStateOf<List<Program>>(emptyList()) }
    var importing by remember { mutableStateOf(false) }
    var dialog by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    val context = LocalContext.current

    // Every action returns a new state, so the lists refresh after each one.
    LaunchedEffect(state) {
        val r = vm.query("""{"programs":{}}""")
        formulas = r.getJSONArray("formulas").let { a -> (0 until a.length()).map { a.getJSONObject(it) }.map { Formula(it.getString("id"), it.getString("signature"), it.getString("body")) } }
        programs = r.getJSONArray("programs").let { a -> (0 until a.length()).map { a.getJSONObject(it) }.map { Program(it.getString("id"), it.getString("name"), it.getString("steps")) } }
        if (importing && state.message != null) { dialog = state.message; importing = false }
    }

    val exporter = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        scope.launch {
            val json = vm.query("""{"backupExport":{}}""").getString("json")
            dialog = withContext(Dispatchers.IO) {
                runCatching { context.contentResolver.openOutputStream(uri)!!.use { it.write(json.toByteArray()) } }
                    .fold({ "Exported ${formulas.size + programs.size} items." }, { "Couldn't save the file." })
            }
        }
    }
    // iOS's share sheet: the same backup file, sent to any app (Drive, Gmail, Quick Share, …).
    fun share() = scope.launch {
        val json = vm.query("""{"backupExport":{}}""").getString("json")
        val uri = withContext(Dispatchers.IO) {
            runCatching {
                val file = File(context.cacheDir, "exports").apply { mkdirs() }.resolve("Coral Formulas & Programs.json")
                file.writeText(json)
                FileProvider.getUriForFile(context, "${context.packageName}.scans", file)
            }.getOrNull()
        } ?: run { dialog = "Couldn't prepare the file."; return@launch }
        val send = Intent(Intent.ACTION_SEND).setType("application/json").putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        context.startActivity(Intent.createChooser(send, "Share Formulas & Programs"))
    }
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        uri ?: return@rememberLauncherForActivityResult
        scope.launch {
            val bytes = withContext(Dispatchers.IO) {
                runCatching { context.contentResolver.openInputStream(uri)!!.use { it.readAtMost(MaxImportBytes + 1) } }.getOrNull()
            }
            when {
                bytes == null -> dialog = "That file couldn't be read."
                bytes.size > MaxImportBytes -> dialog = "That file is too large to be a Coral backup."
                else -> { importing = true; vm.perform(command("importBackup", "json" to String(bytes))) }
            }
        }
    }

    Workspace("Programs & Formulas", onClose, help = WorkspaceHelp.Programs, actions = {
        var open by remember { mutableStateOf(false) }
        Box {
            IconButton({ open = true }) { Icon(Icons.Default.MoreVert, "Share or Import") }
            DropdownMenu(open, { open = false }) {
                DropdownMenuItem({ Text("Share Formulas & Programs…") }, leadingIcon = { Icon(Icons.Default.Share, null) }, onClick =  { open = false; share() })
                DropdownMenuItem({ Text("Export Formulas & Programs") }, leadingIcon = { Icon(Icons.Default.Upload, null) }, onClick =  { open = false; exporter.launch("Coral Formulas & Programs.json") })
                DropdownMenuItem({ Text("Import…") }, leadingIcon = { Icon(Icons.Default.Download, null) }, onClick =  { open = false; importer.launch(arrayOf("application/json", "text/plain", "application/octet-stream")) })
            }
        }
    }) {
        SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(bottom = 8.dp)) {
            listOf("Formulas & Scripts", "RPN Keystroke").forEachIndexed { i, label ->
                SegmentedButton(selected = tab == i, onClick = { tab = i }, shape = SegmentedButtonDefaults.itemShape(i, 2), icon = {}) { Text(label) }
            }
        }
        Column(Modifier.verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (tab == 0) FormulasTab(vm, formulas, state.message.takeIf { !importing })
            else KeystrokeTab(vm, programs, state.message.takeIf { !importing }, onClose)
        }
    }
    dialog?.let { AlertDialog({ dialog = null }, confirmButton = { TextButton({ dialog = null }) { Text("OK") } }, title = { Text("Import & Export") }, text = { Text(it) }) }
}

@Composable
private fun FormulasTab(vm: CalculatorViewModel, formulas: List<Formula>, message: String?) {
    var describe by rememberSaveable { mutableStateOf("") }
    var summary by rememberSaveable { mutableStateOf("") }
    var name by rememberSaveable { mutableStateOf("") }
    var params by rememberSaveable { mutableStateOf("x") }
    var body by rememberSaveable { mutableStateOf("") }
    var deleting by remember { mutableStateOf<Formula?>(null) }
    val scope = rememberCoroutineScope()

    SectionTitle("Saved Formulas & Scripts")
    formulas.forEach { f ->
        ItemCard(f.signature, f.body, actionLabel = "Run (Stack)", onAction = { vm.perform(command("runFormula", "id" to f.id)) }, onDelete = { deleting = f })
    }
    message?.let { StatusCard(it) }

    SectionTitle("New Formula / Script")
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedTextField(describe, { describe = it }, Modifier.weight(1f), singleLine = true,
            placeholder = { Text("Describe it (e.g. cylinder volume, BMI)") })
        Button(
            onClick = {
                scope.launch {
                    val t = vm.query(command("formulaTemplate", "description" to describe.trim()))
                    name = t.getString("name"); params = t.getString("parameters"); body = t.getString("body"); summary = t.getString("summary")
                }
            },
            enabled = describe.isNotBlank(),
        ) { Icon(Icons.Default.AutoAwesome, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Fill") }
    }
    if (summary.isNotEmpty()) Text(summary, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.primary)
    CodeField("Name (e.g. area)", name) { name = it }
    CodeField("Parameters (e.g. a, b)", params) { params = it }
    CodeField("Expression or script (let / if / while / return)", body, singleLine = false) { body = it }
    Button(
        onClick = {
            vm.perform(command("saveFormula", "name" to name, "parameters" to params, "body" to body))
            name = ""; params = "x"; body = ""; summary = ""
        },
        enabled = name.isNotBlank() && body.isNotBlank(),
        modifier = Modifier.fillMaxWidth(),
    ) { Text("Save Formula") }

    deleting?.let { f ->
        ConfirmDelete(f.signature, onConfirm = { vm.perform(command("deleteFormula", "id" to f.id)); deleting = null }, onDismiss = { deleting = null })
    }
}

@Composable
private fun KeystrokeTab(vm: CalculatorViewModel, programs: List<Program>, message: String?, onClose: () -> Unit) {
    var name by rememberSaveable { mutableStateOf("") }
    var deleting by remember { mutableStateOf<Program?>(null) }

    SectionTitle("Record New Keystroke Macro")
    OutlinedTextField(name, { name = it }, Modifier.fillMaxWidth(), singleLine = true,
        placeholder = { Text("Macro name or description (e.g. Cylinder Volume)") })
    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Button(
            onClick = { vm.perform(command("startRecording", "name" to name)); name = ""; onClose() },
            colors = ButtonDefaults.buttonColors(containerColor = Color(0xFFD32F2F), contentColor = Color.White),
            modifier = Modifier.weight(1f),
        ) { Icon(Icons.Default.FiberManualRecord, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Record Live") }
        FilledTonalButton(
            onClick = { vm.perform(command("addTemplate", "description" to name)); name = "" },
            enabled = name.isNotBlank(),
            modifier = Modifier.weight(1f),
        ) { Icon(Icons.Default.AutoAwesome, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Generate") }
    }
    message?.let { StatusCard(it) }

    SectionTitle("Saved Keystroke Programs")
    programs.forEach { p ->
        ItemCard(p.name, p.steps, actionLabel = "XEQ", onAction = { vm.perform(command("runProgram", "id" to p.id)); onClose() }, onDelete = { deleting = p })
    }
    deleting?.let { p ->
        ConfirmDelete(p.name, onConfirm = { vm.perform(command("deleteProgram", "id" to p.id)); deleting = null }, onDismiss = { deleting = null })
    }
}

@Composable
private fun ItemCard(title: String, detail: String, actionLabel: String, onAction: () -> Unit, onDelete: () -> Unit) {
    Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
        Column(Modifier.padding(start = 14.dp, end = 6.dp, top = 8.dp, bottom = 10.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(title, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.titleMedium,
                    color = MaterialTheme.colorScheme.primary, modifier = Modifier.weight(1f))
                IconButton(onDelete) { Icon(Icons.Outlined.Delete, "Delete $title", tint = MaterialTheme.colorScheme.error) }
                Button(onAction) { Text(actionLabel) }
            }
            Text(detail, fontFamily = FontFamily.Monospace, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
        }
    }
}

@Composable
private fun StatusCard(text: String) {
    Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.primaryContainer)) {
        Text(text, fontFamily = FontFamily.Monospace, color = MaterialTheme.colorScheme.onPrimaryContainer, modifier = Modifier.padding(12.dp))
    }
}

@Composable
private fun CodeField(label: String, value: String, singleLine: Boolean = true, onChange: (String) -> Unit) {
    OutlinedTextField(
        value, onChange, label = { Text(label) }, singleLine = singleLine,
        modifier = Modifier.fillMaxWidth().then(if (singleLine) Modifier else Modifier.heightIn(min = 100.dp)),
        keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.None, autoCorrectEnabled = false),
        textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
    )
}

@Composable
private fun ConfirmDelete(what: String, onConfirm: () -> Unit, onDismiss: () -> Unit) {
    AlertDialog(
        onDismiss,
        title = { Text("Delete $what?") },
        text = { Text("This can't be undone.") },
        confirmButton = { TextButton(onConfirm) { Text("Delete", color = MaterialTheme.colorScheme.error) } },
        dismissButton = { TextButton(onDismiss) { Text("Cancel") } },
    )
}

/** Up to [limit] bytes (InputStream.readNBytes needs API 33). */
private fun java.io.InputStream.readAtMost(limit: Int): ByteArray {
    val buf = ByteArray(limit)
    var n = 0
    while (n < limit) { val r = read(buf, n, limit - n); if (r < 0) break; n += r }
    return buf.copyOf(n)
}

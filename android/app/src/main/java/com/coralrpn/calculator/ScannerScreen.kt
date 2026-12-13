package com.coralrpn.calculator

import android.content.Context
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.net.Uri
import android.os.Build
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.DocumentScanner
import androidx.compose.material.icons.filled.Download
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import com.google.mlkit.genai.common.DownloadStatus
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.ImagePart
import com.google.mlkit.genai.prompt.TextPart
import com.google.mlkit.genai.prompt.generateContentRequest
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * iOS's Math Scanner: take or choose a photo, recognize it on the device (ML Kit through Google Play
 * services), turn the lines into calculator syntax with CoralCore's ScannedMath, then edit, check and
 * push the result or load the expression into ALG.
 */
@Composable
fun ScannerScreen(vm: CalculatorViewModel, onClose: () -> Unit, onDone: () -> Unit) {
    val context = LocalContext.current
    var photo by rememberSaveable { mutableStateOf<Uri?>(null) }
    var preview by remember { mutableStateOf<Bitmap?>(null) }
    var expression by rememberSaveable { mutableStateOf("") }
    var result by remember { mutableStateOf<String?>(null) }
    var scanning by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()
    // Gemini Nano: FeatureStatus, or null while checking / on phones without it. Downloaded only when the user asks.
    var nano by remember { mutableStateOf<Int?>(null) }
    var nanoProgress by remember { mutableStateOf<String?>(null) }
    LaunchedEffect(Unit) { nano = runCatching { Generation.getClient().run { try { checkStatus() } finally { close() } } }.getOrNull() }
    fun downloadNano() = scope.launch {
        val model = Generation.getClient()
        var total = 0L
        try {
            model.download().collect { st ->
                when (st) {
                    is DownloadStatus.DownloadStarted -> { total = st.bytesToDownload; nano = FeatureStatus.DOWNLOADING; nanoProgress = "Downloading Gemini Nano…" }
                    is DownloadStatus.DownloadProgress -> nanoProgress = "Downloading Gemini Nano… " +
                        (if (total > 0) "${st.totalBytesDownloaded * 100 / total}% of ${total / 1_000_000} MB" else "${st.totalBytesDownloaded / 1_000_000} MB")
                    is DownloadStatus.DownloadFailed -> { nano = FeatureStatus.DOWNLOADABLE; nanoProgress = "Download failed: ${st.e.message}" }
                    DownloadStatus.DownloadCompleted -> { nano = FeatureStatus.AVAILABLE; nanoProgress = null }
                }
            }
        } catch (e: Exception) { nano = FeatureStatus.DOWNLOADABLE; nanoProgress = "Download failed: ${e.localizedMessage}" }
        finally { model.close() }
    }

    fun recognize(uri: Uri) {
        photo = uri
        scanning = true
        error = null
        scope.launch {
            // Decode upright: ML Kit reads a rotated photo's text but reports its boxes in the sideways frame,
            // so a stacked fraction looked side by side. ImageDecoder applies the EXIF rotation.
            val bitmap = withContext(Dispatchers.IO) { runCatching { uprightBitmap(context, uri) }.getOrNull() }
            val image = bitmap?.let { InputImage.fromBitmap(it, 0) } ?: runCatching { InputImage.fromFilePath(context, uri) }.getOrNull()
            if (image == null) { scanning = false; error = "Could not read image."; return@launch }
            suspend fun evaluates(e: String) = vm.query("""{"scanPreview":{"expression":${JSONObject.quote(e)}}}""").optString("result").let { it.isNotEmpty() && it != "null" }
            // As on iOS: whichever read evaluates, the model first; otherwise keep the model's text to edit.
            val model = bitmap?.let { readWithGeminiNano(it) }
                ?.let { vm.query("""{"scanModel":{"text":${JSONObject.quote(it)}}}""").optString("expression") }
                ?.takeIf { it.isNotBlank() }
            expression = if (model != null && evaluates(model)) model else try {
                val ocr = vm.query("""{"scan":{"lines":${readWithMlKit(image)}}}""").optString("expression")
                if (model == null || evaluates(ocr)) ocr else model
            } catch (e: Exception) {
                model ?: run {
                    scanning = false
                    error = "Recognition failed: ${e.localizedMessage ?: "unknown error"}. Google Play services may still be downloading the text model; try again in a minute."
                    return@launch
                }
            }
            scanning = false
            if (expression.isBlank()) error = "No text detected. Try a clearer photo."
        }
    }

    val camera = remember { File(context.cacheDir, "scans").apply { mkdirs() } }
    var pending by rememberSaveable { mutableStateOf<Uri?>(null) }
    val takePicture = rememberLauncherForActivityResult(ActivityResultContracts.TakePicture()) { ok -> if (ok) pending?.let(::recognize) }
    val pickPhoto = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri -> uri?.let(::recognize) }

    LaunchedEffect(photo) {
        preview = photo?.takeIf { Build.VERSION.SDK_INT >= 28 }?.let { uri ->
            runCatching { ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { d, info, _ ->
                // A preview, not the full photo.
                val scale = (900.0 / maxOf(info.size.width, info.size.height)).coerceAtMost(1.0)
                d.setTargetSize((info.size.width * scale).toInt().coerceAtLeast(1), (info.size.height * scale).toInt().coerceAtLeast(1))
            } }.getOrNull()
        }
    }
    LaunchedEffect(expression) {
        result = if (expression.isBlank()) null else vm.query("""{"scanPreview":{"expression":${JSONObject.quote(expression)}}}""").optString("result").takeIf { it.isNotEmpty() && it != "null" }
    }

    Workspace("Math Scanner", onClose) {
        Column(Modifier.weight(1f).verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.spacedBy(14.dp)) {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                Button({
                    val file = File(camera, "scan-${System.currentTimeMillis()}.jpg")
                    pending = FileProvider.getUriForFile(context, "${context.packageName}.scans", file)
                    takePicture.launch(pending!!)
                }, Modifier.weight(1f)) {
                    Icon(Icons.Default.CameraAlt, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Camera")
                }
                OutlinedButton({ pickPhoto.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) }, Modifier.weight(1f)) {
                    Icon(Icons.Default.PhotoLibrary, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Choose Photo")
                }
            }
            preview?.let {
                Image(it.asImageBitmap(), "Scanned photo", Modifier.fillMaxWidth().heightIn(max = 180.dp).clip(RoundedCornerShape(10.dp)), contentScale = ContentScale.Fit)
            } ?: if (photo == null) {
                Column(
                    Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(12.dp)).padding(24.dp),
                    horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(Icons.Default.DocumentScanner, null, Modifier.size(36.dp), tint = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text("Scan a printed or handwritten equation. Recognition runs on your device.",
                        style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            } else Unit
            if (nano == FeatureStatus.DOWNLOADABLE || nano == FeatureStatus.DOWNLOADING) Column(
                Modifier.fillMaxWidth().background(MaterialTheme.colorScheme.surfaceVariant, RoundedCornerShape(12.dp)).padding(14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text("Handwriting, π and √ read far better with Gemini Nano, Google's on-device AI model. It runs on your phone; nothing is uploaded.",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                nanoProgress?.let { Text(it, style = MaterialTheme.typography.bodySmall) }
                if (nano == FeatureStatus.DOWNLOADABLE) FilledTonalButton({ downloadNano() }) {
                    Icon(Icons.Default.Download, null, Modifier.size(18.dp)); Spacer(Modifier.width(6.dp)); Text("Download Gemini Nano")
                }
            }
            if (scanning) Row(verticalAlignment = Alignment.CenterVertically) {
                CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp); Spacer(Modifier.width(10.dp)); Text("Recognizing math…")
            }
            error?.let { Text(it, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodyMedium) }

            Text("Recognized Expression (editable)", style = MaterialTheme.typography.titleSmall)
            OutlinedTextField(
                expression, { expression = it }, Modifier.fillMaxWidth(), singleLine = true,
                placeholder = { Text("e.g. (3*pi/2) + 4/5", fontFamily = FontFamily.Monospace) },
                textStyle = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
                keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.None, autoCorrectEnabled = false),
            )
            Row(verticalAlignment = Alignment.Top) {
                Icon(Icons.Default.WarningAmber, null, Modifier.size(16.dp), tint = ShiftAmber)
                Spacer(Modifier.width(6.dp))
                Text("Recognition can misread symbols, especially handwriting, π, √, exponents and how far a fraction bar reaches. Check the expression before you use the result.",
                    style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
            result?.let { value ->
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("=", fontFamily = LcdFont, fontSize = 22.sp, color = MaterialTheme.colorScheme.primary)
                    MathPretty(value, 24.sp, weight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary)
                }
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Button({ vm.perform("""{"pushExpression":{"expression":${JSONObject.quote(expression)}}}"""); onDone() }) { Text("Push Result to X") }
                    FilledTonalButton({ vm.perform("""{"loadExpression":{"expression":${JSONObject.quote(expression)}}}"""); onDone() }) { Text("Load in ALG") }
                }
            }
        }
    }
}

private fun uprightBitmap(context: Context, uri: Uri): Bitmap? = if (Build.VERSION.SDK_INT < 28) null else
    ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { d, info, _ ->
        val scale = (2400.0 / maxOf(info.size.width, info.size.height)).coerceAtMost(1.0)
        d.setTargetSize((info.size.width * scale).toInt().coerceAtLeast(1), (info.size.height * scale).toInt().coerceAtLeast(1))
        d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
    }

/**
 * Gemini Nano reads the image itself, so stacked fractions, π and √ survive (iOS uses Apple's on-device model the same way).
 * Null when the phone has no Gemini Nano, or it isn't downloaded yet, or it gives no answer.
 */
// ponytail: never starts the model download itself (AICore's is several GB); phones that ship with it use it.
private suspend fun readWithGeminiNano(bitmap: Bitmap): String? = runCatching {
    val model = Generation.getClient()
    try {
        if (model.checkStatus() != FeatureStatus.AVAILABLE) return@runCatching null
        // LaTeX is the model's native form and comes back stable (as on iOS).
        model.generateContent(generateContentRequest(ImagePart(bitmap), TextPart(
            "Transcribe the one handwritten or printed math expression in this image as LaTeX. A horizontal line with writing above and below it is a fraction bar: write it as \\frac{what is above}{what is below}. Copy every symbol exactly (π as \\pi, a root sign as \\sqrt{}); do not simplify, evaluate or rewrite. Leave out an = at the end. Output only the LaTeX."
        )) { temperature = 0f }).candidates.firstOrNull()?.text?.takeIf { it.isNotBlank() }
    } finally { model.close() }
}.getOrNull()

/** ML Kit's text reader: lines with boxes, for CoralCore's ScannedMath. Throws when recognition fails. */
private suspend fun readWithMlKit(image: InputImage): JSONArray = suspendCancellableCoroutine { cont ->
    TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(image)
        .addOnSuccessListener { text ->
            val lines = text.textBlocks.flatMap { it.lines }.filter { it.boundingBox != null }
            // ScannedMath compares positions only: scale by the text's extent, origin at the bottom left (Vision's).
            val w = lines.maxOfOrNull { it.boundingBox!!.right }?.coerceAtLeast(1)?.toDouble() ?: 1.0
            val h = lines.maxOfOrNull { it.boundingBox!!.bottom }?.coerceAtLeast(1)?.toDouble() ?: 1.0
            cont.resume(JSONArray(lines.map { l ->
                val b = l.boundingBox!!
                JSONObject().put("text", l.text).put("minX", b.left / w).put("maxX", b.right / w)
                    .put("minY", 1 - b.bottom / h).put("maxY", 1 - b.top / h)
            }))
        }
        .addOnFailureListener { cont.resumeWithException(it) }
}

package com.coralrpn.calculator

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
import kotlinx.coroutines.launch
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

    fun recognize(uri: Uri) {
        photo = uri
        scanning = true
        error = null
        // Decode upright: ML Kit reads a rotated photo's text but reports its boxes in the sideways frame,
        // so a stacked fraction looked side by side. ImageDecoder applies the EXIF rotation.
        val image = try {
            if (Build.VERSION.SDK_INT >= 28) InputImage.fromBitmap(ImageDecoder.decodeBitmap(ImageDecoder.createSource(context.contentResolver, uri)) { d, info, _ ->
                val scale = (2400.0 / maxOf(info.size.width, info.size.height)).coerceAtMost(1.0)
                d.setTargetSize((info.size.width * scale).toInt().coerceAtLeast(1), (info.size.height * scale).toInt().coerceAtLeast(1))
                d.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }, 0) else InputImage.fromFilePath(context, uri)
        } catch (e: Exception) {
            scanning = false; error = "Could not read image."; return
        }
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(image)
            .addOnSuccessListener { text ->
                val lines = text.textBlocks.flatMap { it.lines }.filter { it.boundingBox != null }
                // ScannedMath compares positions only: scale by the text's extent, origin at the bottom left (Vision's).
                val w = lines.maxOfOrNull { it.boundingBox!!.right }?.coerceAtLeast(1)?.toDouble() ?: 1.0
                val h = lines.maxOfOrNull { it.boundingBox!!.bottom }?.coerceAtLeast(1)?.toDouble() ?: 1.0
                val json = JSONArray(lines.map { l ->
                    val b = l.boundingBox!!
                    JSONObject().put("text", l.text).put("minX", b.left / w).put("maxX", b.right / w)
                        .put("minY", 1 - b.bottom / h).put("maxY", 1 - b.top / h)
                })
                scope.launch {
                    expression = vm.query("""{"scan":{"lines":$json}}""").optString("expression")
                    scanning = false
                    if (expression.isBlank()) error = "No text detected. Try a clearer photo."
                }
            }
            .addOnFailureListener { e ->
                scanning = false
                error = "Recognition failed: ${e.localizedMessage ?: "unknown error"}. Google Play services may still be downloading the text model; try again in a minute."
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

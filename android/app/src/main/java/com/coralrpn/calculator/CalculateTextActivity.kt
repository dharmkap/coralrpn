package com.coralrpn.calculator

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.coralrpn.bridge.CoralBridge
import kotlinx.coroutines.withContext
import org.json.JSONObject

/**
 * "Calculate with Coral" in any app's text-selection menu: Android's counterpart to iOS's Siri
 * "Calculate" intent. The same solver answers math, unit and finance questions; the result can be
 * copied or, where the selection is editable, put in its place.
 */
class CalculateTextActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Text from another app: only a question's worth is read.
        val question = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()?.trim()?.take(MaxLength).orEmpty()
        val readOnly = intent.getBooleanExtra(Intent.EXTRA_PROCESS_TEXT_READONLY, true)
        setContent {
            CoralTheme {
                var answer by remember { mutableStateOf<AiAnswer?>(null) }
                LaunchedEffect(question) {
                    if (question.isNotEmpty()) answer = withContext(EngineThread) {
                        AiAnswer.parse(JSONObject(CoralBridge.query(JSONObject().put("solve", JSONObject().put("prompt", question)).toString())))
                    }
                }
                val result = answer?.result
                AlertDialog(
                    onDismissRequest = ::finish,
                    title = { Text("Coral RPN") },
                    text = {
                        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(question, fontFamily = LcdFont, style = MaterialTheme.typography.bodyMedium, maxLines = 3,
                                overflow = TextOverflow.Ellipsis, color = MaterialTheme.colorScheme.onSurfaceVariant)
                            when {
                                question.isEmpty() -> Text("Select some math to calculate.")
                                answer == null -> Text("Calculating…")
                                result != null -> MathPretty(result, 28.sp, weight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary)
                                else -> Text(codeSpans(answer!!.explanation), style = MaterialTheme.typography.bodyMedium)
                            }
                        }
                    },
                    confirmButton = {
                        if (result != null && !readOnly) TextButton({ setResult(RESULT_OK, Intent().putExtra(Intent.EXTRA_PROCESS_TEXT, result)); finish() }) { Text("Replace") }
                        else TextButton(::finish) { Text("Done") }
                    },
                    dismissButton = {
                        if (result != null) TextButton({
                            getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Coral RPN", result))
                            finish()
                        }) { Text("Copy") }
                    },
                )
            }
        }
    }

    private companion object { const val MaxLength = 500 }
}

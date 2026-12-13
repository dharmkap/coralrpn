package com.coralrpn.calculator

import android.graphics.Bitmap
import com.google.mlkit.genai.common.FeatureStatus
import com.google.mlkit.genai.prompt.Generation
import com.google.mlkit.genai.prompt.ImagePart
import com.google.mlkit.genai.prompt.TextPart
import com.google.mlkit.genai.prompt.generateContentRequest

/**
 * Gemini Nano through ML Kit's GenAI Prompt API: Android's counterpart of Apple's on-device model on iOS.
 * It lives in the system's AICore service, shared by all apps; Coral never bundles or downloads it unasked.
 */
internal object GeminiNano {
    /** FeatureStatus, or null on phones without AICore. */
    suspend fun status(): Int? = runCatching { Generation.getClient().run { try { checkStatus() } finally { close() } } }.getOrNull()

    /** The model's answer, or null when it isn't on the phone, fails or says nothing. */
    suspend fun ask(prompt: String, image: Bitmap? = null, temperature: Float = 0f): String? = runCatching {
        val model = Generation.getClient()
        try {
            if (model.checkStatus() != FeatureStatus.AVAILABLE) return@runCatching null
            val text = TextPart(prompt)
            val request = if (image != null) generateContentRequest(ImagePart(image), text) { this.temperature = temperature }
                else generateContentRequest(text) { this.temperature = temperature }
            model.generateContent(request).candidates.firstOrNull()?.text?.takeIf { it.isNotBlank() }
        } finally { model.close() }
    }.getOrNull()
}

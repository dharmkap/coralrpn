package com.coralrpn.calculator

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.coralrpn.bridge.CoralBridge
import org.json.JSONArray
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** The Phase 2 gate: Android gives the same display as iOS for every golden vector. */
@RunWith(AndroidJUnit4::class)
class GoldenVectorsTest {
    @Test
    fun everyVectorMatchesTheSwiftEngine() {
        val vectors = JSONArray(
            InstrumentationRegistry.getInstrumentation().context.assets.open("vectors.json").bufferedReader().readText()
        )
        val failures = mutableListOf<String>()
        for (i in 0 until vectors.length()) {
            val v = vectors.getJSONObject(i)
            CoralBridge.reset()
            CoralBridge.setInputMode(v.getString("mode"))
            var reply = CoralBridge.setAngleMode(v.getString("angle"))
            val actions = v.getJSONArray("actions")
            for (a in 0 until actions.length()) reply = CoralBridge.perform(actions.getString(a))
            if (reply != v.getString("expected")) failures += "${v.getString("name")}: got $reply"
        }
        assertTrue("${failures.size} of ${vectors.length()} vectors differ:\n" + failures.take(10).joinToString("\n"), failures.isEmpty())
        assertTrue("no vectors loaded", vectors.length() > 400)
    }

    @Test
    fun everyKeypadActionIsAccepted() {
        for (isRpn in listOf(true, false)) {
            CoralBridge.reset()
            CoralBridge.setInputMode(if (isRpn) "RPN" else "ALG")
            val softKeys = listOf("CPLX", "BASE", "SCI").flatMap { p -> listOf(10, 16).flatMap { b -> softRow(p, b, 64, true).orEmpty() } }
            for (key in (keypadLayout(isRpn).allKeys + softKeys).filter { it.style != KeyStyle.Shift }) {
                for ((label, action) in listOfNotNull(key.label to key.action, key.shiftAction?.let { key.shiftLabel to it })) {
                    val reply = CoralBridge.perform(action)
                    assertTrue("key $label was refused: $reply", !reply.contains("bridgeError"))
                }
            }
        }
    }
}

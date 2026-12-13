package com.coralrpn.calculator

import android.view.KeyEvent
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.coralrpn.bridge.CoralBridge
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class HardwareKeysTest {
    private fun key(char: Char?, code: Int = KeyEvent.KEYCODE_UNKNOWN, ctrl: Boolean = false, rpn: Boolean = true) =
        hardwareKey(code, char, ctrl, rpn)

    @Test fun mapsLikeIos() {
        assertEquals(HardwareKey.Perform(Action.digit("7")), key('7'))
        assertEquals(HardwareKey.Perform(Action.op("enter")), key(null, KeyEvent.KEYCODE_ENTER))
        assertEquals(HardwareKey.Perform(Action.op("evaluate")), key(null, KeyEvent.KEYCODE_ENTER, rpn = false))
        assertEquals(HardwareKey.Perform(Action.op("swapXY")), key(null, KeyEvent.KEYCODE_TAB))
        assertNull(key(null, KeyEvent.KEYCODE_TAB, rpn = false))
        assertEquals(HardwareKey.Undo, key('z', KeyEvent.KEYCODE_Z, ctrl = true))
        // HEX: a–f are digits; otherwise e is the exponent key.
        assertEquals(HardwareKey.Perform(Action.digit("E")), hardwareKey(KeyEvent.KEYCODE_UNKNOWN, 'e', false, true, hex = true))
        assertEquals(HardwareKey.Perform(Action.digit("C")), hardwareKey(KeyEvent.KEYCODE_UNKNOWN, 'c', false, true, hex = true))
        assertEquals(HardwareKey.Perform(Action.op("exponent")), key('e'))
        assertNull(key('q'))
    }

    @Test fun everyMappedActionIsAccepted() {
        val chars = "0123456789.+-*/^!%(),=eEsctlp"
        for (rpn in listOf(true, false)) {
            CoralBridge.reset()
            CoralBridge.setInputMode(if (rpn) "RPN" else "ALG")
            val codes = listOf(KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_DEL, KeyEvent.KEYCODE_ESCAPE, KeyEvent.KEYCODE_TAB)
            val actions = chars.map { key(it, rpn = rpn) } + codes.map { key(null, it, rpn = rpn) }
            for (a in actions.filterIsInstance<HardwareKey.Perform>()) {
                val reply = CoralBridge.perform(a.actionJson)
                assert(!reply.contains("bridgeError")) { "${a.actionJson} → $reply" }
            }
        }
    }
}

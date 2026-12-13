package com.coralrpn.calculator

import android.view.KeyEvent

/** What a hardware key does on the calculator screen, as ContentView.handleHardwareKey on iOS. */
internal sealed interface HardwareKey {
    data class Perform(val actionJson: String) : HardwareKey
    data object Undo : HardwareKey
}

internal fun hardwareKey(keyCode: Int, char: Char?, ctrlOrMeta: Boolean, isRpn: Boolean, hex: Boolean = false): HardwareKey? {
    if (ctrlOrMeta) return if (keyCode == KeyEvent.KEYCODE_Z) HardwareKey.Undo else null
    val op = { name: String -> HardwareKey.Perform(Action.op(name)) }
    when (keyCode) {
        KeyEvent.KEYCODE_ENTER, KeyEvent.KEYCODE_NUMPAD_ENTER -> return op(if (isRpn) "enter" else "evaluate")
        KeyEvent.KEYCODE_DEL -> return op("backspace")
        KeyEvent.KEYCODE_ESCAPE -> return op("clearEntry")
        KeyEvent.KEYCODE_TAB -> return if (isRpn) op("swapXY") else null
    }
    // In HEX, a–f type hex digits (before e = exponent, c = cos), as iOS.
    if (hex && char != null && char in "abcdefABCDEF") return HardwareKey.Perform(Action.digit(char.uppercase()))
    return when (char) {
        in '0'..'9', '.' -> HardwareKey.Perform(Action.digit(char.toString()))
        '+' -> op("add")
        '-' -> op("subtract")
        '*' -> op("multiply")
        '/' -> op("divide")
        '^' -> op("power")
        '!' -> op("factorial")
        '%' -> op("percent")
        '(' -> op("leftParen")
        ')' -> op("rightParen")
        ',' -> op("comma")
        '=' -> op(if (isRpn) "enter" else "evaluate")
        'e', 'E' -> op("exponent")
        's' -> op("sin")
        'c' -> op("cos")
        't' -> op("tan")
        'l' -> op("ln")
        'p' -> HardwareKey.Perform(Action.constant("π"))
        else -> null
    }
}

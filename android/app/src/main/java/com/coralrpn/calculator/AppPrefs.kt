package com.coralrpn.calculator

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray

/** Preferences that only the Android app has; engine settings live in the engine snapshot. */
class AppPrefs(context: Context) {
    enum class Theme { System, Light, Dark }

    enum class Tint(val label: String) { Ivory("Warm Ivory"), Sage("Sage Green") }

    data class Values(
        val haptics: Boolean = true,
        val keyClick: Boolean = false,
        val theme: Theme = Theme.System,
        val tint: Tint = Tint.Ivory,
        /** iOS's Register Font Size, 16–28 in steps of 2. */
        val registerFont: Int = 24,
        /** "RPN" or "ALG": the mode Coral opens in. */
        val startupMode: String = "RPN",
        val showSplash: Boolean = true,
    )

    private val store = context.getSharedPreferences("coral", Context.MODE_PRIVATE)
    private val _values = MutableStateFlow(
        Values(
            haptics = store.getBoolean("haptics", true),
            keyClick = store.getBoolean("keyClick", false),
            theme = runCatching { Theme.valueOf(store.getString("theme", null) ?: "System") }.getOrDefault(Theme.System),
            tint = runCatching { Tint.valueOf(store.getString("tint", null) ?: "Ivory") }.getOrDefault(Tint.Ivory),
            registerFont = store.getInt("registerFont", 24).coerceIn(16, 28),
            startupMode = store.getString("startupMode", "RPN")!!,
            showSplash = store.getBoolean("showSplash", true),
        )
    )
    val values: StateFlow<Values> = _values

    /** POLY's last degree and coefficients as JSON, so reopening it shows them again (iOS keeps them the same way). */
    var polyEntry: String
        get() = store.getString("polyEntry", "") ?: ""
        set(value) = store.edit().putString("polyEntry", value).apply()

    /** Coral AI questions, newest first, at most 10 (as iOS's recentAIPrompts). */
    private val _recentPrompts = MutableStateFlow(
        runCatching { JSONArray(store.getString("recentPrompts", "[]")).let { a -> List(a.length()) { a.getString(it) } } }.getOrDefault(emptyList())
    )
    val recentPrompts: StateFlow<List<String>> = _recentPrompts

    fun recordPrompt(prompt: String) {
        val p = prompt.trim()
        if (p.isEmpty()) return
        setRecent((listOf(p) + _recentPrompts.value.filterNot { it.equals(p, ignoreCase = true) }).take(10))
    }

    fun removePrompt(prompt: String) = setRecent(_recentPrompts.value - prompt)
    fun clearPrompts() = setRecent(emptyList())

    private fun setRecent(list: List<String>) {
        _recentPrompts.value = list
        store.edit().putString("recentPrompts", JSONArray(list).toString()).apply()
    }

    fun update(new: Values) {
        _values.value = new
        store.edit().putBoolean("haptics", new.haptics).putBoolean("keyClick", new.keyClick)
            .putString("theme", new.theme.name).putString("tint", new.tint.name).putInt("registerFont", new.registerFont)
            .putString("startupMode", new.startupMode).putBoolean("showSplash", new.showSplash).apply()
    }
}

package com.coralrpn.calculator

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import org.json.JSONArray

/** Preferences that only the Android app has; engine settings live in the engine snapshot. */
class AppPrefs(context: Context) {
    enum class Theme { System, Light, Dark }

    data class Values(val haptics: Boolean = true, val keyClick: Boolean = false, val theme: Theme = Theme.System)

    private val store = context.getSharedPreferences("coral", Context.MODE_PRIVATE)
    private val _values = MutableStateFlow(
        Values(
            haptics = store.getBoolean("haptics", true),
            keyClick = store.getBoolean("keyClick", false),
            theme = runCatching { Theme.valueOf(store.getString("theme", null) ?: "System") }.getOrDefault(Theme.System),
        )
    )
    val values: StateFlow<Values> = _values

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
            .putString("theme", new.theme.name).apply()
    }
}

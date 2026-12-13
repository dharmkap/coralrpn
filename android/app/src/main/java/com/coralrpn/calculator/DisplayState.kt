package com.coralrpn.calculator

import org.json.JSONArray
import org.json.JSONObject

/** The LCD as the Swift engine formats it (BridgeSession.DisplayState). */
data class DisplayState(
    val mode: String = "RPN",
    val angle: String = "DEG",
    val stack: List<Pair<String, String>> = emptyList(),
    val entry: String? = null,
    val expression: String = "",
    val beforeCursor: String = "",
    val afterCursor: String = "",
    val lastExpression: String = "",
    val ans: String = "0",
    val preview: String? = null,
    val error: String? = null,
    val canUndo: Boolean = false,
    val settings: EngineSettings = EngineSettings(),
    /** Base-N mode: 2, 8, 10 or 16, the word size in bits, and signed or unsigned. */
    val base: Int = 10,
    val wordSize: Int = 64,
    val signed: Boolean = true,
    /** A live keystroke macro being recorded (PROG): its name and steps so far. */
    val recording: Pair<String, Int>? = null,
    /** One-shot status from the last action ("SAVED AREA", "Imported 2 items."). */
    val message: String? = null,
    /** The current value has an exact symbolic form: iOS lights the EXACT chip. */
    val exact: Boolean = false,
) {
    val isRpn get() = mode == "RPN"

    companion object {
        /** Null when the bridge refused the action; the display then stays as it was. */
        fun parse(json: String): DisplayState? {
            val o = JSONObject(json)
            if (o.has("bridgeError")) return null
            val levels = o.getJSONArray("stack")
            return DisplayState(
                mode = o.getString("mode"),
                angle = o.getString("angle"),
                stack = List(levels.length()) { i ->
                    levels.getJSONObject(i).let { it.getString("label") to it.getString("value") }
                },
                entry = o.optString("entry").takeIf { o.has("entry") },
                expression = o.getString("expression"),
                beforeCursor = o.getString("beforeCursor"),
                afterCursor = o.getString("afterCursor"),
                lastExpression = o.getString("lastExpression"),
                ans = o.getString("ans"),
                preview = o.optString("preview").takeIf { o.has("preview") },
                error = o.optString("error").takeIf { o.has("error") },
                canUndo = o.getBoolean("canUndo"),
                settings = EngineSettings.parse(o.getJSONObject("settings")),
                base = o.getInt("base"),
                wordSize = o.getInt("wordSize"),
                signed = o.getBoolean("signed"),
                recording = o.optJSONObject("recording")?.let { it.getString("name") to it.getInt("steps") },
                message = o.optString("message").takeIf { o.has("message") },
                exact = o.optBoolean("exact"),
            )
        }
    }
}

data class HistoryItem(val id: String, val mode: String, val expression: String, val result: String) {
    companion object {
        fun parseList(json: String): List<HistoryItem> {
            val a = JSONArray(json)
            return (0 until a.length()).map { i ->
                val o = a.getJSONObject(i)
                HistoryItem(o.getString("id"), o.getString("mode"), o.getString("expression"), o.getString("result"))
            }
        }
    }
}

/** Display settings held by the engine (BridgeSession's EngineSettings). */
data class EngineSettings(
    val format: String = "NORM",
    val places: Int = 4,
    val preferExact: Boolean = true,
    val thousandsSeparator: Boolean = true,
    val siPrefixes: Boolean = true,
    val unlimitedStack: Boolean = false,
) {
    fun toJson(): String = JSONObject()
        .put("format", format).put("places", places).put("preferExact", preferExact)
        .put("thousandsSeparator", thousandsSeparator).put("siPrefixes", siPrefixes)
        .put("unlimitedStack", unlimitedStack).toString()

    companion object {
        fun parse(o: JSONObject) = EngineSettings(
            format = o.getString("format"),
            places = o.getInt("places"),
            preferExact = o.getBoolean("preferExact"),
            thousandsSeparator = o.getBoolean("thousandsSeparator"),
            siPrefixes = o.getBoolean("siPrefixes"),
            unlimitedStack = o.getBoolean("unlimitedStack"),
        )
    }
}

/** CalcAction in Swift's Codable JSON form. */
object Action {
    fun digit(d: String) = """{"digit":{"_0":${JSONObject.quote(d)}}}"""
    fun constant(name: String) = """{"constant":{"_0":${JSONObject.quote(name)}}}"""
    fun op(name: String) = """{"$name":{}}"""
    fun store(name: String) = """{"storeVariable":{"_0":${JSONObject.quote(name)}}}"""
    fun recall(name: String) = """{"recallVariable":{"_0":${JSONObject.quote(name)}}}"""
    fun applyUnit(symbol: String) = """{"applyUnit":{"_0":${JSONObject.quote(symbol)}}}"""
    /** NumberBase raw value: 2, 8, 10 or 16. */
    fun convertBase(base: Int) = """{"convertBase":{"_0":$base}}"""
    fun memoryClear(name: String) = """{"memoryClear":{"_0":${JSONObject.quote(name)}}}"""
    fun memoryAdd(name: String) = """{"memoryAdd":{"_0":${JSONObject.quote(name)}}}"""
    fun memorySubtract(name: String) = """{"memorySubtract":{"_0":${JSONObject.quote(name)}}}"""
}

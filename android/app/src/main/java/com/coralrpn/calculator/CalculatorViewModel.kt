package com.coralrpn.calculator

import android.app.Application
import android.util.AtomicFile
import android.util.Log
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.coralrpn.bridge.CoralBridge
import java.io.File
import java.util.concurrent.Executors
import kotlinx.coroutines.asCoroutineDispatcher
import org.json.JSONObject
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class CalculatorViewModel(app: Application) : AndroidViewModel(app) {
    // The bridge must be called from one thread; this one also keeps slow math off the UI thread.
    private val engineThread = EngineThread
    private val stateFile = AtomicFile(File(app.filesDir, "engine-state.json"))

    /** Android-only preferences: haptics, key click, theme, LCD tint, font size, startup mode, splash. */
    val prefs = AppPrefs(app)

    /** The state whose message the LCD banner last showed, so it isn't shown twice. */
    var bannerShownFor: DisplayState? = null

    private val _state = MutableStateFlow(DisplayState())
    val state: StateFlow<DisplayState> = _state

    // Opens in Settings' startup mode, as iOS.
    init { call { load(); CoralBridge.setInputMode(prefs.values.value.startupMode); CoralBridge.state() } }

    fun perform(actionJson: String) = call { CoralBridge.perform(actionJson) }
    fun undo() = call { CoralBridge.undo() }
    fun setInputMode(mode: String) = call { CoralBridge.setInputMode(mode) }
    fun setAngleMode(mode: String) = call { CoralBridge.setAngleMode(mode) }
    fun configure(settings: EngineSettings) = call { CoralBridge.configure(settings.toJson()) }

    /** Settings ▸ Reset to Defaults: engine settings and these preferences; user data is kept. */
    fun resetSettings() {
        prefs.update(AppPrefs.Values())
        perform("""{"resetSettings":{}}""")
    }

    private val _history = MutableStateFlow<List<HistoryItem>>(emptyList())
    val history: StateFlow<List<HistoryItem>> = _history

    /** Workspace data from the engine; see BridgeQuery in the bridge. */
    suspend fun query(json: String): JSONObject = JSONObject(withContext(engineThread) { CoralBridge.query(json) })

    fun refreshHistory() {
        viewModelScope.launch { _history.value = HistoryItem.parseList(withContext(engineThread) { CoralBridge.history() }) }
    }
    fun useHistory(id: String) = call { CoralBridge.useHistory(id) }
    fun clearHistory() {
        _history.value = emptyList()
        call { CoralBridge.clearHistory() }
    }

    /** Coral AI answers this session, newest first (as iOS keeps them in its view model). */
    private val _aiAnswers = MutableStateFlow<List<AiAnswer>>(emptyList())
    val aiAnswers: StateFlow<List<AiAnswer>> = _aiAnswers

    fun ask(prompt: String) {
        val p = prompt.trim()
        if (p.isEmpty()) return
        prefs.recordPrompt(p)
        _solving.value = true
        viewModelScope.launch {
            try {
                val r = query(JSONObject().put("solve", JSONObject().put("prompt", p)).toString())
                _aiAnswers.value = listOf(AiAnswer.parse(r)) + _aiAnswers.value
            } finally { _solving.value = false }
        }
    }

    /** Coral AI is working on a question: the send button shows iOS's spinner. */
    private val _solving = MutableStateFlow(false)
    val solving: StateFlow<Boolean> = _solving

    fun clearAnswers() { _aiAnswers.value = emptyList() }


    /** Saves the stack, settings and user data; called when the app leaves the screen. */
    fun save() {
        viewModelScope.launch(engineThread) {
            val json = CoralBridge.snapshot()
            LastResultWidget.publish(getApplication(), HistoryItem.parseList(CoralBridge.history()).firstOrNull())
            val out = stateFile.startWrite()
            try {
                out.write(json.toByteArray())
                stateFile.finishWrite(out)
            } catch (e: Exception) {
                stateFile.failWrite(out)
                Log.e(TAG, "Couldn't save the calculator state", e)
            }
        }
    }

    /** Saved data couldn't be read at launch: the calculator shows iOS's Storage Unavailable alert. */
    private val _storageProblem = MutableStateFlow(false)
    val storageProblem: StateFlow<Boolean> = _storageProblem
    fun dismissStorageProblem() { _storageProblem.value = false }

    private fun load() {
        if (!stateFile.baseFile.exists()) return
        val json = try { String(stateFile.readFully()) } catch (e: Exception) { "" }
        if (!CoralBridge.restore(json)) {
            // Keep the unreadable file for recovery instead of overwriting it on the next save.
            val aside = File(stateFile.baseFile.parentFile, "engine-state.unreadable-${System.currentTimeMillis()}.json")
            stateFile.baseFile.renameTo(aside)
            _storageProblem.value = true
            Log.w(TAG, "Saved state couldn't be read; kept it as ${aside.name}")
        }
    }

    private fun call(block: () -> String) {
        viewModelScope.launch {
            val json = withContext(engineThread) { block() }
            val new = DisplayState.parse(json) ?: return@launch Log.w(TAG, "Bridge refused an action: $json").let {}
            _state.value = new
            // The Last Result widget follows each new result, as iOS's WidgetBridge (publish skips repeats).
            // ponytail: reads the history after every non-typing action; add a result counter to the state if that shows up.
            if (new.entry == null) withContext(engineThread) {
                LastResultWidget.publish(getApplication(), HistoryItem.parseList(CoralBridge.history()).firstOrNull())
            }
        }
    }

    private companion object { const val TAG = "Coral" }
}

/**
 * The one thread that talks to the native engine session, shared by the calculator and Calculate
 * with Coral so they never use the session at the same time. Lives as long as the process.
 */
internal val EngineThread = Executors.newSingleThreadExecutor().asCoroutineDispatcher()

package com.coralrpn.calculator

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.coralrpn.bridge.CoralBridge
import java.util.concurrent.Executors
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class CalculatorViewModel : ViewModel() {
    // The bridge must be called from one thread; this one also keeps slow math off the UI thread.
    private val engineThread = Executors.newSingleThreadExecutor().asCoroutineDispatcher()

    private val _state = MutableStateFlow(DisplayState())
    val state: StateFlow<DisplayState> = _state

    init { call { CoralBridge.state() } }

    fun perform(actionJson: String) = call { CoralBridge.perform(actionJson) }
    fun undo() = call { CoralBridge.undo() }
    fun setInputMode(mode: String) = call { CoralBridge.setInputMode(mode) }
    fun setAngleMode(mode: String) = call { CoralBridge.setAngleMode(mode) }

    private fun call(block: () -> String) {
        viewModelScope.launch {
            _state.value = DisplayState.parse(withContext(engineThread) { block() })
        }
    }

    override fun onCleared() = engineThread.close()
}

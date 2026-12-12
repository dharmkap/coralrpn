package com.coralrpn.bridge

/**
 * The Swift engine (android/bridge). Every call returns the display state as JSON.
 * Not thread-safe: call from one thread only.
 */
object CoralBridge {
    init { System.loadLibrary("CoralBridge") }

    @JvmStatic external fun reset()
    @JvmStatic external fun perform(actionJson: String): String
    @JvmStatic external fun undo(): String
    @JvmStatic external fun setInputMode(mode: String): String
    @JvmStatic external fun setAngleMode(mode: String): String
    @JvmStatic external fun state(): String
    /** Read-only workspace data (BridgeQuery JSON in, JSON out); changes nothing. */
    @JvmStatic external fun query(json: String): String
    /** Past results, newest first: JSON array of {id, mode, expression, result}. */
    @JvmStatic external fun history(): String
    /** Pushes the result of the history entry with this id (undoable). */
    @JvmStatic external fun useHistory(id: String): String
    @JvmStatic external fun clearHistory(): String
    /** Applies EngineSettings JSON; an invalid value changes nothing. */
    @JvmStatic external fun configure(settingsJson: String): String
    /** Everything worth keeping between launches, as JSON (EngineSnapshot). */
    @JvmStatic external fun snapshot(): String
    /** Loads a snapshot; false (nothing changed) if it can't be read or is from a newer version. */
    @JvmStatic external fun restore(json: String): Boolean
}

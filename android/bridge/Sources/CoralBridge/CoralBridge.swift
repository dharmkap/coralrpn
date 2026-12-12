#if os(Android)
import CJNI
import CoralBridgeCore

// One session per process. The engine is a plain struct with no actor, so Kotlin
// must make every call from one thread (the app uses a single-thread dispatcher).
// ponytail: global session guarded only by the one-thread rule; add a lock if Kotlin ever calls from two threads.
nonisolated(unsafe) private var session = BridgeSession()

// UTF-16 (GetStringChars/NewString), not "modified UTF-8", so characters outside
// the Basic Multilingual Plane, such as emoji in a variable name, survive both ways.
private func jstringToSwift(_ env: UnsafeMutablePointer<JNIEnv?>, _ s: jstring?) -> String {
    let jni = env.pointee!.pointee
    guard let s, let chars = jni.GetStringChars(env, s, nil) else { return "" }
    defer { jni.ReleaseStringChars(env, s, chars) }
    return String(decoding: UnsafeBufferPointer(start: chars, count: Int(jni.GetStringLength(env, s))), as: UTF16.self)
}

private func swiftToJstring(_ env: UnsafeMutablePointer<JNIEnv?>, _ s: String) -> jstring? {
    let units = Array(s.utf16)
    return units.withUnsafeBufferPointer { env.pointee!.pointee.NewString(env, $0.baseAddress, jsize($0.count)) }
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_reset")
public func jniReset(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) {
    session = BridgeSession()
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_perform")
public func jniPerform(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ actionJSON: jstring?) -> jstring? {
    swiftToJstring(env, session.performJSON(jstringToSwift(env, actionJSON)))
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_undo")
public func jniUndo(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    session.undo()
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_setInputMode")
public func jniSetInputMode(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ mode: jstring?) -> jstring? {
    _ = session.setInputMode(jstringToSwift(env, mode))
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_setAngleMode")
public func jniSetAngleMode(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ mode: jstring?) -> jstring? {
    _ = session.setAngleMode(jstringToSwift(env, mode))
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_configure")
public func jniConfigure(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ json: jstring?) -> jstring? {
    _ = session.configure(jstringToSwift(env, json))
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_history")
public func jniHistory(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    swiftToJstring(env, session.historyJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_useHistory")
public func jniUseHistory(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ id: jstring?) -> jstring? {
    session.useHistory(id: jstringToSwift(env, id))
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_clearHistory")
public func jniClearHistory(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    session.clearHistory()
    return swiftToJstring(env, session.stateJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_query")
public func jniQuery(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ json: jstring?) -> jstring? {
    swiftToJstring(env, session.queryJSON(jstringToSwift(env, json)))
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_snapshot")
public func jniSnapshot(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    swiftToJstring(env, session.snapshotJSON)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_restore")
public func jniRestore(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ json: jstring?) -> jboolean {
    session.restore(snapshotJSON: jstringToSwift(env, json)) ? jboolean(JNI_TRUE) : jboolean(JNI_FALSE)
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_state")
public func jniState(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    swiftToJstring(env, session.stateJSON)
}
#endif

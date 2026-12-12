import CJNI
import CoralEngine
import Foundation

// One engine per process. JNI calls arrive on whatever thread Kotlin uses, and
// the engine is a plain struct with no actor, so Kotlin must call from one thread.
// ponytail: single global engine, guarded only by the one-thread rule; add a lock if Kotlin ever calls from two threads.
nonisolated(unsafe) private var engine = CalculatorEngine()

/// What the LCD needs: every string already formatted by the engine.
struct DisplayState: Encodable {
    struct Level: Encodable { let label: String; let value: String }
    let mode: String
    let stack: [Level]          // top to bottom, X last
    let entry: String?          // digits being typed into X, if any
    let expression: String      // algebraic input line
    let preview: String?        // algebraic live result
    let error: String?
}

func displayStateJSON() -> String {
    let state = DisplayState(
        mode: engine.inputMode.rawValue,
        stack: engine.rpn.displayLevelsTopToBottom.map { .init(label: $0.label, value: engine.format($0.value)) },
        entry: engine.rpn.entryBuffer,
        expression: engine.algebraic.expressionText,
        preview: engine.algebraicLivePreviewText,
        error: engine.lastErrorMessage
    )
    let data = (try? JSONEncoder().encode(state)) ?? Data("{}".utf8)
    return String(decoding: data, as: UTF8.self)
}

/// Applies one action given in CalcAction's Codable form, e.g. {"digit":{"_0":"5"}}.
func performJSON(_ json: String) -> String {
    do {
        let action = try JSONDecoder().decode(CalcAction.self, from: Data(json.utf8))
        _ = engine.perform(action)
        return displayStateJSON()
    } catch {
        return #"{"bridgeError":"unknown action"}"#
    }
}

// MARK: - JNI exports for com.coralrpn.bridge.CoralBridge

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
    engine = CalculatorEngine()
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_perform")
public func jniPerform(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?, _ actionJSON: jstring?) -> jstring? {
    swiftToJstring(env, performJSON(jstringToSwift(env, actionJSON)))
}

@_cdecl("Java_com_coralrpn_bridge_CoralBridge_state")
public func jniState(_ env: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass?) -> jstring? {
    swiftToJstring(env, displayStateJSON())
}


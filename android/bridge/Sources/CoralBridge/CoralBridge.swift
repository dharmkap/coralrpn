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

private func jstringToSwift(_ env: UnsafeMutablePointer<JNIEnv?>, _ s: jstring?) -> String {
    guard let s, let chars = env.pointee!.pointee.GetStringUTFChars(env, s, nil) else { return "" }
    defer { env.pointee!.pointee.ReleaseStringUTFChars(env, s, chars) }
    return String(cString: chars)
}

private func swiftToJstring(_ env: UnsafeMutablePointer<JNIEnv?>, _ s: String) -> jstring? {
    env.pointee!.pointee.NewStringUTF(env, s)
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

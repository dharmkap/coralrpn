import CoralEngine
import CoralMath
// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

// PROG: formulas, keystroke programs, live macro recording and backups, with the same rules and
// messages as iOS's ProgramsView and view model. Persistence is the engine snapshot.

struct ProgramsReply: Encodable {
    struct Formula: Encodable { var id, name, signature, body: String; var parameters: [String] }
    struct Program: Encodable { var id, name, steps: String }
    var formulas: [Formula]
    var programs: [Program]

    init(_ engine: CalculatorEngine) {
        formulas = engine.userFormulas.map {
            .init(id: $0.id.uuidString, name: $0.name, signature: $0.signature, body: $0.body, parameters: $0.parameters)
        }
        // "01 LBL AREA  ·  02 x²  ·  …", as the iOS list shows a program.
        programs = engine.keystrokePrograms.map { p in
            .init(id: p.id.uuidString, name: p.name,
                  steps: p.steps.enumerated().map { cFormat("%02d ", $0.offset + 1) + $0.element.description }.joined(separator: "  ·  "))
        }
    }
}

/// A formula drafted from a description. Android has no on-device model, so it's a template
/// or iOS's starter formula (what iOS gives without Apple Intelligence).
struct TemplateReply: Encodable {
    var name: String
    var parameters: String
    var body: String
    var summary: String
    var starter: Bool

    init(_ description: String) {
        if let t = NaturalLanguageSolver.formulaTemplate(for: description) {
            self.init(name: t.name, parameters: t.parameters.joined(separator: ", "), body: t.formulaBody, summary: t.summary, starter: false)
        } else {
            self.init(name: "myFormula", parameters: "x, y", body: "sqrt(x^2 + y^2)",
                      summary: "Starter formula template for \"\(description)\". You can edit the parameters and expression before saving.",
                      starter: true)
        }
    }

    init(name: String, parameters: String, body: String, summary: String, starter: Bool) {
        self.name = name; self.parameters = parameters; self.body = body; self.summary = summary; self.starter = starter
    }
}

extension BridgeSession {
    /// Runs a formula on the stack (it pops its arguments); undoable. The message is iOS's "Last Run" line.
    mutating func runFormula(_ id: String) {
        guard let formula = engine.userFormulas.first(where: { $0.id.uuidString == id }) else { return }
        undoHistory.record(engine)
        let result = engine.runFormula(formula)
        message = "\(formula.name) → \(engine.format(result))"
    }

    mutating func runProgram(_ id: String) {
        guard let program = engine.keystrokePrograms.first(where: { $0.id.uuidString == id }) else { return }
        undoHistory.record(engine)
        engine.runKeystrokeProgram(program)
    }

    /// Parameters as typed ("a, b"); ignored without a name and body, as iOS's disabled Save button.
    mutating func saveFormula(_ name: String, _ parameters: String, _ body: String) {
        let cleanName = name.trimmed()
        let params = parameters.split(separator: ",").map { $0.trimmed(newlines: false) }.filter { !$0.isEmpty }
        guard !cleanName.isEmpty, !body.trimmed().isEmpty else { return }
        engine.userFormulas.append(UserFormula(name: cleanName, parameters: params, body: body))
        message = "SAVED \(cleanName.uppercased())"
    }

    mutating func finishRecording() {
        guard macro.isRecording else { return }
        if let program = macro.finish() {
            engine.keystrokePrograms.append(program)
            message = "SAVED \(program.name.uppercased())"
        } else {
            message = "NO STEPS RECORDED"
        }
    }

    /// iOS's "Generate with AI" on the keystroke tab: a template becomes a program, or a formula
    /// when it has no keystrokes.
    mutating func addTemplate(_ description: String) {
        let prompt = description.trimmed()
        guard !prompt.isEmpty else { return }
        guard let t = NaturalLanguageSolver.formulaTemplate(for: prompt) else {
            message = "No macro template matches \"\(prompt)\". Try compound interest, cylinder or sphere volume, Celsius ↔ Fahrenheit, BMI, or kinetic energy, or use Record Live."
            return
        }
        if t.rpnSteps.isEmpty {
            engine.userFormulas.append(UserFormula(name: t.name, parameters: t.parameters, body: t.formulaBody))
            message = "Saved \"\(t.name)\" in Formulas & Scripts. Custom keystroke macros must be recorded with Record Live."
        } else {
            engine.keystrokePrograms.append(KeystrokeProgram(name: t.name, steps: t.rpnSteps))
            message = t.summary
        }
    }

    mutating func importBackup(_ json: String) {
        do {
            let backup = try CoralBackup.decode(Data(json.utf8))
            let (added, skipped) = backup.merged(into: &engine.userFormulas, &engine.keystrokePrograms)
            message = skipped == 0 ? "Imported \(added) item\(added == 1 ? "" : "s")."
                : "Imported \(added), skipped \(skipped) already in Coral."
        } catch {
            message = (error as? LocalizedError)?.errorDescription ?? "\(error)"
        }
    }
}

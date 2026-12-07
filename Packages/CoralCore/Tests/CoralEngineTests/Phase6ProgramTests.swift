import Foundation
import Testing
import CoralMath
@testable import CoralEngine

@Suite("Phase 6: Formulas, Scripts & Keystroke Programs")
struct Phase6ProgramTests {
    @Test("Keystroke programs carry a steps version; programs saved before versioning read as version 1")
    func stepsVersion() throws {
        let prog = KeystrokeProgram(name: "sq", steps: [.action(.digit("2")), .rtn])
        #expect(prog.stepsVersion == KeystrokeProgram.currentStepsVersion)
        let data = try JSONEncoder().encode(prog)
        #expect(String(decoding: data, as: UTF8.self).contains("\"stepsVersion\":1"))
        #expect(try JSONDecoder().decode(KeystrokeProgram.self, from: data) == prog)

        // Coral 1.0.0 wrote no stepsVersion
        var legacy = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        legacy.removeValue(forKey: "stepsVersion")
        let old = try JSONDecoder().decode(KeystrokeProgram.self, from: JSONSerialization.data(withJSONObject: legacy))
        #expect(old.stepsVersion == 1 && old.steps == prog.steps)
    }

    @Test("Single-line user formula hyp(a, b) = sqrt(a^2 + b^2)")
    func singleLineFormula() {
        let hyp = UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")
        let res = FormulaScriptEngine.evaluate(formula: hyp, arguments: [CalcValue(3), CalcValue(4)], angleMode: .rad)
        #expect(res == CalcValue(5))
    }

    @Test("Multi-line script with while loop (factorial)")
    func whileLoopScript() {
        let script = UserFormula(
            name: "myfact",
            parameters: ["n"],
            body: """
            let acc = 1
            let i = 1
            while i <= n
                acc = acc * i
                i = i + 1
            end
            return acc
            """
        )
        let res = FormulaScriptEngine.evaluate(formula: script, arguments: [CalcValue(6)], angleMode: .rad)
        #expect(res == CalcValue(720))
    }

    @Test("Classic RPN keystroke program: circle area & conditional loop")
    func keystrokePrograms() {
        // Circle area: LBL "AREA", x^2, pi, *, RTN
        let areaProg = KeystrokeProgram(name: "Circle Area", steps: [
            .label("AREA"),
            .action(.square),
            .action(.constant("π")),
            .action(.multiply),
            .rtn
        ])
        var calc = CalculatorEngine(inputMode: .rpn)
        calc.rpn.pushValue(CalcValue(3))
        KeystrokeRunner.run(program: areaProg, engine: &calc)
        #expect(calc.format(calc.rpn.x) == "9π")

        // Countdown sum using GTO & x=0?: sum 1..n stored in R0
        let sumProg = KeystrokeProgram(name: "Sum 1..N", steps: [
            .label("SUM"),
            .action(.pushValue(.zero)),
            .action(.storeVariable("ACC")),
            .action(.drop),
            .label("LOOP"),
            .skipIfXZero,
            .goto("DONE"),
            .action(.memoryAdd("ACC")),
            .action(.pushValue(.one)),
            .action(.subtract),
            .goto("LOOP"),
            .label("DONE"),
            .action(.recallVariable("ACC")),
            .rtn
        ])
        var calc2 = CalculatorEngine(inputMode: .rpn)
        calc2.rpn.pushValue(CalcValue(5))
        KeystrokeRunner.run(program: sumProg, engine: &calc2)
        #expect(calc2.rpn.x == CalcValue(15))
    }
}

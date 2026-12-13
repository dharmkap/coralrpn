import Testing
import Foundation
import SwiftData
import SwiftUI
import CoralMath
import CoralEngine
@testable import Coral

// MARK: - KeyHelpCatalog Tests

@Suite("KeyHelpCatalog Coverage & Integrity")
struct KeyHelpCatalogTests {

    @Test("All keypad keys, soft rows, palette tabs, and annunciators have dedicated help entries")
    func allKeysHaveRealHelpEntries() {
        let keysToVerify = [
            // Shift & Trig & Logs
            "2nd", "sin", "sin⁻¹", "cos", "cos⁻¹", "tan", "tan⁻¹",
            "ln", "eˣ", "log", "10ˣ", "logᵧx", "2ˣ", "sinh", "cosh", "tanh",
            // Powers, Roots, Fractions, Number Theory & Engineering
            "x²", "√x", "x³", "∛x", "xʸ", "ʸ√x", "1/x", "x!",
            "GCD", "LCM", "HYP", "Δ%", "FIB", "P≥x",
            "FLR", "CEIL", "FP", "IP", "RND", "RAN",
            // RPN & Editing
            "ENTER", "x↔y", "R↓", "R↑", "DROP", "LASTx",
            "CLx", "AC", "⌫", "EE", "±", "%", "mod", "nCr", "nPr", "|x|",
            // Constants & Memory
            "π", "e", "φ", "STO", "RCL", "M+", "M−", "MC",
            // Palette Tabs
            "SCI", "CPLX", "MAT", "POLY", "UNIT", "BASE", "STAT", "GRAPH", "FIN", "PROG", "AI",
            // Display Annunciators & Base-N
            "RPN", "ALG", "DEG", "RAD", "GRAD", "EXACT", "DEC_MODE",
            "HEX", "DEC", "OCT", "BIN", "8b", "16b", "32b", "64b", "SGN", "UNS",
            "FMT_NORM", "FMT_FIX", "FMT_SCI", "FMT_ENG", "UNDO"
        ]

        for key in keysToVerify {
            let entry = KeyHelpCatalog.entry(primary: key, secondary: nil)
            #expect(
                !entry.primary.summary.hasPrefix("Executes the "),
                "Key '\(key)' fell back to generic help text instead of a dedicated catalog entry"
            )
            #expect(!entry.primary.title.isEmpty)
            #expect(!entry.primary.rpnUsage.isEmpty)
            #expect(!entry.primary.algUsage.isEmpty)
            #expect(!entry.primary.example.isEmpty)
        }
    }

    @Test("Primary + secondary pair returns both help details")
    func primaryAndSecondaryPair() {
        let entry = KeyHelpCatalog.entry(primary: "sin", secondary: "sin⁻¹")
        #expect(entry.primary.label == "sin")
        #expect(entry.secondary?.label == "sin⁻¹")
    }
}

// MARK: - CoralAIService Tests

@Suite("CoralAIService Natural-Language Solver & Macro Generator")
@MainActor
struct CoralAIServiceTests {

    @Test("Solves natural-language math expressions including sqrt(-1) and exact symbolic fractions")
    func naturalLanguageMathExpressions() async {
        let engine = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        let ai = CoralAIService.shared

        // sqrt(-1) -> i
        let sqrtNeg1 = await ai.solveNaturalLanguage("What is the sqrt of -1?", engine: engine)
        #expect(sqrtNeg1.formattedResult == "i")
        #expect(sqrtNeg1.verifiedValue != nil)

        // sqrt(144) -> 12
        let sqrt144 = await ai.solveNaturalLanguage("What is the square root of 144?", engine: engine)
        #expect(sqrt144.formattedResult == "12")

        // Exact linear combination 3*pi/2 + 4/5 -> (15π + 8)/10
        let exact = await ai.solveNaturalLanguage("3*pi/2 + 4/5", engine: engine)
        #expect(exact.formattedResult == "(15π + 8)/10")

        // Empty query returns guidance without crashing
        let empty = await ai.solveNaturalLanguage("   ", engine: engine)
        #expect(empty.verifiedValue == nil)
        #expect(!empty.explanation.isEmpty)
    }

    @Test("Solves unit conversions, loans, percentages, GCD/LCM, factorial, and Fibonacci")
    func domainSpecificNaturalLanguageQueries() async {
        let engine = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        let ai = CoralAIService.shared

        // Unit conversion: 100 km to mi
        let conv = await ai.solveNaturalLanguage("Convert 100 km to mi", engine: engine)
        #expect(conv.verifiedValue != nil)
        #expect(conv.formattedResult?.contains("mi") == true)

        // Loan monthly payment
        let loan = await ai.solveNaturalLanguage("Monthly payment on 400000 at 6.5% for 30 years", engine: engine)
        #expect(loan.verifiedValue != nil)
        if let payment = loan.verifiedValue?.decimalValue?.doubleValue {
            #expect(abs(payment - 2528.27) < 0.05)
        } else {
            Issue.record("Expected numeric loan payment")
        }

        // Percentage: 15% of 240 = 36
        let pct = await ai.solveNaturalLanguage("15% of 240", engine: engine)
        #expect(pct.formattedResult == "36")

        // Percentage of physical constant: 27% of the speed of light = 80,943,963.66 m/s
        let lightPct = await ai.solveNaturalLanguage("What is 27% of the speed of light.", engine: engine)
        #expect(lightPct.verifiedValue != nil)
        #expect(lightPct.formattedResult?.contains("m/s") == true)
        #expect(lightPct.explanation.contains("mi/s"))

        // GCD & LCM
        let gcdRes = await ai.solveNaturalLanguage("GCD of 48 and 18", engine: engine)
        #expect(gcdRes.formattedResult == "6")
        let lcmRes = await ai.solveNaturalLanguage("LCM of 12 and 18", engine: engine)
        #expect(lcmRes.formattedResult == "36")

        // Factorial & Fibonacci
        let factRes = await ai.solveNaturalLanguage("factorial of 7", engine: engine)
        #expect(factRes.formattedResult == "5,040")
        let fibRes = await ai.solveNaturalLanguage("fibonacci of 10", engine: engine)
        #expect(fibRes.formattedResult == "55")
    }

    @Test("Generates reusable formulas and RPN keystroke macros from descriptions")
    func formulaAndMacroGenerator() async {
        let ai = CoralAIService.shared

        let compound = await ai.generateFormulaOrMacro(from: "compound interest calculator")
        #expect(compound.name == "compound")
        #expect(compound.parameters == ["P", "r", "n"])
        #expect(!compound.rpnSteps.isEmpty)

        let cyl = await ai.generateFormulaOrMacro(from: "cylinder volume")
        #expect(cyl.name == "cylVol")
        #expect(cyl.parameters == ["r", "h"])

        // Evaluate generated formula via FormulaScriptEngine
        let formula = UserFormula(name: cyl.name, parameters: cyl.parameters, body: cyl.formulaBody)
        let vol = FormulaScriptEngine.evaluate(formula: formula, arguments: [CalcValue(2), CalcValue(5)], angleMode: .rad)
        #expect(CalcFormatter().format(vol) == "20π")
    }

    @Test("Every deterministic AI template macro matches its FormulaScriptEngine output")
    func templateMacroMatchesFormulaParity() async {
        let ai = CoralAIService.shared
        let cases: [(prompt: String, expectedName: String, args: [CalcValue])] = [
            ("compound interest", "compound", [CalcValue(1000), CalcValue(BigDecimal("0.05")!), CalcValue(10)]),
            ("cylinder volume", "cylVol", [CalcValue(2), CalcValue(5)]),
            ("sphere volume", "sphereVol", [CalcValue(3)]),
            ("celsius to fahrenheit", "c2f", [CalcValue(100)]),
            ("fahrenheit to celsius", "f2c", [CalcValue(212)]),
            ("bmi", "bmi", [CalcValue(70), CalcValue(BigDecimal("1.75")!)]),
            ("kinetic energy", "kineticE", [CalcValue(10), CalcValue(4)])
        ]

        for tc in cases {
            let gen = await ai.generateFormulaOrMacro(from: tc.prompt)
            #expect(gen.name == tc.expectedName)
            #expect(!gen.rpnSteps.isEmpty)

            let formula = UserFormula(name: gen.name, parameters: gen.parameters, body: gen.formulaBody)
            let formulaRes = FormulaScriptEngine.evaluate(formula: formula, arguments: tc.args, angleMode: .rad)

            var engine = CalculatorEngine()
            engine.inputMode = .rpn
            for arg in tc.args {
                engine.perform(.pushValue(arg))
            }
            let prog = KeystrokeProgram(name: gen.name, steps: gen.rpnSteps)
            engine.runKeystrokeProgram(prog)
            let macroRes = engine.rpn.x

            let fDec = formulaRes.decimalValue!
            let mDec = macroRes.decimalValue!
            #expect((fDec - mDec).magnitude < BigDecimal("1e-9")!, "Mismatch for \(tc.expectedName): formula=\(fDec) vs macro=\(mDec)")
        }

        // Verify compound(1000, 0.05, 10) ≈ 1628.89
        let compound = await ai.generateFormulaOrMacro(from: "compound interest")
        var eng = CalculatorEngine()
        eng.inputMode = .rpn
        eng.perform(.pushValue(CalcValue(1000)))
        eng.perform(.pushValue(CalcValue(BigDecimal("0.05")!)))
        eng.perform(.pushValue(CalcValue(10)))
        eng.runKeystrokeProgram(KeystrokeProgram(name: compound.name, steps: compound.rpnSteps))
        #expect(abs(eng.rpn.x.decimalValue!.doubleValue - 1628.8946267774414) < 0.01)
    }

    @Test("AI regression guards: kinetic false-positive, comma-separated GCD, reordered/0% loan, 20-digit factorial")
    func aiRegressionGuards() async {
        let ai = CoralAIService.shared
        let engine = CalculatorEngine()

        // Finding #5: "make a torque formula" must not match kinetic energy
        let torque = await ai.generateFormulaOrMacro(from: "make a torque formula")
        #expect(torque.name != "kineticE")

        // Finding #9: comma without space in "gcd of 48,18" stays two numbers
        let gcdComma = await ai.solveNaturalLanguage("gcd of 48,18", engine: engine)
        #expect(gcdComma.formattedResult == "6")

        // Finding #8: reordered loan with $400k suffix and 0% bank loan
        let reorderedLoan = await ai.solveNaturalLanguage("30 year loan at 6.5% for $400k", engine: engine)
        #expect(reorderedLoan.formattedResult == "$2528.27 / mo")

        let zeroLoan = await ai.solveNaturalLanguage("bank loan 24000 at 0% for 4 years", engine: engine)
        #expect(zeroLoan.formattedResult == "$500.00 / mo")

        // Finding #2: 20-digit factorial does not crash
        let hugeFact = await ai.solveNaturalLanguage("factorial of 99999999999999999999", engine: engine)
        #expect(hugeFact.prompt.contains("99999999999999999999"))

        // Hyphenated term ("30-year") parses
        let hyphenLoan = await ai.solveNaturalLanguage("30-year mortgage of 400000 at 6.5%", engine: engine)
        #expect(hyphenLoan.formattedResult == "$2528.27 / mo")

        // "m" suffix means million; unknown suffixes are ignored, never truncated ("400000USD" must not become 40000)
        let millionLoan = await ai.solveNaturalLanguage("loan of 1.5m at 6% for 30 years", engine: engine)
        #expect(millionLoan.formattedResult == "$8993.26 / mo")
        let usdLoan = await ai.solveNaturalLanguage("loan of 400000USD at 6% for 30 years", engine: engine)
        #expect(usdLoan.formattedResult?.hasSuffix("/ mo") != true)

        // Answer what was asked: interest or total paid, not always the monthly payment (user-reported bug)
        let interest = await ai.solveNaturalLanguage("What are the interest payments on a 30 year loan of $550000 at 7%", engine: engine)
        #expect(interest.formattedResult == "$767298.94 total interest")
        #expect(interest.explanation.contains("$3659.16"))
        let howMuch = await ai.solveNaturalLanguage("How much interest will I pay on a 400000 loan at 6% for 30 years?", engine: engine)
        #expect(howMuch.formattedResult == "$463352.76 total interest")
        let total = await ai.solveNaturalLanguage("total paid on a 400000 loan at 6% for 30 years", engine: engine)
        #expect(total.formattedResult == "$863352.76 total paid")
        // "interest" naming the rate is still a payment question
        let rateWord = await ai.solveNaturalLanguage("payment on 400000 at 6% interest for 30 years", engine: engine)
        #expect(rateWord.formattedResult == "$2398.20 / mo")
        let rateWord2 = await ai.solveNaturalLanguage("monthly payment on a 400000 loan with an interest rate of 6% for 30 years", engine: engine)
        #expect(rateWord2.formattedResult == "$2398.20 / mo")
        let rateWord3 = await ai.solveNaturalLanguage("30-year mortgage of 400000 at 6% annual interest", engine: engine)
        #expect(rateWord3.formattedResult == "$2398.20 / mo")

        // "c to f" inside words must not trigger temperature templates
        let film = await ai.generateFormulaOrMacro(from: "make a music to film formula")
        #expect(film.name != "c2f" && film.name != "f2c")
        let arrow = await ai.generateFormulaOrMacro(from: "convert c→f")
        #expect(arrow.name == "c2f")
        let f2c = await ai.generateFormulaOrMacro(from: "f->c")
        #expect(f2c.name == "f2c")
    }

    @Test("Explains calculations clearly")
    func explainsCalculation() async {
        let record = CalcHistoryRecord(
            mode: .rpn,
            expression: "3*pi/2 + 4/5",
            result: AlgebraicEvaluator.evaluateString("3*pi/2 + 4/5"),
            formattedResult: "(15π + 8)/10"
        )
        let response = await CoralAIService.shared.explainCalculation(record: record)
        #expect(!response.explanation.isEmpty)
    }
}

// MARK: - CalculatorViewModel Tests

@Suite("CalculatorViewModel State, Undo, Macro Recorder & Settings")
@MainActor
struct CalculatorViewModelTests {

    @Test("Undo stack restores previous RPN states and caps at 30 steps")
    func undoStackBehavior() {
        let vm = CalculatorViewModel()
        vm.perform(.clearAll)
        vm.perform(.pushValue(CalcValue(10)))
        vm.perform(.pushValue(CalcValue(5)))
        vm.perform(.add)
        #expect(vm.engine.rpn.x == CalcValue(15))
        #expect(vm.canUndo)

        vm.undo()
        #expect(vm.engine.rpn.x == CalcValue(5))
        #expect(vm.engine.rpn.y == CalcValue(10))

        // Verify cap at 30 undo snapshots
        for i in 1...35 {
            vm.perform(.pushValue(CalcValue(i)))
        }
        var undoCount = 0
        while vm.canUndo {
            vm.undo()
            undoCount += 1
        }
        #expect(undoCount == 30)
    }

    @Test("Pulling stack value to X pushes the value onto X")
    func pullStackValueToX() {
        let vm = CalculatorViewModel()
        vm.perform(.clearAll)
        vm.perform(.pushValue(CalcValue(99)))
        vm.perform(.pushValue(CalcValue(1)))
        vm.pullStackValueToX(vm.engine.rpn.y, label: "Y")
        #expect(vm.engine.rpn.x == CalcValue(99))
    }

    @Test("Live keystroke macro recording saves and replays correctly")
    func liveMacroRecordingAndPlayback() {
        let vm = CalculatorViewModel()
        let initialCount = vm.engine.keystrokePrograms.count

        vm.perform(.clearAll)
        vm.perform(.pushValue(CalcValue(5)))

        vm.startMacroRecording(name: "DoubleAndAddOne")
        #expect(vm.isRecordingMacro)
        vm.perform(.pushValue(CalcValue(2)))
        vm.perform(.multiply)
        vm.perform(.pushValue(CalcValue(1)))
        vm.perform(.add)
        #expect(vm.recordedSteps.count == 4)

        vm.finishMacroRecording()
        #expect(!vm.isRecordingMacro)
        #expect(vm.engine.keystrokePrograms.count == initialCount + 1)

        // Replay recorded macro on input 10 -> 10 * 2 + 1 = 21
        let saved = vm.engine.keystrokePrograms.last!
        vm.perform(.clearAll)
        vm.perform(.pushValue(CalcValue(10)))
        KeystrokeRunner.run(program: saved, engine: &vm.engine)
        #expect(vm.engine.rpn.x == CalcValue(21))

        // Clean up test program from persisted list
        vm.engine.keystrokePrograms.removeLast()
        CoralPersistenceController.shared.saveKeystrokePrograms(vm.engine.keystrokePrograms)
    }

    @Test("Help inspect mode, format/angle cycling, and resetToDefaults")
    func helpInspectAndSettingsReset() {
        let vm = CalculatorViewModel()
        vm.toggleHelpInspectMode()
        #expect(vm.isHelpInspectMode)
        vm.inspectKey(primary: "GCD", secondary: "LCM")
        #expect(vm.inspectedKeyHelp?.primary.label == "GCD")
        #expect(vm.inspectedKeyHelp?.secondary?.label == "LCM")

        // Modify settings then reset
        vm.defaultInputMode = .algebraic
        vm.appearanceMode = .light
        vm.lcdTint = .sageGreen
        vm.registerFontSize = 28
        vm.formatKind = .eng
        vm.engine.angleMode = .rad
        vm.engine.preferExact = false

        vm.resetToDefaults()
        #expect(vm.defaultInputMode == .rpn)
        #expect(vm.appearanceMode == .system)
        #expect(vm.lcdTint == .warmIvory)
        #expect(vm.registerFontSize == 24)
        #expect(vm.formatKind == .normal)
        #expect(vm.engine.angleMode == .deg)
        #expect(vm.engine.numberBase == .dec)
        #expect(vm.engine.preferExact == true)
        #expect(vm.engine.useSIPrefixes == true)
        #expect(vm.hapticsEnabled == true)
        #expect(vm.soundEnabled == false)
    }

    @Test("All user settings persist across app launches")
    func allSettingsPersistAcrossLaunches() {
        let vm1 = CalculatorViewModel()
        vm1.soundEnabled = true
        vm1.hapticsEnabled = false
        vm1.formatKind = .eng
        vm1.fixedPlaces = 3
        vm1.engine.angleMode = .rad
        vm1.engine.preferExact = false
        vm1.engine.useThousandsSeparator = false
        vm1.engine.useSIPrefixes = false

        let vm2 = CalculatorViewModel()
        #expect(vm2.soundEnabled == true)
        #expect(vm2.hapticsEnabled == false)
        #expect(vm2.formatKind == .eng)
        #expect(vm2.fixedPlaces == 3)
        #expect(vm2.engine.angleMode == .rad)
        #expect(vm2.engine.preferExact == false)
        #expect(vm2.engine.useThousandsSeparator == false)
        #expect(vm2.engine.useSIPrefixes == false)

        // Clean up back to defaults
        vm2.resetToDefaults()
    }

    @Test("Base cycling (DEC→HEX→OCT→BIN→DEC), HEX A-F entry, and CPLX/BASE palette toggles")
    func baseCyclingHexEntryAndPaletteToggles() {
        let vm = CalculatorViewModel()
        vm.perform(.clearAll)

        // Base cycling order
        #expect(vm.engine.numberBase == .dec)
        vm.cycleNumberBase()
        #expect(vm.engine.numberBase == .hex)

        // Enter 0xFF + 0x01 = 0x100 in HEX mode
        vm.perform(.digit("F"))
        vm.perform(.digit("F"))
        vm.perform(.enter)
        vm.perform(.digit("1"))
        vm.perform(.add)
        if case .integer(let b) = vm.engine.rpn.x {
            #expect(b.unsignedValue == 256)
        } else {
            Issue.record("Expected BaseNInteger 0x100")
        }

        vm.cycleNumberBase()
        #expect(vm.engine.numberBase == .oct)
        vm.cycleNumberBase()
        #expect(vm.engine.numberBase == .bin)
        vm.cycleNumberBase()
        #expect(vm.engine.numberBase == .dec)

        // CPLX and BASE toggle back to SCI on second tap
        #expect(vm.activePalette == .sci)
        vm.selectPalette(.cplx)
        #expect(vm.activePalette == .cplx)
        vm.selectPalette(.cplx)
        #expect(vm.activePalette == .sci)

        vm.selectPalette(.base)
        #expect(vm.activePalette == .base)
        vm.selectPalette(.base)
        #expect(vm.activePalette == .sci)

        // Word size cycling & signed/unsigned toggle
        #expect(vm.engine.wordSize == .bits64)
        vm.cycleWordSize()
        #expect(vm.engine.wordSize == .bits32)
        vm.toggleSignedBaseN()
        #expect(vm.engine.isSignedBaseN == false)
        vm.storeValueToMemory(CalcValue(42), name: "M")
        #expect(vm.engine.variables["M"] == CalcValue(42))
    }
}

@Suite("History persistence pruning")
@MainActor
struct HistoryPruningTests {
    @Test("pruneHistory keeps the newest rows and deletes the oldest")
    func prunesOldestRows() throws {
        let schema = Schema([PersistedHistoryEntry.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: .temporaryDirectory.appending(path: "\(UUID()).store"))])
        let ctx = container.mainContext
        // Own store file per test, and the container kept alive to the end: in-memory stores share /dev/null, and a
        // context doesn't retain its container, so either could close the store mid-test ("No eligible connection available").
        defer { withExtendedLifetime(container) {} }
        let base = Date(timeIntervalSince1970: 1_000_000)
        for i in 0..<12 {
            let rec = CalcHistoryRecord(id: UUID(), timestamp: base.addingTimeInterval(Double(i)), mode: .rpn,
                                        expression: "\(i)", result: CalcValue(i), formattedResult: "\(i)")
            ctx.insert(PersistedHistoryEntry(record: rec))
        }

        CoralPersistenceController.pruneHistory(ctx, limit: 10)

        let rows = try ctx.fetch(FetchDescriptor<PersistedHistoryEntry>(sortBy: [SortDescriptor(\.timestamp)]))
        #expect(rows.count == 10)
        #expect(rows.first?.expression == "2") // entries 0 and 1 were the oldest
        #expect(rows.last?.expression == "11")

        CoralPersistenceController.pruneHistory(ctx, limit: 10) // already at limit: no-op
        #expect(try ctx.fetchCount(FetchDescriptor<PersistedHistoryEntry>()) == 10)
    }
}

@Suite("AI generator fallbacks and validation")
@MainActor
struct AIGeneratorValidationTests {
    @Test("Unmatched prompts without Apple Intelligence return a starter template with no macro steps")
    func starterTemplateHasNoMacro() async {
        let gen = await CoralAIService.shared.generateFormulaOrMacro(from: "torque on a wrench")
        if !gen.usedAppleIntelligence {
            #expect(gen.isStarterTemplate)
            #expect(gen.rpnSteps.isEmpty)
        }
        let known = await CoralAIService.shared.generateFormulaOrMacro(from: "cylinder volume")
        #expect(!known.isStarterTemplate)
    }

    @Test("isEvaluable accepts valid formulas (even with a domain gap) and rejects broken ones")
    func formulaValidation() {
        #expect(CoralAIService.isEvaluable(UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")))
        #expect(CoralAIService.isEvaluable(UserFormula(name: "gap", parameters: ["x"], body: "1/(x-3)"))) // fails at 3, fine at 0.5
        #expect(!CoralAIService.isEvaluable(UserFormula(name: "bad", parameters: ["x"], body: "x + (")))
        #expect(!CoralAIService.isEvaluable(UserFormula(name: "undef", parameters: ["x"], body: "x + q")))
    }
}

@Suite("Formulas & programs backup")
struct CoralBackupTests {
    let formula = UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")
    let program = KeystrokeProgram(name: "push", steps: [.action(.pushValue(CalcValue(BigDecimal("0.5")!))), .rtn])

    @Test("Round-trips and re-importing the same file adds nothing")
    func roundTripAndIdempotentMerge() throws {
        let backup = CoralBackup(formulas: [formula], programs: [program])
        let decoded = try CoralBackup.decode(backup.encoded())
        #expect(decoded.formulas.map(\.id) == [formula.id])
        #expect(decoded.programs == [program])

        var formulas: [UserFormula] = [], programs: [KeystrokeProgram] = []
        #expect(decoded.merged(into: &formulas, &programs) == (2, 0))
        #expect(decoded.merged(into: &formulas, &programs) == (0, 2))
        #expect(formulas.count == 1 && programs.count == 1)
    }

    @Test("Rejects huge exponents, newer versions, oversized and non-backup files")
    func rejectsBadFiles() throws {
        let text = String(decoding: try CoralBackup(formulas: [], programs: [program]).encoded(), as: UTF8.self)
        let hugeText = text.replacingOccurrences(of: "\"exponent\" : -1", with: "\"exponent\" : -99999999")
        #expect(hugeText != text) // 0.5 must stay a decimal (significand 5, exponent -1) for this check to mean anything
        #expect(throws: CoralBackup.ImportError.self) { try CoralBackup.decode(Data(hugeText.utf8)) }

        let bigInt = CalcValue.real(.rational(Rational(BigInt(limbs: Array(repeating: 1, count: CoralBackup.maxImportLimbs + 1), isNegative: false), .one)))
        let bigProgram = KeystrokeProgram(name: "big", steps: [.action(.pushValue(bigInt))])
        #expect(throws: CoralBackup.ImportError.self) { try CoralBackup.decode(CoralBackup(formulas: [], programs: [bigProgram]).encoded()) }

        let newer = Data(#"{"version": 2, "formulas": [], "programs": [], "extra": true}"#.utf8)
        #expect { try CoralBackup.decode(newer) } throws: { ($0 as? CoralBackup.ImportError).map { if case .newerVersion(2) = $0 { true } else { false } } ?? false }

        // A program from a newer Coral (new keys) reports "update Coral", not "not a backup"
        let newerSteps = text.replacingOccurrences(of: "\"stepsVersion\" : 1", with: "\"stepsVersion\" : 2")
            .replacingOccurrences(of: "\"rtn\" : {", with: "\"futureKey\" : {")
        #expect(newerSteps != text)
        #expect { try CoralBackup.decode(Data(newerSteps.utf8)) } throws: { ($0 as? CoralBackup.ImportError).map { if case .newerVersion(2) = $0 { true } else { false } } ?? false }

        #expect(throws: CoralBackup.ImportError.self) { try CoralBackup.decode(Data(count: CoralBackup.maxImportBytes + 1)) }
        #expect(throws: CoralBackup.ImportError.self) { try CoralBackup.decode(Data(#"{"hello": 1}"#.utf8)) }
    }
}

@Suite("Sync-safe formula and program saves")
@MainActor
struct UpsertTests {
    @Test("Saving updates every row with an id, never deletes, and loading keeps the newest copy")
    func upsertFormulasAndPrograms() throws {
        let schema = Schema([PersistedFormula.self, PersistedKeystrokeProgram.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema, url: .temporaryDirectory.appending(path: "\(UUID()).store"))])
        let ctx = container.mainContext
        // Own store file per test, and the container kept alive to the end: in-memory stores share /dev/null, and a
        // context doesn't retain its container, so either could close the store mid-test ("No eligible connection available").
        defer { withExtendedLifetime(container) {} }

        let a = UserFormula(name: "a", parameters: ["x"], body: "x+1", updatedAt: Date(timeIntervalSince1970: 100))
        let b = UserFormula(name: "b", parameters: ["x"], body: "x+2", updatedAt: Date(timeIntervalSince1970: 100))
        CoralPersistenceController.upsertFormulas([a, b], in: ctx)
        ctx.insert(PersistedFormula(formula: a)) // duplicate row, as if a second device inserted it too
        try ctx.save()

        // A save from a device whose list lacks b (added elsewhere mid-session) must not delete b.
        var editedA = a
        editedA.body = "x+10"
        editedA.updatedAt = Date(timeIntervalSince1970: 200)
        CoralPersistenceController.upsertFormulas([editedA], in: ctx)
        try ctx.save()

        let rows = try ctx.fetch(FetchDescriptor<PersistedFormula>())
        #expect(rows.count == 3)
        #expect(rows.filter { $0.formulaId == a.id }.allSatisfy { $0.body == "x+10" })
        #expect(rows.contains { $0.formulaId == b.id })

        let loaded = CoralPersistenceController.newestPerID(rows.map { $0.toFormula() }, id: \.id, date: \.updatedAt)
        #expect(loaded.count == 2)
        #expect(loaded.first { $0.id == a.id }?.body == "x+10")

        let p = KeystrokeProgram(name: "p", steps: [.rtn])
        CoralPersistenceController.upsertPrograms([p], in: ctx)
        var renamed = p
        renamed.name = "q"
        CoralPersistenceController.upsertPrograms([renamed], in: ctx)
        CoralPersistenceController.upsertPrograms([], in: ctx)
        try ctx.save()
        #expect(try ctx.fetch(FetchDescriptor<PersistedKeystrokeProgram>()).map(\.name) == ["q"])
    }

    @Test("Built-in formulas and programs have the same ids on every device")
    func builtInsHaveFixedIDs() {
        let one = CalculatorEngine(), two = CalculatorEngine()
        #expect(one.userFormulas.map(\.id) == two.userFormulas.map(\.id))
        #expect(one.keystrokePrograms.map(\.id) == two.keystrokePrograms.map(\.id))
        #expect(one.userFormulas == two.userFormulas)
    }
}

@Suite("Widget bridge")
struct WidgetBridgeTests {
    @Test("Publishing a result writes it to the shared App Group the widget reads")
    func publishesToAppGroup() throws {
        let rec = CalcHistoryRecord(id: UUID(), timestamp: Date(timeIntervalSince1970: 2_000_000), mode: .rpn,
                                    expression: "2 3 +", result: CalcValue(5), formattedResult: "5")
        WidgetBridge.publish(rec)
        let shared = try #require(UserDefaults(suiteName: WidgetBridge.appGroupID))
        #expect(shared.string(forKey: "lastResult") == "5")
        #expect(shared.string(forKey: "lastExpression") == "2 3 +")
        #expect(shared.object(forKey: "lastUpdated") as? Date == rec.timestamp)
        // The widget reads files in the group container; this is nil when the App Groups entitlement is missing.
        #expect(FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: WidgetBridge.appGroupID) != nil)
    }
}

@Suite("Model output normalization")
struct ModelOutputTests {
    @Test("Superscripts the model writes (seen with the real model) become ^ that CoralCore parses")
    func normalizesSuperscripts() {
        #expect(CoralAIService.normalizeModelMath(" π * r² * h ") == "π * r^2 * h")
        let f = UserFormula(name: "cyl", parameters: ["r", "h"], body: CoralAIService.normalizeModelMath("π * r² * h"))
        #expect(CoralAIService.isEvaluable(f))
    }
}

// MARK: - Graph pinch-to-zoom

@Suite("Graph pinch-to-zoom viewport")
struct GraphViewportTests {
    let start = GraphViewport.Bounds(xMin: -8, xMax: 8, yMin: -5, yMax: 5)

    @Test("Pinching at the center zooms about the center")
    func center() {
        #expect(GraphViewport.pinched(start, scale: 2, anchor: .center) == .init(xMin: -4, xMax: 4, yMin: -2.5, yMax: 2.5))
        #expect(GraphViewport.pinched(start, scale: 0.5, anchor: .center) == .init(xMin: -16, xMax: 16, yMin: -10, yMax: 10))
        #expect(GraphViewport.pinched(start, scale: 1, anchor: UnitPoint(x: 0.3, y: 0.8)) == start)
    }

    @Test("The point under the fingers stays put")
    func anchored() {
        // Top-left quarter point: graph (-4, 2.5).
        let b = GraphViewport.pinched(start, scale: 4, anchor: UnitPoint(x: 0.25, y: 0.25))
        #expect(b == .init(xMin: -5, xMax: -1, yMin: 0.625, yMax: 3.125))
        #expect(b.xMin + (b.xMax - b.xMin) * 0.25 == -4)
        #expect(b.yMax - (b.yMax - b.yMin) * 0.25 == 2.5)
    }

    @Test("A wild pinch can't collapse or blow up the axes")
    func clamped() {
        let tiny = GraphViewport.pinched(start, scale: 1e15, anchor: .center)
        #expect(tiny.xMax - tiny.xMin >= 1e-9 * 0.999)
        let huge = GraphViewport.pinched(start, scale: 0, anchor: .center)
        #expect(huge.xMax - huge.xMin <= 1e9 * 1.001)
    }
}

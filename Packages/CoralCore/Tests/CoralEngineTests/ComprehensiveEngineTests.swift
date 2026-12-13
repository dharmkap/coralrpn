import Testing
import Foundation
import CoralMath
@testable import CoralEngine

@Suite("Comprehensive RPN & CalculatorEngine Tests")
struct ComprehensiveRPNTests {

    @Test("All 12 number theory & engineering actions in RPN mode")
    func newActionsInRPN() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)

        // GCD(48, 18) = 6
        calc.perform(.pushValue(CalcValue(48)))
        calc.perform(.pushValue(CalcValue(18)))
        calc.perform(.gcd)
        #expect(calc.rpn.x == CalcValue(6))

        // LCM(12, 18) = 36
        calc.perform(.pushValue(CalcValue(12)))
        calc.perform(.pushValue(CalcValue(18)))
        calc.perform(.lcm)
        #expect(calc.rpn.x == CalcValue(36))

        // HYP(3, 4) = 5
        calc.perform(.pushValue(CalcValue(3)))
        calc.perform(.pushValue(CalcValue(4)))
        calc.perform(.hypot)
        #expect(calc.rpn.x == CalcValue(5))

        // Δ%(80, 100) = 25
        calc.perform(.pushValue(CalcValue(80)))
        calc.perform(.pushValue(CalcValue(100)))
        calc.perform(.percentChange)
        #expect(calc.rpn.x == CalcValue(25))

        // FIB(10) = 55
        calc.perform(.pushValue(CalcValue(10)))
        calc.perform(.fibonacci)
        #expect(calc.rpn.x == CalcValue(55))

        // NEXTP(100) = 101
        calc.perform(.pushValue(CalcValue(100)))
        calc.perform(.nextPrime)
        #expect(calc.rpn.x == CalcValue(101))

        // Floor, Ceil, IP, FP, RND
        calc.perform(.pushValue(CalcValue(BigDecimal("-3.75")!)))
        calc.perform(.floor)
        #expect(calc.rpn.x == CalcValue(-4))

        calc.perform(.pushValue(CalcValue(BigDecimal("-3.75")!)))
        calc.perform(.ceil)
        #expect(calc.rpn.x == CalcValue(-3))

        calc.perform(.pushValue(CalcValue(BigDecimal("-3.75")!)))
        calc.perform(.intPart)
        #expect(calc.rpn.x == CalcValue(-3))

        calc.perform(.pushValue(CalcValue(BigDecimal("3.75")!)))
        calc.perform(.fracPart)
        #expect(calc.rpn.x == CalcValue(BigDecimal("0.75")!))

        calc.perform(.pushValue(CalcValue(BigDecimal("3.6")!)))
        calc.perform(.round)
        #expect(calc.rpn.x == CalcValue(4))

        // RAN pushes a number in [0, 1)
        calc.perform(.random)
        let r = calc.rpn.x.decimalValue!.doubleValue
        #expect(r >= 0.0 && r < 1.0)
    }

    @Test("Scientific notation entry (EE), CHS, backspace, CLx, AC, and LASTx")
    func entryEditingAndStackLifecycle() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)

        // 1.5 EE 3 = 1500
        calc.perform(.digit("1"))
        calc.perform(.digit("."))
        calc.perform(.digit("5"))
        calc.perform(.exponent)
        calc.perform(.digit("3"))
        calc.perform(.enter)
        #expect(calc.rpn.x == CalcValue(1500))

        // 2 EE +/- 3 = 0.002
        calc.perform(.digit("2"))
        calc.perform(.exponent)
        calc.perform(.toggleSign)
        calc.perform(.digit("3"))
        calc.perform(.multiply) // 1500 * 0.002 = 3
        #expect(calc.rpn.x.decimalValue == BigDecimal(3))

        // LASTx should recall 0.002
        calc.perform(.lastX)
        #expect(calc.rpn.x == CalcValue("0.002")!)  // exactly 1/500

        // Backspace during digit entry
        calc.perform(.digit("1"))
        calc.perform(.digit("2"))
        calc.perform(.digit("9"))
        calc.perform(.backspace)
        calc.perform(.enter)
        #expect(calc.rpn.x == CalcValue(12))

        // CLx clears X only; AC clears entire stack
        calc.perform(.clearEntry)
        #expect(calc.rpn.x == .zero)
        #expect(calc.rpn.y == CalcValue(12))
        calc.perform(.clearAll)
        #expect(calc.rpn.x == .zero)
        #expect(calc.rpn.y == .zero)
    }

    @Test("Variables (STO, RCL, M+, M−, MC) and History Tape")
    func variablesMemoryAndHistory() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)

        calc.perform(.pushValue(CalcValue(10)))
        calc.perform(.storeVariable("A"))
        #expect(calc.variables["A"] == CalcValue(10))

        calc.perform(.pushValue(CalcValue(5)))
        calc.perform(.memoryAdd("A"))
        #expect(calc.variables["A"] == CalcValue(15))

        calc.perform(.pushValue(CalcValue(3)))
        calc.perform(.memorySubtract("A"))
        #expect(calc.variables["A"] == CalcValue(12))

        calc.perform(.clearAll)
        calc.perform(.recallVariable("A"))
        #expect(calc.rpn.x == CalcValue(12))

        calc.perform(.memoryClear("A"))
        #expect(calc.variables["A"] == nil)

        // Performing operations records history
        calc.perform(.pushValue(CalcValue(6)))
        calc.perform(.pushValue(CalcValue(7)))
        calc.perform(.multiply)
        #expect(!calc.recentHistory.isEmpty)
        #expect(calc.recentHistory.first?.result == CalcValue(42))
    }

    @Test("Complex, Base-N, and Unit actions in RPN mode")
    func complexBaseAndUnitsInRPN() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)

        // Complex: sqrt(-4) = 2i -> conj = -2i -> Im = -2
        calc.perform(.pushValue(CalcValue(-4)))
        calc.perform(.sqrt)
        calc.perform(.conjugate)
        calc.perform(.imagPart)
        #expect((calc.rpn.x.decimalValue! - BigDecimal(-2)).magnitude < BigDecimal("1e-28")!)

        // Base-N: 0x0F AND 0x33 = 0x03
        calc.perform(.pushValue(CalcValue(15)))
        calc.perform(.convertBase(.hex))
        calc.perform(.pushValue(CalcValue(0x33)))
        calc.perform(.convertBase(.hex))
        calc.perform(.bitwiseAnd)
        if case .integer(let b) = calc.rpn.x {
            #expect(b.unsignedValue == 3)
        } else {
            Issue.record("Expected BaseNInteger result")
        }

        // Units: 1 m + 50 cm = 1.5 m
        calc.perform(.pushValue(CalcValue(1)))
        calc.perform(.applyUnit("m"))
        calc.perform(.pushValue(CalcValue(50)))
        calc.perform(.applyUnit("cm"))
        calc.perform(.add)
        if case .quantity(let q) = calc.rpn.x {
            #expect(q.unitSymbol == "m")
            #expect(q.value == BigDecimal("1.5")!)
        } else {
            Issue.record("Expected UnitQuantity result")
        }
    }

    @Test("Active numberBase entry: HEX A-F, BIN/OCT filtering, and switching back to DEC")
    func activeBaseHexAndBinaryEntry() {
        var calc = CalculatorEngine(inputMode: .rpn)

        // Switch to HEX and enter 0xFF + 0x01 = 0x100 (256)
        calc.perform(.convertBase(.hex))
        #expect(calc.numberBase == .hex)
        calc.perform(.digit("F"))
        calc.perform(.digit("F"))
        calc.perform(.enter)
        calc.perform(.digit("1"))
        calc.perform(.add)
        if case .integer(let b) = calc.rpn.x {
            #expect(b.unsignedValue == 256)
            #expect(b.formatted(in: .hex) == "0x100")
        } else {
            Issue.record("Expected BaseNInteger 0x100")
        }

        // Switch to BIN: typing "1", "2" (ignored), "0", "1" -> 0b101 (5)
        calc.perform(.convertBase(.bin))
        calc.perform(.digit("1"))
        calc.perform(.digit("2")) // invalid in BIN, ignored
        calc.perform(.digit("0"))
        calc.perform(.digit("1"))
        calc.perform(.enter)
        if case .integer(let b) = calc.rpn.x {
            #expect(b.unsignedValue == 5)
        } else {
            Issue.record("Expected BaseNInteger 0b101")
        }

        // Algebraic mode HEX entry: 0xA + 0x5 = 0xF (15)
        calc.switchMode(to: .algebraic)
        calc.perform(.convertBase(.hex))
        calc.perform(.digit("A"))
        calc.perform(.add)
        calc.perform(.digit("5"))
        calc.perform(.evaluate)
        if case .integer(let b) = calc.algebraic.ans {
            #expect(b.unsignedValue == 15)
        } else {
            Issue.record("Expected BaseNInteger 0xF in Algebraic mode")
        }

        // Switch back to DEC converts integer cleanly back to decimal
        calc.perform(.convertBase(.dec))
        #expect(calc.numberBase == .dec)
        #expect(calc.algebraic.ans == CalcValue(15))

        // Converting a non-integer decimal to HEX in ALG mode reports error cleanly and C/backspace recover
        calc.perform(.clearAll)
        calc.perform(.digit("3"))
        calc.perform(.digit("."))
        calc.perform(.digit("5"))
        calc.perform(.convertBase(.hex))
        #expect(calc.lastErrorMessage != nil)
        #expect(!calc.algebraic.ans.isError)
        #expect(calc.numberBase == .dec)
        // Converting a non-integer decimal to HEX in RPN mode reports error cleanly without corrupting X or base
        calc.switchMode(to: .rpn)
        calc.perform(.clearAll)
        calc.perform(.digit("3"))
        calc.perform(.digit("."))
        calc.perform(.digit("5"))
        calc.perform(.convertBase(.hex))
        #expect(calc.lastErrorMessage != nil)
        #expect(!calc.rpn.x.isError)
        #expect(calc.numberBase == .dec)
        calc.perform(.clearEntry)
        #expect(calc.lastErrorMessage == nil)
        #expect(calc.rpn.x == .zero)

        // Word size cycling (64->32->16->8) and Signed/Unsigned re-wrapping of 0xFF
        calc.perform(.convertBase(.hex))
        calc.perform(.digit("F"))
        calc.perform(.digit("F"))
        calc.perform(.enter)
        calc.cycleWordSize() // 32b
        calc.cycleWordSize() // 16b
        calc.cycleWordSize() // 8b
        #expect(calc.wordSize == .bits8)
        if case .integer(let b) = calc.rpn.x {
            #expect(b.signedValue == -1)
        } else {
            Issue.record("Expected 8-bit signed -1")
        }
        calc.toggleSignedBaseN() // UNS
        #expect(calc.isSignedBaseN == false)
        if case .integer(let b) = calc.rpn.x {
            #expect(b.unsignedValue == 255)
        } else {
            Issue.record("Expected 8-bit unsigned 255")
        }
    }

    @Test("Error reporting sets lastErrorMessage cleanly without overwriting X")
    func errorHandling() {
        var calc = CalculatorEngine(inputMode: .rpn)
        calc.perform(.pushValue(CalcValue(10)))
        calc.perform(.pushValue(.zero))
        calc.perform(.divide)
        #expect(calc.lastErrorMessage != nil)
        #expect(!calc.rpn.x.isError)

        // Unary 1/x on 0 also sets lastErrorMessage without overwriting X with error text
        calc.perform(.clearAll)
        calc.perform(.reciprocal)
        #expect(calc.lastErrorMessage != nil)
        #expect(calc.rpn.x == .zero)
    }
}

@Suite("Comprehensive Algebraic Evaluator & Programs Tests")
struct ComprehensiveAlgebraicTests {

    @Test("Typed decimals with small denominators stay exact (63/6*1.25 = 105/8)")
    func decimalLiteralsStayExact() {
        let exact = CalcFormatter(preferExact: true), float = CalcFormatter(preferExact: false)
        let v = AlgebraicEvaluator.evaluateString("63/6*1.25")
        #expect(exact.format(v) == "105/8")
        #expect(float.format(v) == "13.125")
        #expect(exact.format(AlgebraicEvaluator.evaluateString("0.1+0.2")) == "3/10")
        // Long decimals stay decimal, as on a Casio's natural display.
        #expect(exact.format(AlgebraicEvaluator.evaluateString("3.14159")) == "3.14159")
        #expect(exact.format(AlgebraicEvaluator.evaluateString("2.50")) == "5/2")
        #expect(exact.format(AlgebraicEvaluator.evaluateString("4.0")) == "4")
        // RPN: 63 ENTER 6 ÷ 1.25 ×.
        var e = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        for a: CalcAction in [.digit("6"), .digit("3"), .enter, .digit("6"), .divide, .digit("1"), .digit("."), .digit("2"), .digit("5"), .multiply] { e.perform(a) }
        #expect(e.format(e.currentValue) == "105/8")
    }

    @Test("Exact symbolic linear combinations and complex sqrt in AlgebraicEvaluator")
    func symbolicAndComplexEvaluation() {
        let expr1 = AlgebraicEvaluator.evaluateString("3*pi/2 + 4/5")
        #expect(CalcFormatter(preferExact: true).format(expr1) == "(15π + 8)/10")

        let expr2 = AlgebraicEvaluator.evaluateString("sqrt(-1)")
        #expect(CalcFormatter().format(expr2) == "i")

        let expr3 = AlgebraicEvaluator.evaluateString("sqrt(-9)")
        #expect(CalcFormatter().format(expr3) == "3i")
    }

    @Test("All 12 new functions in AlgebraicEvaluator")
    func newFunctionsInAlgebraicEvaluator() {
        #expect(AlgebraicEvaluator.evaluateString("gcd(48, 18)") == CalcValue(6))
        #expect(AlgebraicEvaluator.evaluateString("lcm(12, 18)") == CalcValue(36))
        #expect(AlgebraicEvaluator.evaluateString("hypot(3, 4)") == CalcValue(5))
        #expect(AlgebraicEvaluator.evaluateString("chg(80, 100)") == CalcValue(25))
        #expect(AlgebraicEvaluator.evaluateString("fib(10)") == CalcValue(55))
        #expect(AlgebraicEvaluator.evaluateString("nextp(100)") == CalcValue(101))
        #expect(AlgebraicEvaluator.evaluateString("floor(-3.2)") == CalcValue(-4))
        #expect(AlgebraicEvaluator.evaluateString("ceil(3.2)") == CalcValue(4))
        #expect(AlgebraicEvaluator.evaluateString("ip(-3.75)") == CalcValue(-3))
        #expect(AlgebraicEvaluator.evaluateString("fp(3.75)") == CalcValue(BigDecimal("0.75")!))
        #expect(AlgebraicEvaluator.evaluateString("rnd(3.6)") == CalcValue(4))
    }

    @Test("Variables, constants, and user formulas in AlgebraicEvaluator")
    func variablesAndUserFormulas() {
        let vars: [String: CalcValue] = ["x": CalcValue(3), "y": CalcValue(4)]
        let res = AlgebraicEvaluator.evaluateString("sqrt(x^2 + y^2)", variables: vars)
        #expect(res == CalcValue(5))

        let hyp = UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")
        let userRes = AlgebraicEvaluator.evaluateString("hyp(5, 12)", userFunction: { name, args in
            if name == hyp.name {
                return FormulaScriptEngine.evaluate(formula: hyp, arguments: args, angleMode: .deg)
            }
            return nil
        })
        #expect(userRes == CalcValue(13))
    }

    @Test("Default keystroke programs (Circle Area & Celsius → Fahrenheit)")
    func defaultKeystrokePrograms() {
        var calc = CalculatorEngine(inputMode: .rpn)
        let c2f = calc.keystrokePrograms.first { $0.name.contains("Celsius") }!
        calc.rpn.pushValue(CalcValue(100))
        KeystrokeRunner.run(program: c2f, engine: &calc)
        #expect(calc.rpn.x == CalcValue(212))

        // 0 °C -> 32 °F
        calc.rpn.pushValue(.zero)
        KeystrokeRunner.run(program: c2f, engine: &calc)
        #expect(calc.rpn.x == CalcValue(32))
    }
}

@Suite("Exponent cap and huge-value guards")
struct ExponentCapTests {
    @Test("Parsing rejects |exponent| > 9999; RPN EE entry stops at 4 exponent digits; HEX E digits unaffected")
    func exponentEntryCap() {
        #expect(BigDecimal("1e9999") != nil)
        #expect(BigDecimal("1e-9999") != nil)
        #expect(BigDecimal("1e10000") == nil)
        #expect(BigDecimal("1e-10000") == nil)
        #expect(AlgebraicEvaluator.evaluateString("1e99999").isError)

        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        calc.perform(.digit("1"))
        calc.perform(.exponent)
        for _ in 0..<6 { calc.perform(.digit("9")) }
        calc.perform(.enter)
        #expect(calc.rpn.x.decimalValue == BigDecimal("1e9999"))

        // HEX: 'E' is a digit, so more than 4 digits after it must still be accepted
        var hex = CalculatorEngine(inputMode: .rpn)
        hex.perform(.convertBase(.hex))
        for d in ["1", "E", "1", "2", "3", "4", "5"] { hex.perform(.digit(d)) }
        hex.perform(.enter)
        if case .integer(let b) = hex.rpn.x {
            #expect(b.formatted(in: .hex) == "0x1E12345")
        } else {
            Issue.record("Expected HEX integer")
        }
    }

    @Test("Squaring 1e9999 repeatedly stays fast (no 10^exponent materialization)")
    func hugeComputedValuesDoNotHang() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        calc.perform(.digit("1"))
        calc.perform(.exponent)
        for _ in 0..<4 { calc.perform(.digit("9")) }
        for _ in 0..<5 { calc.perform(.square) } // 1e319968
        #expect(calc.rpn.x.decimalValue?.orderOfMagnitude == 319968)
        #expect(BigDecimal("1e30")!.intValue == nil)
        #expect(MathOperations.fibonacci(calc.rpn.x).isError)
    }
}

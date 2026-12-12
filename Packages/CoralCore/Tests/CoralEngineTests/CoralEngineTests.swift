import Testing
import CoralMath
@testable import CoralEngine

@Suite("RPN Engine Tests")
struct RPNEngineTests {
    @Test("Classic 4-level stack lift and T-replication")
    func classic4StackLiftAndTReplication() {
        var rpn = RPNEngine(mode: .classic4)
        // Enter 1, 2, 3, 4 onto X, Y, Z, T
        rpn.inputDigit("1"); rpn.enter()
        rpn.inputDigit("2"); rpn.enter()
        rpn.inputDigit("3"); rpn.enter()
        rpn.inputDigit("4")
        #expect(rpn.x == CalcValue(4))
        #expect(rpn.y == CalcValue(3))
        #expect(rpn.z == CalcValue(2))
        #expect(rpn.t == CalcValue(1))

        // Add: Y + X = 3 + 4 = 7; Z->Y (2), T->Z (1), T replicates (1)!
        rpn.applyBinary(MathOperations.add)
        #expect(rpn.x == CalcValue(7))
        #expect(rpn.y == CalcValue(2))
        #expect(rpn.z == CalcValue(1))
        #expect(rpn.t == CalcValue(1))
        #expect(rpn.lastX == CalcValue(4))

        // After binary op, stackLiftEnabled is true, so typing 5 lifts stack
        rpn.inputDigit("5")
        #expect(rpn.x == CalcValue(5))
        #expect(rpn.y == CalcValue(7))
        #expect(rpn.z == CalcValue(2))
        #expect(rpn.t == CalcValue(1))
    }

    @Test("ENTER disables stack lift so next digit overwrites X")
    func enterDisablesStackLift() {
        var rpn = RPNEngine(mode: .classic4)
        rpn.inputDigit("1"); rpn.inputDigit("2")
        rpn.enter()
        // X = 12, Y = 12, stackLiftEnabled = false
        #expect(rpn.x == CalcValue(12))
        #expect(rpn.y == CalcValue(12))
        rpn.inputDigit("3")
        // X overwritten with 3, Y stays 12!
        #expect(rpn.x == CalcValue(3))
        #expect(rpn.y == CalcValue(12))
        rpn.applyBinary(MathOperations.subtract) // 12 - 3 = 9
        #expect(rpn.x == CalcValue(9))
    }

    @Test("Unlimited stack mode grows beyond 4 levels")
    func unlimitedStackMode() {
        var rpn = RPNEngine(mode: .unlimited)
        for i in 1...6 {
            rpn.pushValue(CalcValue(i))
        }
        #expect(rpn.levels.count == 6)
        #expect(rpn.x == CalcValue(6))
        rpn.drop()
        #expect(rpn.levels.count == 5)
        #expect(rpn.x == CalcValue(5))
    }

    @Test("Swap, Roll Down, Roll Up, LastX")
    func stackManipulation() {
        var rpn = RPNEngine(mode: .classic4)
        rpn.pushValue(CalcValue(10))
        rpn.pushValue(CalcValue(20))
        rpn.swapXY()
        #expect(rpn.x == CalcValue(10))
        #expect(rpn.y == CalcValue(20))
        rpn.rollDown()
        #expect(rpn.x == CalcValue(20))
        rpn.rollUp()
        #expect(rpn.x == CalcValue(10))
    }
}

@Suite("Algebraic Engine Tests")
struct AlgebraicEngineTests {
    @Test("Operator precedence and implicit multiplication")
    func precedenceAndImplicitMul() {
        #expect(AlgebraicEvaluator.evaluateString("2 + 3 * 4") == CalcValue(14))
        #expect(AlgebraicEvaluator.evaluateString("(2 + 3) * 4") == CalcValue(20))
        #expect(AlgebraicEvaluator.evaluateString("2^3^2") == CalcValue(512)) // Right-associative
        #expect(AlgebraicEvaluator.evaluateString("3(4 + 5)") == CalcValue(27))
        #expect(AlgebraicEvaluator.evaluateString("2sin(30)", angleMode: .deg) == CalcValue(1))
        #expect(AlgebraicEvaluator.evaluateString("5!") == CalcValue(120))
    }

    @Test("Cursor editing and live preview with auto-closed parens")
    func cursorEditingAndLivePreview() {
        var alg = AlgebraicEngine()
        alg.insertFunction("sin")
        alg.insertDigit("3")
        alg.insertDigit("0")
        // Even without closing ')', live preview evaluates sin(30°) = 1/2
        let preview = alg.livePreview(angleMode: .deg)
        #expect(preview == .real(.rational(Rational(1, 2))))

        // Move cursor left before "30" and insert "6", then backspace "3" -> sin(60)
        alg.moveCursorLeft()
        alg.insertDigit("2")
        alg.insertToken(.binaryOp("×"))
        let preview2 = alg.livePreview(angleMode: .deg)
        #expect(preview2 == .real(.radical(coeff: Rational(1, 2), radicand: BigInt(3))))
    }

    @Test("Mode switching carries X ↔ ANS")
    func modeSwitchingCarryOver() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        calc.perform(.digit("4"))
        calc.perform(.digit("2"))
        calc.perform(.enter)
        calc.switchMode(to: .algebraic)
        #expect(calc.algebraic.ans == CalcValue(42))

        // Perform + 8 in algebraic (uses ANS automatically)
        calc.perform(.add)
        calc.perform(.digit("8"))
        calc.perform(.evaluate)
        #expect(calc.algebraic.ans == CalcValue(50))

        // Switch back to RPN -> X is 50
        calc.switchMode(to: .rpn)
        #expect(calc.rpn.x == CalcValue(50))
    }

    @Test("logᵧx: base from Y, argument from X; exact when the answer is n or 1/n")
    func logBaseYofX() {
        var calc = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)
        calc.perform(.digit("2")); calc.perform(.enter); calc.perform(.digit("8"))
        calc.perform(.logBase)
        #expect(calc.rpn.x == CalcValue(3))

        #expect(AlgebraicEvaluator.evaluateString("logb(2, 1024)") == CalcValue(10))
        #expect(AlgebraicEvaluator.evaluateString("logb(10, 0.001)") == CalcValue(-3))
        #expect(AlgebraicEvaluator.evaluateString("logb(8, 2)") == .real(.rational(Rational(1, 3))))
        #expect(AlgebraicEvaluator.evaluateString("logb(3, 1)") == .zero)
        let log3of10 = AlgebraicEvaluator.evaluateString("logb(3, 10)").decimalValue!
        #expect((log3of10 - BigDecimal("2.0959032742893846")!).magnitude < BigDecimal("1e-15")!)

        #expect(AlgebraicEvaluator.evaluateString("logb(1, 5)").isError)
        #expect(AlgebraicEvaluator.evaluateString("logb(-2, 8)").isError)
        #expect(AlgebraicEvaluator.evaluateString("logb(2, 0)").isError)
        #expect(AlgebraicEvaluator.evaluateString("logb(2)").isError)
    }
}

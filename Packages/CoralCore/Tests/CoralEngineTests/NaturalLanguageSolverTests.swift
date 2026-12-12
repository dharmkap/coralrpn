import Testing
import CoralMath
@testable import CoralEngine

@Suite("Coral AI solver (shared with Android)")
struct NaturalLanguageSolverTests {
    let engine = CalculatorEngine(inputMode: .rpn, stackMode: .classic4, angleMode: .deg)

    func answer(_ q: String) -> String? { NaturalLanguageSolver.solve(q, engine: engine)?.formattedResult }

    @Test("Math phrases and exact results")
    func math() {
        #expect(answer("What is the sqrt of -1?") == "i")
        #expect(answer("What is the square root of 144?") == "12")
        #expect(answer("3*pi/2 + 4/5") == "(15π + 8)/10")
        #expect(answer("15% of 240") == "36")
        #expect(answer("GCD of 48 and 18") == "6")
        #expect(answer("LCM of 12 and 18") == "36")
        #expect(answer("factorial of 7") == "5,040")
        #expect(answer("fibonacci of 10") == "55")
        #expect(answer("Convert 100 km to mi")?.contains("mi") == true)
        #expect(answer("tell me a joke") == nil)
    }

    @Test("Logarithms to any base, with logᵧx keystrokes")
    func logsAnyBase() {
        for q in ["log base 3 of 81", "What is the log base 3 of 81?", "logarithm to base 3 of 81",
                  "log of 81 to base 3", "log of 81 in base 3", "log of 81 base 3",
                  "log3 81", "log₃ 81", "log_3(81)", "log_3 of 81"] {
            #expect(answer(q) == "4", "\(q)")
        }
        #expect(answer("log base 8 of 2") == "1/3")
        #expect(answer("log base 2 of 1024") == "10")
        #expect(answer("log base 10 of 1000") == "3")
        #expect(answer("log base 1.5 of 2.25") == "2")
        #expect(answer("log base e of 1") == "0")
        #expect(answer("log of 100") == "2")              // plain log stays base 10
        #expect(answer("log base 1 of 5") == nil)        // domain error: no answer

        let a = NaturalLanguageSolver.solve("log base 3 of 81", engine: engine)
        #expect(a?.expression == "logb(3, 81)")
        #expect(a?.rpnSteps == ["3", "ENTER", "81", "2nd → 9 (logᵧx)"])
    }

    @Test("Loans answer what was asked")
    func loans() {
        #expect(answer("What are the interest payments on a 30 year loan of $550000 at 7%") == "$767298.94 total interest")
        #expect(answer("total paid on a 400000 loan at 6% for 30 years") == "$863352.76 total paid")
        #expect(answer("payment on 400000 at 6% interest for 30 years") == "$2398.20 / mo")
        #expect(answer("30-year mortgage of 400000 at 6.5%") == "$2528.27 / mo")
        #expect(answer("loan of 1.5m at 6% for 30 years") == "$8993.26 / mo")
        #expect(answer("loan of 400000USD at 6% for 30 years")?.hasSuffix("/ mo") != true)
    }

    @Test("Formula templates evaluate; model output is normalized and checked")
    func templates() {
        let cyl = NaturalLanguageSolver.formulaTemplate(for: "cylinder volume")
        #expect(cyl?.name == "cylVol" && cyl?.parameters == ["r", "h"])
        #expect(NaturalLanguageSolver.formulaTemplate(for: "torque on a wrench") == nil)
        #expect(NaturalLanguageSolver.normalizeModelMath(" π * r² * h ") == "π * r^2 * h")
        #expect(NaturalLanguageSolver.isEvaluable(UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")))
        #expect(!NaturalLanguageSolver.isEvaluable(UserFormula(name: "bad", parameters: ["x"], body: "x + (")))
    }
}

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
import CoralMath

/// An answer from Coral's own natural-language solver: every number is computed by CoralCore.
public struct SolverAnswer: Sendable {
    public let prompt: String
    public let expression: String?
    public let verifiedValue: CalcValue?
    public let formattedResult: String?
    public let rpnSteps: [String]
    public let explanation: String

    public init(prompt: String, expression: String?, verifiedValue: CalcValue?, formattedResult: String?,
                rpnSteps: [String], explanation: String) {
        self.prompt = prompt
        self.expression = expression
        self.verifiedValue = verifiedValue
        self.formattedResult = formattedResult
        self.rpnSteps = rpnSteps
        self.explanation = explanation
    }
}

/// A ready-made formula and keystroke program for a common request ("cylinder volume", "c to f").
public struct FormulaTemplate: Sendable {
    public let name: String
    public let parameters: [String]
    public let formulaBody: String
    public let rpnSteps: [KeystrokeStep]
    public let summary: String

    public init(name: String, parameters: [String], formulaBody: String, rpnSteps: [KeystrokeStep], summary: String) {
        self.name = name
        self.parameters = parameters
        self.formulaBody = formulaBody
        self.rpnSteps = rpnSteps
        self.summary = summary
    }
}

/// Coral AI's deterministic solver, shared by the iOS and Android apps. Questions are answered only
/// here; an on-device language model may explain a result or draft a formula, never answer.
public enum NaturalLanguageSolver {

    // MARK: - Formula templates

    public static func formulaTemplate(for description: String) -> FormulaTemplate? {
        let lower = description.lowercased()

        // Built-in deterministic templates for common engineering/math/finance requests
        if lower.contains("compound") || lower.contains("interest") {
            return FormulaTemplate(
                name: "compound",
                parameters: ["P", "r", "n"],
                formulaBody: "P * (1 + r)^n",
                rpnSteps: [
                    .action(.swapXY),
                    .action(.pushValue(CalcValue(1))),
                    .action(.add),
                    .action(.swapXY),
                    .action(.power),
                    .action(.multiply),
                    .rtn
                ],
                summary: "Computes compound growth A = P·(1 + r)^n. In RPN: enter P, ENTER, r, ENTER, n, then XEQ."
            )
        }
        if lower.contains("cylinder") && lower.contains("vol") {
            return FormulaTemplate(
                name: "cylVol",
                parameters: ["r", "h"],
                formulaBody: "pi * r^2 * h",
                rpnSteps: [.action(.swapXY), .action(.square), .action(.constant("π")), .action(.multiply), .action(.multiply), .rtn],
                summary: "Cylinder volume V = πr²h. In RPN: enter r, ENTER, h, then XEQ."
            )
        }
        if lower.contains("sphere") && lower.contains("vol") {
            return FormulaTemplate(
                name: "sphereVol",
                parameters: ["r"],
                formulaBody: "(4/3) * pi * r^3",
                rpnSteps: [.action(.cube), .action(.constant("π")), .action(.multiply), .action(.pushValue(CalcValue(4))), .action(.multiply), .action(.pushValue(CalcValue(3))), .action(.divide), .rtn],
                summary: "Sphere volume V = (4/3)πr³. In RPN: enter radius r, then XEQ."
            )
        }
        let toF = lower.containsPattern(#"\b(?:c|celsius)\s*(?:to|→|->)\s*(?:f|fahrenheit)\b|\bto\s+(?:f|fahrenheit)\b"#)
        let toC = lower.containsPattern(#"\b(?:f|fahrenheit)\s*(?:to|→|->)\s*(?:c|celsius)\b|\bto\s+(?:c|celsius)\b"#)
        if toF || (lower.contains("celsius") && !toC) {
            return FormulaTemplate(
                name: "c2f",
                parameters: ["C"],
                formulaBody: "C * 9 / 5 + 32",
                rpnSteps: [
                    .action(.pushValue(CalcValue(9))),
                    .action(.multiply),
                    .action(.pushValue(CalcValue(5))),
                    .action(.divide),
                    .action(.pushValue(CalcValue(32))),
                    .action(.add),
                    .rtn
                ],
                summary: "Converts Celsius to Fahrenheit: F = C × 9/5 + 32. In RPN: enter °C, then XEQ."
            )
        }
        if toC || lower.contains("fahrenheit") {
            return FormulaTemplate(
                name: "f2c",
                parameters: ["F"],
                formulaBody: "(F - 32) * 5 / 9",
                rpnSteps: [.action(.pushValue(CalcValue(32))), .action(.subtract), .action(.pushValue(CalcValue(5))), .action(.multiply), .action(.pushValue(CalcValue(9))), .action(.divide), .rtn],
                summary: "Converts Fahrenheit to Celsius: C = (F − 32) × 5/9. In RPN: enter °F, then XEQ."
            )
        }
        if lower.contains("bmi") {
            return FormulaTemplate(
                name: "bmi",
                parameters: ["kg", "m"],
                formulaBody: "kg / m^2",
                rpnSteps: [.action(.square), .action(.divide), .rtn],
                summary: "Body Mass Index = kg / m². In RPN: enter kg, ENTER, height in m, then XEQ."
            )
        }
        if lower.contains("kinetic") || lower.containsPattern(#"\bke\b"#) {
            return FormulaTemplate(
                name: "kineticE",
                parameters: ["m", "v"],
                formulaBody: "0.5 * m * v^2",
                rpnSteps: [.action(.square), .action(.multiply), .action(.pushValue(CalcValue(2))), .action(.divide), .rtn],
                summary: "Kinetic energy KE = ½mv². In RPN: enter mass m, ENTER, velocity v, then XEQ."
            )
        }

        return nil
    }

    /// True if the formula evaluates without error for at least one of a few sample argument sets.
    /// Several sets so a legitimate domain gap (e.g. 1/(x-2) at x = 2) doesn't reject a valid formula.
    public static func isEvaluable(_ formula: UserFormula) -> Bool {
        let samples: [CalcValue] = [CalcValue(3), CalcValue(BigDecimal("0.5")!), CalcValue(7)]
        return samples.contains { sample in
            let args = Array(repeating: sample, count: formula.parameters.count)
            return !FormulaScriptEngine.evaluate(formula: formula, arguments: args, angleMode: .rad).isError
        }
    }

    // MARK: - Question solver

    /// What the AI screen says when a question isn't understood (both apps).
    public static let notUnderstood = "Try phrasing as an expression (e.g. \"3*pi/2 + 4/5\"), a unit conversion (\"convert 100 km to mi\"), a loan (\"monthly payment on 400000 at 6.5% for 30 years\"), or a function (\"gcd of 48 and 18\", \"factorial of 7\")."
    /// What it says for an empty question.
    public static let emptyQuestion = "Enter a math question, unit conversion, loan calculation, or RPN question."

    public static func solve(_ query: String, engine: CalculatorEngine) -> SolverAnswer? {
        let lower = query.lowercased()

        // 1. Mortgage / Loan monthly payment
        if lower.contains("payment") || lower.contains("mortgage") || lower.contains("loan") {
            if let parsed = parseLoanQuery(query) {
                let principal = parsed.principal
                let ratePct = parsed.ratePct
                let years = parsed.years
                let n = years * 12.0
                let r = (ratePct / 100.0) / 12.0
                if n > 0 && principal > 0 && ratePct >= 0 {
                    let pmt: Double
                    if r == 0 {
                        pmt = principal / n
                    } else {
                        let factor = pow(1.0 + r, n)
                        pmt = principal * (r * factor) / (factor - 1.0)
                    }
                    if pmt.isFinite {
                        let pStr = cleanNum(principal)
                        let nStr = cleanNum(n)
                        let yStr = cleanNum(years)
                        let rStr = cleanNum(ratePct)
                        let money = { (v: Double) in "$" + cFormat("%.2f", v) }
                        let pmtSteps = ["FIN", "PV: \(pStr)", "I/Y: \(rStr)", "N: \(nStr)", "Solve PMT"]
                        let intro = "For a \(money(principal)) loan at \(rStr)% APR over \(yStr) years (\(nStr) monthly payments), the monthly payment is \(money(pmt))"
                        let totalPaid = pmt * n
                        let answer: (value: Double, result: String, expr: String, steps: [String], explain: String)
                        switch Self.loanQuestion(query) {
                        case .totalInterest:
                            answer = (totalPaid - principal, "\(money(totalPaid - principal)) total interest",
                                      "PMT × \(nStr) − \(pStr)", pmtSteps + ["× \(nStr)", "− \(pStr)"],
                                      intro + ", so you pay \(money(totalPaid)) in total, of which \(money(totalPaid - principal)) is interest.")
                        case .totalPaid:
                            answer = (totalPaid, "\(money(totalPaid)) total paid", "PMT × \(nStr)", pmtSteps + ["× \(nStr)"],
                                      intro + ", so you pay \(money(totalPaid)) in total (\(money(totalPaid - principal)) of it interest).")
                        case .monthlyPayment:
                            answer = (pmt, "\(money(pmt)) / mo", "TVM PMT(PV=\(pStr), I/Y=\(rStr)%, N=\(nStr))", pmtSteps,
                                      intro + ".")
                        }
                        return SolverAnswer(
                            prompt: query,
                            expression: answer.expr,
                            verifiedValue: .real(ExactReal(BigDecimal(answer.value))),
                            formattedResult: answer.result,
                            rpnSteps: answer.steps,
                            explanation: answer.explain
                        )
                    }
                }
            }
        }

        // 2. Unit conversion: "convert 100 km to mi" or "88 mph in m/s"
        if let conv = tryUnitConversion(query, engine: engine) {
            return conv
        }

        // 3. Percentage: "15% of 240" or "27% of the speed of light"
        if lower.contains("% of") || lower.contains("percent of") {
            let nums = extractNumbers(from: query)
            if nums.count == 1, let constant = matchPhysicalConstant(in: lower) {
                let p = nums[0]
                let factor = BigDecimal(p) / BigDecimal(100)
                let scaled = constant.quantity.scaled(by: factor)
                let val = CalcValue.quantity(scaled)
                let formatted = engine.format(val)
                var extra = ""
                if constant.symbol == "c" {
                    let kms = scaled.value.doubleValue / 1000.0
                    let mis = scaled.value.doubleValue / 1609.344
                    extra = cFormat(" (≈ %.2f km/s or %.2f mi/s)", kms, mis)
                }
                return SolverAnswer(
                    prompt: query,
                    expression: "(\(cleanNum(p)) / 100) * \(constant.symbol)",
                    verifiedValue: val,
                    formattedResult: formatted,
                    rpnSteps: ["UNIT → \(constant.symbol)", cleanNum(p), "2nd → EE (%)", "×"],
                    explanation: "\(cleanNum(p))% of \(constant.name.lowercased()) (\(constant.symbol)) = \(formatted)\(extra)."
                )
            }
            if nums.count >= 2 {
                let p = nums[0], base = nums[1]
                let expr = "(\(p) / 100) * \(base)"
                if let val = evaluateExpr(expr, engine: engine) {
                    return SolverAnswer(
                        prompt: query,
                        expression: expr,
                        verifiedValue: val,
                        formattedResult: engine.format(val),
                        rpnSteps: [cleanNum(base), "ENTER", cleanNum(p), "2nd → EE (%)", "×"],
                        explanation: "\(cleanNum(p))% of \(cleanNum(base)) = \(engine.format(val))."
                    )
                }
            }
        }

        // 3b. Direct physical constant lookup (e.g. "what is the speed of light?")
        if extractNumbers(from: query).isEmpty, let constant = matchPhysicalConstant(in: lower) {
            let val = CalcValue.quantity(constant.quantity)
            let formatted = engine.format(val)
            var extra = ""
            if constant.symbol == "c" {
                let mis = constant.quantity.value.doubleValue / 1609.344
                extra = cFormat(" (≈ %.2f mi/s)", mis)
            }
            return SolverAnswer(
                prompt: query,
                expression: constant.symbol,
                verifiedValue: val,
                formattedResult: formatted,
                rpnSteps: ["UNIT → Constants → \(constant.symbol)"],
                explanation: "\(constant.name) (\(constant.symbol)) = \(formatted)\(extra)."
            )
        }

        // 4. Named functions in natural language
        let nums = extractNumbers(from: query)
        if (lower.contains("gcd") || lower.contains("gcm") || lower.contains("greatest common")),
           nums.count >= 2, let a = safeInt(nums[0]), let b = safeInt(nums[1]) {
            let val = MathOperations.gcd(CalcValue(a), CalcValue(b))
            return SolverAnswer(
                prompt: query,
                expression: "gcd(\(a), \(b))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(a)", "ENTER", "\(b)", "GCD"],
                explanation: "The greatest common divisor of \(a) and \(b) is \(engine.format(val))."
            )
        }
        if (lower.contains("lcm") || lower.contains("lcd") || lower.contains("least common")),
           nums.count >= 2, let a = safeInt(nums[0]), let b = safeInt(nums[1]) {
            let val = MathOperations.lcm(CalcValue(a), CalcValue(b))
            return SolverAnswer(
                prompt: query,
                expression: "lcm(\(a), \(b))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(a)", "ENTER", "\(b)", "2nd → GCD (LCM)"],
                explanation: "The least common multiple (LCD) of \(a) and \(b) is \(engine.format(val))."
            )
        }
        if (lower.contains("hypot") || lower.contains("pythag")), nums.count >= 2 {
            let val = MathOperations.hypot(.real(ExactReal(BigDecimal(nums[0]))), .real(ExactReal(BigDecimal(nums[1]))))
            return SolverAnswer(
                prompt: query,
                expression: "hypot(\(cleanNum(nums[0])), \(cleanNum(nums[1])))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: [cleanNum(nums[0]), "ENTER", cleanNum(nums[1]), "HYP"],
                explanation: "Hypotenuse √(\(cleanNum(nums[0]))² + \(cleanNum(nums[1]))²) = \(engine.format(val))."
            )
        }
        if lower.contains("factorial"), let raw = nums.first, let n = safeInt(raw) {
            let val = MathOperations.factorial(CalcValue(n))
            return SolverAnswer(
                prompt: query,
                expression: "\(n)!",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "2nd → 1/x (x!)"],
                explanation: "\(n)! = \(engine.format(val))."
            )
        }
        if lower.contains("fib"), let raw = nums.first, let n = safeInt(raw) {
            let val = MathOperations.fibonacci(CalcValue(n))
            return SolverAnswer(
                prompt: query,
                expression: "fib(\(n))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "FIB"],
                explanation: "The \(n)-th Fibonacci number is \(engine.format(val))."
            )
        }
        if (lower.contains("choose") || lower.contains("combination")),
           nums.count >= 2, let n = safeInt(nums[0]), let k = safeInt(nums[1]) {
            let val = MathOperations.combinations(CalcValue(n), CalcValue(k))
            return SolverAnswer(
                prompt: query,
                expression: "nCr(\(n), \(k))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "ENTER", "\(k)", "2nd → 5 (nCr)"],
                explanation: "\(n) choose \(k) = \(engine.format(val))."
            )
        }

        if lower.contains("next prime") || lower.contains("prime after") || lower.contains("prime >="), let n = nums.first {
            let val = MathOperations.nextPrime(.real(ExactReal(BigDecimal(n))))
            return SolverAnswer(
                prompt: query,
                expression: "nextp(\(cleanNum(n)))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: [cleanNum(n), "2nd → FIB (P≥x)"],
                explanation: "The smallest prime number ≥ \(cleanNum(n)) is \(engine.format(val))."
            )
        }

        // 5. Natural-language math phrase translation + direct CoralCore AlgebraicEngine evaluation
        let translated = translateEnglishMath(query)
        if !translated.expr.isEmpty,
           let val = evaluateExpr(translated.expr, engine: engine),
           !isCalcError(val) {
            let fmt = engine.format(val)
            let steps = translated.rpnSteps.isEmpty ? ["ALG: \(translated.expr)", "="] : translated.rpnSteps
            return SolverAnswer(
                prompt: query,
                expression: translated.expr,
                verifiedValue: val,
                formattedResult: fmt,
                rpnSteps: steps,
                explanation: translated.note ?? "Evaluated `\(translated.expr)` = `\(fmt)` using Coral's exact math engine."
            )
        }

        return nil
    }

    private static func isCalcError(_ val: CalcValue) -> Bool {
        if case .error = val { return true }
        return false
    }

    /// Translates common English math phrasings (e.g. "What is the sqrt of -1?", "2 to the power of 10",
    /// "sine of 30", "5 times 6 plus 2") into clean `CoralCore` expressions and RPN keystroke hints.
    private static func translateEnglishMath(_ raw: String) -> (expr: String, rpnSteps: [String], note: String?) {
        var s = raw.trimmed()

        // Strip common conversational prefixes/punctuation
        let prefixes = [
            "what is the ", "what's the ", "whats the ",
            "what is ", "what's ", "whats ",
            "calculate the ", "calculate ", "compute the ", "compute ",
            "find the ", "find ", "evaluate the ", "evaluate ",
            "solve ", "tell me the ", "tell me "
        ]
        let lowerInit = s.lowercased()
        for p in prefixes where lowerInit.hasPrefix(p) {
            s = String(s.dropFirst(p.count))
            break
        }
        s = s.replacing("?", with: "")
            .trimmed()

        // Normalize natural-language function & operator phrases
        let replacements: [(String, String)] = [
            ("square root of ", "sqrt("),
            ("sqrt of ", "sqrt("),
            ("cube root of ", "cbrt("),
            ("cbrt of ", "cbrt("),
            ("natural log of ", "ln("),
            ("ln of ", "ln("),
            ("log of ", "log("),
            ("sine of ", "sin("),
            ("sin of ", "sin("),
            ("cosine of ", "cos("),
            ("cos of ", "cos("),
            ("tangent of ", "tan("),
            ("tan of ", "tan("),
            ("arcsin of ", "asin("),
            ("arccos of ", "acos("),
            ("arctan of ", "atan("),
            ("absolute value of ", "abs("),
            ("abs of ", "abs("),
            ("floor of ", "floor("),
            ("ceiling of ", "ceil("),
            ("ceil of ", "ceil("),
            ("round of ", "rnd("),
            ("round ", "rnd("),
            ("golden ratio", "phi"),
            (" to the power of ", "^"),
            (" raised to the power of ", "^"),
            (" raised to ", "^"),
            (" squared", "^2"),
            (" cubed", "^3"),
            (" divided by ", "/"),
            (" over ", "/"),
            (" multiplied by ", "*"),
            (" times ", "*"),
            (" plus ", "+"),
            (" minus ", "-")
        ]

        // Logarithms to any base → logb(base, x), the logᵧx key: "log base 3 of 81",
        // "logarithm to base 3 of 81", "log of 81 to/in base 3", "log of 81 base 3", "log3 81", "log₃ 81", "log_3(81)".
        var logParts: (base: String, arg: String)? = nil
        // Subscript bases: "log₃81" → "log_3 81".
        let subscripts = Array("₀₁₂₃₄₅₆₇₈₉")
        var sub = "", inSubscript = false
        for ch in s {
            if let d = subscripts.firstIndex(of: ch) {
                sub += (inSubscript ? "" : "_") + String(d)
                inSubscript = true
            } else {
                if inSubscript { sub += " " }
                inSubscript = false
                sub.append(ch)
            }
        }
        s = sub
        let base = #"(e|π|pi|\d+(?:\.\d+)?)"#
        let logPatterns: [(pattern: String, base: Int, arg: Int)] = [
            (#"^log(?:arithm)?\s+(?:to\s+|in\s+)?base\s+"# + base + #"\s+(?:of\s+)?(.+)$"#, 1, 2),
            (#"^log(?:arithm)?\s+of\s+(.+?)\s+(?:(?:to|in)\s+)?base\s+"# + base + "$", 2, 1),
            (#"^log_?"# + base + #"\s*(?:of\s+)?(.+)$"#, 1, 2),
        ]
        for lp in logPatterns {
            guard let m = s.firstPatternMatch(lp.pattern, ignoreCase: true), let b = m[lp.base], let a = m[lp.arg] else { continue }
            var arg = s[a].trimmed(newlines: false)
            if arg.hasPrefix("("), arg.hasSuffix(")") { arg = String(arg.dropFirst().dropLast()) }
            logParts = (String(s[b]).lowercased(), arg)
            s = "logb(\(logParts!.base), \(arg))"
            break
        }

        var matchedFn: String? = nil
        for (phrase, repl) in replacements {
            if let range = s.rangeIgnoringCase(of: phrase) {
                if repl.hasSuffix("(") {
                    matchedFn = String(repl.dropLast())
                }
                s.replaceSubrange(range, with: repl)
            }
        }

        // Balance any unclosed '(' created by "sqrt of X" -> "sqrt(X)"
        let opens = s.filter { $0 == "(" }.count
        let closes = s.filter { $0 == ")" }.count
        if opens > closes {
            s += String(repeating: ")", count: opens - closes)
        }

        // Strip stray leading "the " if still present
        if s.lowercased().hasPrefix("the ") {
            s = String(s.dropFirst(4))
        }
        s = s.trimmed()

        // Build helpful RPN keystroke hints for single-argument unary phrases like sqrt(-1)
        var rpnSteps: [String] = []
        var note: String? = nil
        if let fn = matchedFn, let openIdx = s.firstIndex(of: "("), let closeIdx = s.lastIndex(of: ")") {
            let arg = String(s[s.index(after: openIdx)..<closeIdx]).trimmed(newlines: false)
            let argSteps: [String] = arg.hasPrefix("-") ? [String(arg.dropFirst()), "±"] : [arg]
            let keyHint: String? = {
                switch fn {
                case "sqrt": return "2nd → x² (√x)"
                case "cbrt": return "2nd → 8 (∛x)"
                case "sin": return "sin"
                case "cos": return "cos"
                case "tan": return "tan"
                case "asin": return "2nd → sin (sin⁻¹)"
                case "acos": return "2nd → cos (cos⁻¹)"
                case "atan": return "2nd → tan (tan⁻¹)"
                case "ln": return "ln"
                case "log": return "log"
                case "abs": return "2nd → ± (|x|)"
                case "floor": return "⌊x⌋"
                case "ceil": return "2nd → ⌊x⌋ (⌈x⌉)"
                case "rnd": return "RND"
                default: return nil
                }
            }()
            if let keyHint {
                rpnSteps = argSteps + [keyHint]
            }
            if fn == "sqrt", let num = Double(arg), num < 0 {
                note = "The square root of a negative number promotes automatically to a complex number: √(\(arg)) = \(arg == "-1" ? "i" : "imaginary root")."
            }
        }

        // logᵧx: base into Y, argument into X (only when the argument is a plain number).
        if let lp = logParts, Double(lp.arg) != nil {
            let baseKey = lp.base == "e" ? "2nd → π (e)" : (lp.base == "pi" ? "π" : lp.base)
            rpnSteps = [baseKey, "ENTER", lp.arg, "2nd → 9 (logᵧx)"]
        }

        return (s, rpnSteps, note)
    }

    private static func tryUnitConversion(_ query: String, engine: CalculatorEngine) -> SolverAnswer? {
        let pattern = #"(-?\d+(?:\.\d+)?)\s*([a-zA-Z°/²³]+)\s+(?:to|in|into|->)\s+([a-zA-Z°/²³]+)"#
        guard let match = query.firstPatternMatch(pattern, ignoreCase: true),
              let r1 = match[1], let r2 = match[2], let r3 = match[3] else {
            return nil
        }
        let numStr = String(query[r1])
        let fromSym = String(query[r2])
        let toSym = String(query[r3])
        guard let dec = BigDecimal(numStr),
              let fromUnit = findUnit(matching: fromSym),
              let toUnit = findUnit(matching: toSym),
              let converted = UnitQuantity(value: dec, unit: fromUnit).converted(to: toUnit) else {
            return nil
        }
        let val = CalcValue.quantity(converted)
        return SolverAnswer(
            prompt: query,
            expression: "\(numStr) \(fromUnit.symbol) → \(toUnit.symbol)",
            verifiedValue: val,
            formattedResult: engine.format(val),
            rpnSteps: [numStr, "UNIT → \(fromUnit.symbol)", "UNIT → \(toUnit.symbol)"],
            explanation: "\(numStr) \(fromUnit.name) equals \(engine.format(val))."
        )
    }

    private static func findUnit(matching token: String) -> UnitDefinition? {
        if let exact = UnitCatalog.unit(symbol: token) { return exact }
        let lower = token.lowercased()
        return UnitCatalog.allUnits.first {
            $0.symbol.lowercased() == lower || $0.name.lowercased() == lower
        }
    }

    /// The model writes superscripts (r²) even when asked for ^; CoralCore parses ^ but not ².
    public static func normalizeModelMath(_ s: String) -> String {
        s.replacing("²", with: "^2")
         .replacing("³", with: "^3")
         .replacing("×", with: "*")
         .replacing("÷", with: "/")
         .trimmed()
    }

    private static func evaluateExpr(_ expr: String, engine: CalculatorEngine) -> CalcValue? {
        AlgebraicEvaluator.evaluateString(
            expr,
            angleMode: engine.angleMode,
            ans: engine.currentValue,
            variables: engine.variables
        )
    }

    /// Drops a comma between a digit and exactly three more digits ("400,000" → "400000").
    private static func stripThousandsSeparators(_ s: String) -> String {
        let chars = Array(s.unicodeScalars)
        func isDigit(_ i: Int) -> Bool { i >= 0 && i < chars.count && ("0"..."9").contains(chars[i]) }
        func isWord(_ i: Int) -> Bool { i < chars.count && (chars[i].properties.isAlphabetic || isDigit(i) || chars[i] == "_") }
        var out = String.UnicodeScalarView()
        for (i, c) in chars.enumerated() {
            if c == ",", isDigit(i - 1), isDigit(i + 1), isDigit(i + 2), isDigit(i + 3), !isWord(i + 4) { continue }
            out.append(c)
        }
        return String(out)
    }

    public enum LoanQuestion: Sendable { case monthlyPayment, totalInterest, totalPaid }

    /// What a loan question asks for. "Interest" usually just names the rate ("at 7% interest",
    /// "interest rate of 7%"), so rate phrases are removed first; any "interest" left is the question.
    public static func loanQuestion(_ query: String) -> LoanQuestion {
        var q = query.lowercased()
        for pattern in [#"\d+(?:\.\d+)?\s*%(?:\s*(?:apr|annual|yearly|fixed|interest|rate)\b)*"#, #"interest\s+rate"#, #"\bapr\b"#] {
            q = q.replacingPattern(pattern, with: " ")
        }
        if q.containsPattern(#"\binterest\b"#) { return .totalInterest }
        if q.containsPattern(#"\btotal\s+(?:paid|payments?|cost|amount|repaid)\b|\b(?:pay|repay)\b.*\bin total\b|\bsum of (?:all )?(?:the )?payments\b"#) { return .totalPaid }
        return .monthlyPayment
    }

    private static func parseLoanQuery(_ query: String) -> (principal: Double, ratePct: Double, years: Double)? {
        let cleaned = stripThousandsSeparators(query)
        func firstMatchValue(_ pattern: String) -> (Double, Range<String.Index>)? {
            guard let match = cleaned.firstPatternMatch(pattern, ignoreCase: true),
                  let numRange = match[1], let val = Double(cleaned[numRange]) else {
                return nil
            }
            return (val, match.range)
        }

        var usedRanges: [Range<String.Index>] = []

        // Rate: number followed by %, percent, or APR
        let rateMatch = firstMatchValue(#"(\d+(?:\.\d+)?)\s*(?:%|percent\b|apr\b)"#)
        if let rm = rateMatch { usedRanges.append(rm.1) }

        // Term: number followed by year(s)/yr(s), or month(s)/mo(s)
        var yearsVal: Double? = nil
        if let ym = firstMatchValue(#"(\d+(?:\.\d+)?)\s*-?\s*(?:years?|yrs?)\b"#) {
            yearsVal = ym.0
            usedRanges.append(ym.1)
        } else if let mm = firstMatchValue(#"(\d+(?:\.\d+)?)\s*-?\s*(?:months?|mos?)\b"#) {
            yearsVal = mm.0 / 12.0
            usedRanges.append(mm.1)
        }

        // Remaining numbers; suffix `k` (thousand) or `m` (million) only when attached: 400k, $1.5m
        var remaining: [Double] = []
        for n in standaloneNumbers(in: cleaned) where !usedRanges.contains(where: { $0.overlaps(n.range) }) {
            remaining.append(n.value)
        }

        guard let ratePct = rateMatch?.0,
              let years = yearsVal,
              let principal = remaining.max(),
              principal > 0, years > 0, ratePct >= 0 else {
            return nil
        }
        return (principal, ratePct, years)
    }

    /// Numbers not inside a word or another number, with an attached k (thousand) or m (million):
    /// 400k, $1.5m. Whole runs only (as the possessive regex it replaces): "1.5x" is no number.
    static func standaloneNumbers(in s: String) -> [(value: Double, range: Range<String.Index>)] {
        let u = s.unicodeScalars
        func isDigit(_ c: Unicode.Scalar) -> Bool { ("0"..."9").contains(c) }
        func isASCIIAlnum(_ c: Unicode.Scalar) -> Bool { isDigit(c) || ("a"..."z").contains(c) || ("A"..."Z").contains(c) }
        var found: [(Double, Range<String.Index>)] = []
        var i = u.startIndex
        while i < u.endIndex {
            guard isDigit(u[i]), i == u.startIndex || !(isDigit(u[u.index(before: i)]) || u[u.index(before: i)] == ".") else {
                i = u.index(after: i); continue
            }
            let start = i
            while i < u.endIndex, isDigit(u[i]) { i = u.index(after: i) }
            if i < u.endIndex, u[i] == ".", u.index(after: i) < u.endIndex, isDigit(u[u.index(after: i)]) {
                i = u.index(after: i)
                while i < u.endIndex, isDigit(u[i]) { i = u.index(after: i) }
            }
            let numberEnd = i
            var scale = 1.0
            if i < u.endIndex, "kKmM".unicodeScalars.contains(u[i]) {
                scale = (u[i] == "m" || u[i] == "M") ? 1_000_000.0 : 1000.0
                i = u.index(after: i)
            }
            if i < u.endIndex, isASCIIAlnum(u[i]) { continue }  // part of a word: not a number
            if let v = Double(String(u[start..<numberEnd])) { found.append((v * scale, start..<i)) }
        }
        return found
    }

    private static func extractNumbers(from s: String) -> [Double] {
        let cleaned = stripThousandsSeparators(s)
        return cleaned.patternMatches(#"-?\d+(?:\.\d+)?"#).compactMap { Double(cleaned[$0.range]) }
    }

    private static func matchPhysicalConstant(in lower: String) -> PhysicalConstant? {
        let mappings: [(keywords: [String], symbol: String)] = [
            (["speed of light"], "c"),
            (["planck"], "h"),
            (["gravitational constant"], "G"),
            (["standard gravity", "earth gravity", "earth's gravity", "gravity"], "g₀"),
            (["boltzmann"], "k_B"),
            (["avogadro"], "N_A"),
            (["elementary charge", "charge of an electron", "electron charge"], "e₀"),
            (["gas constant"], "R"),
            (["electron mass", "mass of an electron"], "m_e"),
            (["proton mass", "mass of a proton"], "m_p")
        ]
        for entry in mappings {
            if entry.keywords.contains(where: { lower.contains($0) }) {
                return UnitCatalog.physicalConstants.first { $0.symbol == entry.symbol }
            }
        }
        return nil
    }

    private static func safeInt(_ d: Double) -> Int? {
        guard d.isFinite && abs(d) < 1e15 else { return nil }
        return Int(d)
    }

    private static func cleanNum(_ d: Double) -> String {
        if d.truncatingRemainder(dividingBy: 1) == 0, let i = safeInt(d) {
            return String(i)
        }
        return String(d)
    }
}

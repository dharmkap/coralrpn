import Foundation
import CoralMath
import CoralEngine
#if canImport(FoundationModels)
import FoundationModels
#endif

struct AIQueryResponse: Identifiable {
    let id = UUID()
    let prompt: String
    let expression: String?
    let verifiedValue: CalcValue?
    let formattedResult: String?
    let rpnSteps: [String]
    let explanation: String
    let usedAppleIntelligence: Bool
}

struct AIGeneratedProgram {
    let name: String
    let parameters: [String]
    let formulaBody: String
    let rpnSteps: [KeystrokeStep]
    let summary: String
    let usedAppleIntelligence: Bool
    /// True for the generic fallback (nothing matched, no usable AI result): not a real answer to the prompt.
    var isStarterTemplate: Bool = false
}

@MainActor
final class CoralAIService {
    static let shared = CoralAIService()

    var isAppleIntelligenceAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            if case .available = SystemLanguageModel.default.availability {
                return true
            }
        }
        #endif
        return false
    }

    // MARK: - 1. Natural-Language Math Solver & RPN Coach

    func solveNaturalLanguage(_ query: String, engine: CalculatorEngine) async -> AIQueryResponse {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return AIQueryResponse(
                prompt: query,
                expression: nil,
                verifiedValue: nil,
                formattedResult: nil,
                rpnSteps: [],
                explanation: "Enter a math question, unit conversion, loan calculation, or RPN question.",
                usedAppleIntelligence: false
            )
        }

        // First try deterministic exact parsing (fast, computed by CoralCore)
        if let local = solveDeterministically(trimmed, engine: engine) {
            return local
        }

        // If Apple Intelligence on-device FoundationModels is available, use it to translate to a Coral expression
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(instructions: """
                You are Coral, an expert scientific RPN calculator assistant.
                Convert the user's question into a concise response with up to 3 lines:
                EXPR: <a valid mathematical expression using +, -, *, /, ^, sin(), cos(), tan(), sqrt(), ln(), log(), gcd(a,b), lcm(a,b), hypot(a,b), fib(n), pi, e, or NONE>
                RPN: <comma-separated RPN keystrokes like 48, ENTER, 18, GCD or NONE>
                EXPLAIN: <1-2 clear sentences explaining the solution>
                """)
                let reply = try await session.respond(to: trimmed).content
                return parseModelResponse(prompt: trimmed, raw: reply, engine: engine)
            } catch {
                // Fall through to helpful fallback below
            }
        }
        #endif

        return AIQueryResponse(
            prompt: trimmed,
            expression: nil,
            verifiedValue: nil,
            formattedResult: nil,
            rpnSteps: [],
            explanation: "Try phrasing as an expression (e.g. \"3*pi/2 + 4/5\"), a unit conversion (\"convert 100 km to mi\"), a loan (\"monthly payment on 400000 at 6.5% for 30 years\"), or a function (\"gcd of 48 and 18\", \"factorial of 7\").",
            usedAppleIntelligence: false
        )
    }

    // MARK: - 2. Natural-Language Formula & Keystroke Macro Generator

    func generateFormulaOrMacro(from description: String) async -> AIGeneratedProgram {
        let lower = description.lowercased()

        // Built-in deterministic templates for common engineering/math/finance requests
        if lower.contains("compound") || lower.contains("interest") {
            return AIGeneratedProgram(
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
                summary: "Computes compound growth A = P·(1 + r)^n. In RPN: enter P, ENTER, r, ENTER, n, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("cylinder") && lower.contains("vol") {
            return AIGeneratedProgram(
                name: "cylVol",
                parameters: ["r", "h"],
                formulaBody: "pi * r^2 * h",
                rpnSteps: [.action(.swapXY), .action(.square), .action(.constant("π")), .action(.multiply), .action(.multiply), .rtn],
                summary: "Cylinder volume V = πr²h. In RPN: enter r, ENTER, h, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("sphere") && lower.contains("vol") {
            return AIGeneratedProgram(
                name: "sphereVol",
                parameters: ["r"],
                formulaBody: "(4/3) * pi * r^3",
                rpnSteps: [.action(.cube), .action(.constant("π")), .action(.multiply), .action(.pushValue(CalcValue(4))), .action(.multiply), .action(.pushValue(CalcValue(3))), .action(.divide), .rtn],
                summary: "Sphere volume V = (4/3)πr³. In RPN: enter radius r, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        let toF = lower.range(of: #"\b(?:c|celsius)\s*(?:to|→|->)\s*(?:f|fahrenheit)\b|\bto\s+(?:f|fahrenheit)\b"#, options: .regularExpression) != nil
        let toC = lower.range(of: #"\b(?:f|fahrenheit)\s*(?:to|→|->)\s*(?:c|celsius)\b|\bto\s+(?:c|celsius)\b"#, options: .regularExpression) != nil
        if toF || (lower.contains("celsius") && !toC) {
            return AIGeneratedProgram(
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
                summary: "Converts Celsius to Fahrenheit: F = C × 9/5 + 32. In RPN: enter °C, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        if toC || lower.contains("fahrenheit") {
            return AIGeneratedProgram(
                name: "f2c",
                parameters: ["F"],
                formulaBody: "(F - 32) * 5 / 9",
                rpnSteps: [.action(.pushValue(CalcValue(32))), .action(.subtract), .action(.pushValue(CalcValue(5))), .action(.multiply), .action(.pushValue(CalcValue(9))), .action(.divide), .rtn],
                summary: "Converts Fahrenheit to Celsius: C = (F − 32) × 5/9. In RPN: enter °F, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("bmi") {
            return AIGeneratedProgram(
                name: "bmi",
                parameters: ["kg", "m"],
                formulaBody: "kg / m^2",
                rpnSteps: [.action(.square), .action(.divide), .rtn],
                summary: "Body Mass Index = kg / m². In RPN: enter kg, ENTER, height in m, then XEQ.",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("kinetic") || lower.range(of: #"\bke\b"#, options: .regularExpression) != nil {
            return AIGeneratedProgram(
                name: "kineticE",
                parameters: ["m", "v"],
                formulaBody: "0.5 * m * v^2",
                rpnSteps: [.action(.square), .action(.multiply), .action(.pushValue(CalcValue(2))), .action(.divide), .rtn],
                summary: "Kinetic energy KE = ½mv². In RPN: enter mass m, ENTER, velocity v, then XEQ.",
                usedAppleIntelligence: false
            )
        }

        var rejectedAIBody: String? = nil

        // On-device Apple Intelligence generation when available
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(instructions: """
                Generate a single mathematical formula for a scientific calculator.
                Reply in exactly 4 lines:
                NAME: <short camelCase identifier>
                PARAMS: <comma-separated parameter names like a, b>
                BODY: <valid math expression using +, -, *, /, ^, sqrt(), sin(), cos(), pi, e>
                SUMMARY: <one concise sentence>
                """)
                let raw = try await session.respond(to: description).content
                var name = "customFn"
                var params = ["x"]
                var body = "x^2"
                var summary = "Generated custom formula."
                for line in raw.components(separatedBy: .newlines) {
                    let t = line.trimmingCharacters(in: .whitespaces)
                    if t.uppercased().hasPrefix("NAME:") {
                        name = String(t.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                    } else if t.uppercased().hasPrefix("PARAMS:") {
                        params = String(t.dropFirst(7)).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    } else if t.uppercased().hasPrefix("BODY:") {
                        body = String(t.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                    } else if t.uppercased().hasPrefix("SUMMARY:") {
                        summary = String(t.dropFirst(8)).trimmingCharacters(in: .whitespaces)
                    }
                }
                let generated = UserFormula(name: name.isEmpty ? "customFn" : name,
                                            parameters: params.isEmpty ? ["x"] : params,
                                            body: body)
                if Self.isEvaluable(generated) {
                    return AIGeneratedProgram(
                        name: generated.name,
                        parameters: generated.parameters,
                        formulaBody: generated.body,
                        rpnSteps: [],
                        summary: summary,
                        usedAppleIntelligence: true
                    )
                }
                rejectedAIBody = body
            } catch {
                // Fall through to default template
            }
        }
        #endif

        let rejectedNote = rejectedAIBody.map { " (Apple Intelligence suggested `\($0)`, which Coral couldn't evaluate.)" } ?? ""
        return AIGeneratedProgram(
            name: "myFormula",
            parameters: ["x", "y"],
            formulaBody: "sqrt(x^2 + y^2)",
            rpnSteps: [],
            summary: "Starter formula template for \"\(description)\". You can edit the parameters and expression before saving.\(rejectedNote)",
            usedAppleIntelligence: false,
            isStarterTemplate: true
        )
    }

    /// True if the formula evaluates without error for at least one of a few sample argument sets.
    /// Several sets so a legitimate domain gap (e.g. 1/(x-2) at x = 2) doesn't reject a valid formula.
    nonisolated static func isEvaluable(_ formula: UserFormula) -> Bool {
        let samples: [CalcValue] = [CalcValue(3), CalcValue(BigDecimal("0.5")!), CalcValue(7)]
        return samples.contains { sample in
            let args = Array(repeating: sample, count: formula.parameters.count)
            return !FormulaScriptEngine.evaluate(formula: formula, arguments: args, angleMode: .rad).isError
        }
    }

    // MARK: - 4. Step-by-Step Result Explainer (History)

    func explainCalculation(record: CalcHistoryRecord) async -> (explanation: String, usedAppleIntelligence: Bool) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            do {
                let session = LanguageModelSession(instructions: """
                Explain the following scientific calculator computation clearly in 2-4 short steps.
                Be accurate, concise, and helpful for an engineering/math student.
                """)
                let prompt = "Mode: \(record.mode.rawValue)\nExpression: \(record.expression)\nResult: \(record.formattedResult)"
                let reply = try await session.respond(to: prompt).content
                return (reply, true)
            } catch {
                // Fallback below
            }
        }
        #endif

        let modeNote = record.mode == .rpn
            ? "Evaluated in **RPN (Reverse Polish Notation)** mode using the stack registers (Y and X)."
            : "Evaluated in **Algebraic** mode respecting standard operator precedence (parentheses → exponents → multiply/divide → add/subtract)."

        var detail = "\(modeNote)\n\n"
        detail += "• **Input:** `\(record.expression)`\n"
        detail += "• **Result:** `\(record.formattedResult)`\n"

        if record.formattedResult.contains("/") {
            detail += "• **Exact Form:** Coral preserved an exact rational/symbolic fraction. Tap `S↔D` (`EXACT / DEC`) on the display to inspect its decimal approximation."
        } else if record.formattedResult.contains("i") || record.formattedResult.contains("∠") {
            detail += "• **Complex Value:** Tap `R↔P` (or `2nd` + `3`) to toggle between rectangular (`a + bi`) and polar (`r ∠ θ`) forms."
        } else {
            detail += "• **Tip:** Tap this entry in History to recall `\(record.formattedResult)` back onto your active register."
        }
        return (detail, false)
    }

    // MARK: - Deterministic Solver Helpers

    private func solveDeterministically(_ query: String, engine: CalculatorEngine) -> AIQueryResponse? {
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
                        let val = CalcValue.real(ExactReal(BigDecimal(pmt)))
                        let fmt = String(format: "%.2f", pmt)
                        let pStr = cleanNum(principal)
                        let nStr = cleanNum(n)
                        let yStr = cleanNum(years)
                        return AIQueryResponse(
                            prompt: query,
                            expression: "TVM PMT(PV=\(pStr), I/Y=\(cleanNum(ratePct))%, N=\(nStr))",
                            verifiedValue: val,
                            formattedResult: "$\(fmt) / mo",
                            rpnSteps: ["FIN", "PV: \(pStr)", "I/Y: \(cleanNum(ratePct))", "N: \(nStr)", "Solve PMT"],
                            explanation: "Monthly payment for a $\(pStr) loan at \(cleanNum(ratePct))% APR over \(yStr) years (\(nStr) monthly periods) is $\(fmt).",
                            usedAppleIntelligence: false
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
                    extra = String(format: " (≈ %.2f km/s or %.2f mi/s)", kms, mis)
                }
                return AIQueryResponse(
                    prompt: query,
                    expression: "(\(cleanNum(p)) / 100) * \(constant.symbol)",
                    verifiedValue: val,
                    formattedResult: formatted,
                    rpnSteps: ["UNIT → \(constant.symbol)", cleanNum(p), "2nd → EE (%)", "×"],
                    explanation: "\(cleanNum(p))% of \(constant.name.lowercased()) (\(constant.symbol)) = \(formatted)\(extra).",
                    usedAppleIntelligence: false
                )
            }
            if nums.count >= 2 {
                let p = nums[0], base = nums[1]
                let expr = "(\(p) / 100) * \(base)"
                if let val = evaluateExpr(expr, engine: engine) {
                    return AIQueryResponse(
                        prompt: query,
                        expression: expr,
                        verifiedValue: val,
                        formattedResult: engine.format(val),
                        rpnSteps: [cleanNum(base), "ENTER", cleanNum(p), "2nd → EE (%)", "×"],
                        explanation: "\(cleanNum(p))% of \(cleanNum(base)) = \(engine.format(val)).",
                        usedAppleIntelligence: false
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
                extra = String(format: " (≈ %.2f mi/s)", mis)
            }
            return AIQueryResponse(
                prompt: query,
                expression: constant.symbol,
                verifiedValue: val,
                formattedResult: formatted,
                rpnSteps: ["UNIT → Constants → \(constant.symbol)"],
                explanation: "\(constant.name) (\(constant.symbol)) = \(formatted)\(extra).",
                usedAppleIntelligence: false
            )
        }

        // 4. Named functions in natural language
        let nums = extractNumbers(from: query)
        if (lower.contains("gcd") || lower.contains("gcm") || lower.contains("greatest common")),
           nums.count >= 2, let a = safeInt(nums[0]), let b = safeInt(nums[1]) {
            let val = MathOperations.gcd(CalcValue(a), CalcValue(b))
            return AIQueryResponse(
                prompt: query,
                expression: "gcd(\(a), \(b))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(a)", "ENTER", "\(b)", "GCD"],
                explanation: "The greatest common divisor of \(a) and \(b) is \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }
        if (lower.contains("lcm") || lower.contains("lcd") || lower.contains("least common")),
           nums.count >= 2, let a = safeInt(nums[0]), let b = safeInt(nums[1]) {
            let val = MathOperations.lcm(CalcValue(a), CalcValue(b))
            return AIQueryResponse(
                prompt: query,
                expression: "lcm(\(a), \(b))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(a)", "ENTER", "\(b)", "2nd → GCD (LCM)"],
                explanation: "The least common multiple (LCD) of \(a) and \(b) is \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }
        if (lower.contains("hypot") || lower.contains("pythag")), nums.count >= 2 {
            let val = MathOperations.hypot(.real(ExactReal(BigDecimal(nums[0]))), .real(ExactReal(BigDecimal(nums[1]))))
            return AIQueryResponse(
                prompt: query,
                expression: "hypot(\(cleanNum(nums[0])), \(cleanNum(nums[1])))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: [cleanNum(nums[0]), "ENTER", cleanNum(nums[1]), "HYP"],
                explanation: "Hypotenuse √(\(cleanNum(nums[0]))² + \(cleanNum(nums[1]))²) = \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("factorial"), let raw = nums.first, let n = safeInt(raw) {
            let val = MathOperations.factorial(CalcValue(n))
            return AIQueryResponse(
                prompt: query,
                expression: "\(n)!",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "2nd → 1/x (x!)"],
                explanation: "\(n)! = \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }
        if lower.contains("fib"), let raw = nums.first, let n = safeInt(raw) {
            let val = MathOperations.fibonacci(CalcValue(n))
            return AIQueryResponse(
                prompt: query,
                expression: "fib(\(n))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "FIB"],
                explanation: "The \(n)-th Fibonacci number is \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }
        if (lower.contains("choose") || lower.contains("combination")),
           nums.count >= 2, let n = safeInt(nums[0]), let k = safeInt(nums[1]) {
            let val = MathOperations.combinations(CalcValue(n), CalcValue(k))
            return AIQueryResponse(
                prompt: query,
                expression: "nCr(\(n), \(k))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: ["\(n)", "ENTER", "\(k)", "2nd → 5 (nCr)"],
                explanation: "\(n) choose \(k) = \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }

        if lower.contains("next prime") || lower.contains("prime after") || lower.contains("prime >="), let n = nums.first {
            let val = MathOperations.nextPrime(.real(ExactReal(BigDecimal(n))))
            return AIQueryResponse(
                prompt: query,
                expression: "nextp(\(cleanNum(n)))",
                verifiedValue: val,
                formattedResult: engine.format(val),
                rpnSteps: [cleanNum(n), "2nd → FIB (P≥x)"],
                explanation: "The smallest prime number ≥ \(cleanNum(n)) is \(engine.format(val)).",
                usedAppleIntelligence: false
            )
        }

        // 5. Natural-language math phrase translation + direct CoralCore AlgebraicEngine evaluation
        let translated = translateEnglishMath(query)
        if !translated.expr.isEmpty,
           let val = evaluateExpr(translated.expr, engine: engine),
           !isCalcError(val) {
            let fmt = engine.format(val)
            let steps = translated.rpnSteps.isEmpty ? ["ALG: \(translated.expr)", "="] : translated.rpnSteps
            return AIQueryResponse(
                prompt: query,
                expression: translated.expr,
                verifiedValue: val,
                formattedResult: fmt,
                rpnSteps: steps,
                explanation: translated.note ?? "Evaluated `\(translated.expr)` = `\(fmt)` using Coral's exact math engine.",
                usedAppleIntelligence: false
            )
        }

        return nil
    }

    private func isCalcError(_ val: CalcValue) -> Bool {
        if case .error = val { return true }
        return false
    }

    /// Translates common English math phrasings (e.g. "What is the sqrt of -1?", "2 to the power of 10",
    /// "sine of 30", "5 times 6 plus 2") into clean `CoralCore` expressions and RPN keystroke hints.
    private func translateEnglishMath(_ raw: String) -> (expr: String, rpnSteps: [String], note: String?) {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)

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
        s = s.replacingOccurrences(of: "?", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Normalize natural-language function & operator phrases
        let replacements: [(String, String)] = [
            ("square root of ", "sqrt("),
            ("sqrt of ", "sqrt("),
            ("cube root of ", "cbrt("),
            ("cbrt of ", "cbrt("),
            ("natural log of ", "ln("),
            ("ln of ", "ln("),
            ("log base 2 of ", "log2("),
            ("log2 of ", "log2("),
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

        var matchedFn: String? = nil
        for (phrase, repl) in replacements {
            if let range = s.range(of: phrase, options: .caseInsensitive) {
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
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)

        // Build helpful RPN keystroke hints for single-argument unary phrases like sqrt(-1)
        var rpnSteps: [String] = []
        var note: String? = nil
        if let fn = matchedFn, let openIdx = s.firstIndex(of: "("), let closeIdx = s.lastIndex(of: ")") {
            let arg = String(s[s.index(after: openIdx)..<closeIdx]).trimmingCharacters(in: .whitespaces)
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
                case "log2": return "2nd → 9 (log₂)"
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

        return (s, rpnSteps, note)
    }

    private func tryUnitConversion(_ query: String, engine: CalculatorEngine) -> AIQueryResponse? {
        let pattern = #"(-?\d+(?:\.\d+)?)\s*([a-zA-Z°/²³]+)\s+(?:to|in|into|->)\s+([a-zA-Z°/²³]+)"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: query, range: NSRange(query.startIndex..., in: query)),
              let r1 = Range(match.range(at: 1), in: query),
              let r2 = Range(match.range(at: 2), in: query),
              let r3 = Range(match.range(at: 3), in: query) else {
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
        return AIQueryResponse(
            prompt: query,
            expression: "\(numStr) \(fromUnit.symbol) → \(toUnit.symbol)",
            verifiedValue: val,
            formattedResult: engine.format(val),
            rpnSteps: [numStr, "UNIT → \(fromUnit.symbol)", "UNIT → \(toUnit.symbol)"],
            explanation: "\(numStr) \(fromUnit.name) equals \(engine.format(val)).",
            usedAppleIntelligence: false
        )
    }

    private func findUnit(matching token: String) -> UnitDefinition? {
        if let exact = UnitCatalog.unit(symbol: token) { return exact }
        let lower = token.lowercased()
        return UnitCatalog.allUnits.first {
            $0.symbol.lowercased() == lower || $0.name.lowercased() == lower
        }
    }

    private func parseModelResponse(prompt: String, raw: String, engine: CalculatorEngine) -> AIQueryResponse {
        var expr: String? = nil
        var rpn: [String] = []
        var explain = raw

        for line in raw.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.uppercased().hasPrefix("EXPR:") {
                let candidate = String(t.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                if candidate.uppercased() != "NONE", !candidate.isEmpty { expr = candidate }
            } else if t.uppercased().hasPrefix("RPN:") {
                let candidate = String(t.dropFirst(4)).trimmingCharacters(in: .whitespaces)
                if candidate.uppercased() != "NONE" {
                    rpn = candidate.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                }
            } else if t.uppercased().hasPrefix("EXPLAIN:") {
                explain = String(t.dropFirst(8)).trimmingCharacters(in: .whitespaces)
            }
        }

        var verified: CalcValue? = nil
        var formatted: String? = nil
        if let expr, let val = evaluateExpr(expr, engine: engine), !isCalcError(val) {
            verified = val
            formatted = engine.format(val)
        }

        return AIQueryResponse(
            prompt: prompt,
            expression: expr,
            verifiedValue: verified,
            formattedResult: formatted,
            rpnSteps: rpn,
            explanation: explain,
            usedAppleIntelligence: true
        )
    }

    private func evaluateExpr(_ expr: String, engine: CalculatorEngine) -> CalcValue? {
        AlgebraicEvaluator.evaluateString(
            expr,
            angleMode: engine.angleMode,
            ans: engine.currentValue,
            variables: engine.variables
        )
    }

    private func stripThousandsSeparators(_ s: String) -> String {
        s.replacingOccurrences(of: #"(?<=\d),(?=\d{3}\b)"#, with: "", options: .regularExpression)
    }

    private func parseLoanQuery(_ query: String) -> (principal: Double, ratePct: Double, years: Double)? {
        let cleaned = stripThousandsSeparators(query)
        let nsRange = NSRange(cleaned.startIndex..., in: cleaned)

        func firstMatchValue(_ pattern: String) -> (Double, NSRange)? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: cleaned, range: nsRange),
                  match.numberOfRanges >= 2,
                  let numRange = Range(match.range(at: 1), in: cleaned),
                  let val = Double(cleaned[numRange]) else {
                return nil
            }
            return (val, match.range)
        }

        var usedRanges: [NSRange] = []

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
        guard let numRegex = try? NSRegularExpression(pattern: #"(?<![\d.])(\d++(?:\.\d++)?+)([km])?+(?![a-zA-Z\d])"#, options: [.caseInsensitive]) else {
            return nil
        }
        var remaining: [Double] = []
        for m in numRegex.matches(in: cleaned, range: nsRange) {
            let overlaps = usedRanges.contains { NSIntersectionRange($0, m.range).length > 0 }
            if overlaps { continue }
            guard let nr = Range(m.range(at: 1), in: cleaned), var v = Double(cleaned[nr]) else { continue }
            if let sr = Range(m.range(at: 2), in: cleaned) {
                v *= cleaned[sr].lowercased() == "m" ? 1_000_000.0 : 1000.0
            }
            remaining.append(v)
        }

        guard let ratePct = rateMatch?.0,
              let years = yearsVal,
              let principal = remaining.max(),
              principal > 0, years > 0, ratePct >= 0 else {
            return nil
        }
        return (principal, ratePct, years)
    }

    private func extractNumbers(from s: String) -> [Double] {
        let cleaned = stripThousandsSeparators(s)
        guard let regex = try? NSRegularExpression(pattern: #"-?\d+(?:\.\d+)?"#) else { return [] }
        return regex.matches(in: cleaned, range: NSRange(cleaned.startIndex..., in: cleaned)).compactMap {
            Range($0.range, in: cleaned).flatMap { Double(cleaned[$0]) }
        }
    }

    private func matchPhysicalConstant(in lower: String) -> PhysicalConstant? {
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

    private func safeInt(_ d: Double) -> Int? {
        guard d.isFinite && abs(d) < 1e15 else { return nil }
        return Int(d)
    }

    private func cleanNum(_ d: Double) -> String {
        if d.truncatingRemainder(dividingBy: 1) == 0, let i = safeInt(d) {
            return String(i)
        }
        return String(d)
    }
}

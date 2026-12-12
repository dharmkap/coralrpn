import CoralBridgeCore
import Foundation

/// One case: start a fresh session in `mode`/`angle`, apply `actions` (CalcAction JSON),
/// and the display state must equal `expected` byte for byte.
public struct GoldenVector: Codable, Equatable {
    public let name: String
    public let mode: String
    public let angle: String
    public let actions: [String]
    public let expected: String
}

public enum GoldenVectors {
    /// Runs every case through the Swift engine.
    public static func generate() -> [GoldenVector] {
        cases().map { c in
            var s = BridgeSession()
            _ = s.setInputMode(c.mode)
            _ = s.setAngleMode(c.angle)
            var reply = s.stateJSON
            for a in c.actions { reply = s.performJSON(a) }
            return GoldenVector(name: c.name, mode: c.mode, angle: c.angle, actions: c.actions, expected: reply)
        }
    }

    /// The file as committed in shared/golden/vectors.json.
    public static func fileContents() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = (try? encoder.encode(generate())) ?? Data()
        return String(decoding: data, as: UTF8.self) + "\n"
    }

    // MARK: - Cases

    private struct Case { let name, mode, angle: String; let actions: [String] }

    private static func op(_ name: String) -> String { #"{"\#(name)":{}}"# }
    private static func arg(_ name: String, _ value: String) -> String { #"{"\#(name)":{"_0":"\#(value)"}}"# }

    /// Keys for typing a number: digits, ".", EE; a leading "-" is ± at the end,
    /// a "-" after E is ± typed while entering the exponent.
    private static func number(_ text: String) -> [String] {
        let negative = text.hasPrefix("-")
        var keys: [String] = []
        for ch in text.dropFirst(negative ? 1 : 0) {
            switch ch {
            case "E": keys.append(op("exponent"))
            case "-": keys.append(op("toggleSign"))
            default: keys.append(arg("digit", String(ch)))
            }
        }
        return negative ? keys + [op("toggleSign")] : keys
    }

    static let unary = ["square", "cube", "sqrt", "cbrt", "reciprocal", "abs", "factorial", "percent",
                        "sin", "cos", "tan", "asin", "acos", "atan", "sinh", "cosh", "tanh",
                        "asinh", "acosh", "atanh", "ln", "log10", "log2", "exp", "pow10", "pow2",
                        "fibonacci", "nextPrime", "floor", "ceil", "fracPart", "intPart", "round",
                        "conjugate", "realPart", "imagPart", "argument", "bitwiseNot"]
    static let trig: Set = ["sin", "cos", "tan", "asin", "acos", "atan"]
    static let binary = ["add", "subtract", "multiply", "divide", "power", "nthRoot", "modulo", "nCr", "nPr",
                         "gcd", "lcm", "hypot", "percentChange", "logBase",
                         "bitwiseAnd", "bitwiseOr", "bitwiseXor", "shiftLeft", "shiftRight"]
    static let unaryInputs = ["2", "0.5", "-3", "0", "45", "1E3"]
    static let binaryInputs = [("7", "3"), ("2", "0.5"), ("-4", "6"), ("5", "0"), ("12", "18"), ("3", "81")]

    /// Phrasings from CoralCore's NaturalLanguageSolverTests, plus degree-mode trig.
    static let aiPrompts = [
        "What is the sqrt of -1?", "What is the square root of 144?", "3*pi/2 + 4/5", "15% of 240",
        "GCD of 48 and 18", "LCM of 12 and 18", "factorial of 7", "fibonacci of 10", "Convert 100 km to mi",
        "log base 3 of 81", "What is the log base 3 of 81?", "log of 81 to base 3", "log3 81", "log₃ 81", "log_3(81)",
        "log base 8 of 2", "log base 1.5 of 2.25", "log of 100", "Hypotenuse of 5 and 12", "sin(30)",
        "What are the interest payments on a 30 year loan of $550000 at 7%", "total paid on a 400000 loan at 6% for 30 years",
        "payment on 400000 at 6% interest for 30 years", "30-year mortgage of 400000 at 6.5%", "loan of 1.5m at 6% for 30 years",
        "Monthly payment on 400000 at 6.5% for 30 years", "tell me a joke",
    ]

    private static func cases() -> [Case] {
        var out: [Case] = []
        // Every unary key in RPN, trig keys in each angle mode.
        for f in unary {
            for angle in trig.contains(f) ? ["DEG", "RAD", "GRAD"] : ["DEG"] {
                for x in unaryInputs {
                    out.append(Case(name: "rpn \(x) \(f) \(angle)", mode: "RPN", angle: angle, actions: number(x) + [op(f)]))
                }
            }
        }
        // Every binary key in RPN: y ENTER x op.
        for f in binary {
            for (y, x) in binaryInputs {
                out.append(Case(name: "rpn \(y) \(x) \(f)", mode: "RPN", angle: "DEG",
                                actions: number(y) + [op("enter")] + number(x) + [op(f)]))
            }
        }
        // Algebraic: function key, argument, close, =.
        for f in unary {
            out.append(Case(name: "alg \(f)(2)", mode: "ALG", angle: "DEG", actions: [op(f)] + number("2") + [op("rightParen"), op("evaluate")]))
        }
        for f in binary {
            out.append(Case(name: "alg 12 \(f) 18", mode: "ALG", angle: "DEG", actions: number("12") + [op(f)] + number("18") + [op("evaluate")]))
        }
        // Stack and editing keys.
        let three = number("1") + [op("enter")] + number("2") + [op("enter")] + number("3")
        for f in ["swapXY", "rollDown", "rollUp", "drop", "lastX", "clearEntry", "clearAll", "backspace", "enter", "toggleSign"] {
            out.append(Case(name: "rpn stack \(f)", mode: "RPN", angle: "DEG", actions: three + [op(f)]))
        }
        out.append(Case(name: "rpn S↔D", mode: "RPN", angle: "DEG", actions: number("2") + [op("sqrt"), op("toggleExactDecimal")]))
        out.append(Case(name: "rpn lastX after add", mode: "RPN", angle: "DEG", actions: three + [op("add"), op("lastX")]))
        out.append(Case(name: "rpn typing in progress", mode: "RPN", angle: "DEG", actions: number("12.5E-3")))
        // Constants and variables.
        for c in ["π", "e", "φ", "i"] {
            out.append(Case(name: "rpn constant \(c)", mode: "RPN", angle: "DEG", actions: [arg("constant", c)]))
        }
        out.append(Case(name: "rpn store and recall", mode: "RPN", angle: "DEG",
                        actions: number("7") + [arg("storeVariable", "A"), op("clearAll"), arg("recallVariable", "A")] + number("2") + [op("multiply")]))
        // Algebraic expressions: precedence, parentheses, cursor edits, exact results.
        let algebraic: [(String, [String])] = [
            ("1÷3+2÷3", number("1") + [op("divide")] + number("3") + [op("add")] + number("2") + [op("divide")] + number("3") + [op("evaluate")]),
            ("2×(3+4)", number("2") + [op("multiply"), op("leftParen")] + number("3") + [op("add")] + number("4") + [op("rightParen"), op("evaluate")]),
            ("sin(45)²", [op("sin")] + number("45") + [op("rightParen"), op("square"), op("evaluate")]),
            ("cursor edit", number("12") + [op("cursorLeft"), op("backspace")] + number("9") + [op("evaluate")]),
            ("live preview", number("1") + [op("divide")] + number("7")),
            ("divide by zero", number("1") + [op("divide")] + number("0") + [op("evaluate")]),
        ]
        for (name, actions) in algebraic {
            out.append(Case(name: "alg \(name)", mode: "ALG", angle: "DEG", actions: actions))
        }
        // Coral AI phrasings: the verified answer pushed onto the stack.
        for prompt in aiPrompts {
            let json = String(decoding: try! JSONEncoder().encode(["pushAnswer": ["prompt": prompt]]), as: UTF8.self)
            out.append(Case(name: "ai \(prompt)", mode: "RPN", angle: "DEG", actions: [json]))
        }
        return out
    }
}

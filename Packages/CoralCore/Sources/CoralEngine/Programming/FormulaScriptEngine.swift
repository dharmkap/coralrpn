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

/// Named user formula or lightweight multi-line script.
/// Supports single expressions (e.g. `sqrt(a^2 + b^2)`) or scripts with:
/// `let x = expr`, `if cond` / `else` / `end`, `while cond` / `end`, `return expr`.
public struct UserFormula: Sendable, Hashable, Codable, Identifiable {
    public let id: UUID
    public var name: String
    public var parameters: [String]
    public var body: String
    public var updatedAt: Date

    public init(id: UUID = UUID(), name: String, parameters: [String], body: String, updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.parameters = parameters
        self.body = body
        self.updatedAt = updatedAt
    }

    public var signature: String {
        "\(name)(\(parameters.joined(separator: ", ")))"
    }
}

/// Evaluates `UserFormula` definitions (single-line expressions and structured scripts).
public enum FormulaScriptEngine {
    private static let maxSteps = 2_000

    public static func evaluate(
        formula: UserFormula,
        arguments: [CalcValue],
        angleMode: AngleMode,
        globalVariables: [String: CalcValue] = [:],
        allFormulas: [UserFormula] = [],
        depth: Int = 0
    ) -> CalcValue {
        guard depth < 32 else {
            return .error(.domainError("Max recursion depth exceeded"))
        }
        guard arguments.count == formula.parameters.count else {
            return .error(.syntaxError("\(formula.name) expects \(formula.parameters.count) arg(s)"))
        }

        var env = globalVariables
        for (param, arg) in zip(formula.parameters, arguments) {
            env[param] = arg
        }

        let lines = formula.body
            .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .map { $0.trimmed(newlines: false) }
            .filter { !$0.isEmpty && !$0.hasPrefix("//") }

        guard !lines.isEmpty else { return .zero }

        // Fast path: single-line expression without control keywords
        if lines.count == 1 && !lines[0].hasPrefix("let ") && !lines[0].hasPrefix("return ") && !lines[0].hasPrefix("if ") && !lines[0].hasPrefix("while ") {
            return evalExpr(lines[0], env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
        }

        var pc = 0
        var steps = 0
        var lastVal: CalcValue = .zero

        while pc < lines.count {
            steps += 1
            if steps > maxSteps {
                return .error(.domainError("Script step limit exceeded"))
            }
            let line = lines[pc]

            if line.hasPrefix("return ") {
                let expr = String(line.dropFirst(7))
                return evalExpr(expr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
            } else if line.hasPrefix("let ") {
                let rest = String(line.dropFirst(4))
                guard let eqIdx = rest.firstIndex(of: "=") else {
                    return .error(.syntaxError("Expected '=' in let statement"))
                }
                let varName = String(rest[..<eqIdx]).trimmed(newlines: false)
                let expr = String(rest[rest.index(after: eqIdx)...]).trimmed(newlines: false)
                let val = evalExpr(expr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
                if val.isError { return val }
                env[varName] = val
                lastVal = val
                pc += 1
            } else if line.hasPrefix("if ") {
                let condStr = String(line.dropFirst(3))
                let cond = evalCondition(condStr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
                if cond {
                    pc += 1
                } else {
                    pc = findMatchingElseOrEnd(lines: lines, from: pc) + 1
                }
            } else if line == "else" {
                pc = findMatchingEnd(lines: lines, from: pc) + 1
            } else if line.hasPrefix("while ") {
                let condStr = String(line.dropFirst(6))
                let cond = evalCondition(condStr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
                if cond {
                    pc += 1
                } else {
                    pc = findMatchingEnd(lines: lines, from: pc) + 1
                }
            } else if line == "end" {
                // Check if this closes a while loop
                if let whileStart = findEnclosingWhile(lines: lines, endIndex: pc) {
                    pc = whileStart
                } else {
                    pc += 1
                }
            } else {
                // Assignment `x = expr` or bare expression
                if let eqIdx = line.firstIndex(of: "="),
                   !(eqIdx > line.startIndex && ["<", ">", "!", "="].contains(line[line.index(before: eqIdx)])),
                   !(line.index(after: eqIdx) < line.endIndex && line[line.index(after: eqIdx)] == "=") {
                    let varName = String(line[..<eqIdx]).trimmed(newlines: false)
                    let expr = String(line[line.index(after: eqIdx)...]).trimmed(newlines: false)
                    let val = evalExpr(expr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
                    if val.isError { return val }
                    env[varName] = val
                    lastVal = val
                } else {
                    lastVal = evalExpr(line, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
                    if lastVal.isError { return lastVal }
                }
                pc += 1
            }
        }
        return lastVal
    }

    private static func evalExpr(
        _ expr: String,
        env: [String: CalcValue],
        angleMode: AngleMode,
        allFormulas: [UserFormula],
        depth: Int
    ) -> CalcValue {
        AlgebraicEvaluator.evaluateString(
            expr,
            angleMode: angleMode,
            variables: env,
            userFunction: { name, args in
                guard let target = allFormulas.first(where: { $0.name == name }) else { return nil }
                return evaluate(
                    formula: target,
                    arguments: args,
                    angleMode: angleMode,
                    globalVariables: env,
                    allFormulas: allFormulas,
                    depth: depth + 1
                )
            }
        )
    }

    private static func evalCondition(
        _ cond: String,
        env: [String: CalcValue],
        angleMode: AngleMode,
        allFormulas: [UserFormula],
        depth: Int
    ) -> Bool {
        let ops = ["<=", ">=", "==", "!=", "<", ">"]
        for op in ops {
            if let range = cond.firstRange(of: op) {
                let lhsStr = String(cond[..<range.lowerBound])
                let rhsStr = String(cond[range.upperBound...])
                guard let a = evalExpr(lhsStr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth).decimalValue,
                      let b = evalExpr(rhsStr, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth).decimalValue else {
                    return false
                }
                switch op {
                case "<=": return a <= b
                case ">=": return a >= b
                case "==": return a == b
                case "!=": return a != b
                case "<": return a < b
                case ">": return a > b
                default: return false
                }
            }
        }
        let val = evalExpr(cond, env: env, angleMode: angleMode, allFormulas: allFormulas, depth: depth)
        return (val.decimalValue ?? .zero) != .zero
    }

    private static func findMatchingElseOrEnd(lines: [String], from start: Int) -> Int {
        var depth = 0
        for i in (start + 1)..<lines.count {
            let l = lines[i]
            if l.hasPrefix("if ") || l.hasPrefix("while ") { depth += 1 }
            else if l == "else" && depth == 0 { return i }
            else if l == "end" {
                if depth == 0 { return i }
                depth -= 1
            }
        }
        return lines.count - 1
    }

    private static func findMatchingEnd(lines: [String], from start: Int) -> Int {
        var depth = 0
        for i in (start + 1)..<lines.count {
            let l = lines[i]
            if l.hasPrefix("if ") || l.hasPrefix("while ") { depth += 1 }
            else if l == "end" {
                if depth == 0 { return i }
                depth -= 1
            }
        }
        return lines.count - 1
    }

    private static func findEnclosingWhile(lines: [String], endIndex: Int) -> Int? {
        var depth = 0
        for i in stride(from: endIndex - 1, through: 0, by: -1) {
            let l = lines[i]
            if l == "end" { depth += 1 }
            else if l.hasPrefix("if ") {
                if depth == 0 { return nil }
                depth -= 1
            } else if l.hasPrefix("while ") {
                if depth == 0 { return i }
                depth -= 1
            }
        }
        return nil
    }
}

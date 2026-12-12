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

/// Classic RPN keystroke program step.
public enum KeystrokeStep: Sendable, Hashable, Codable, CustomStringConvertible {
    case label(String)           // LBL "NAME"
    case goto(String)            // GTO "NAME"
    case xeq(String)             // XEQ "NAME"
    case rtn                     // RTN
    case skipIfXZero             // x=0? (executes next step if true, skips if false)
    case skipIfXGreaterThanY     // x>y?
    case skipIfXLessThanY        // x<y?
    case action(CalcAction)      // Any calculator keystroke

    public var description: String {
        switch self {
        case .label(let s): return "LBL \"\(s)\""
        case .goto(let s): return "GTO \"\(s)\""
        case .xeq(let s): return "XEQ \"\(s)\""
        case .rtn: return "RTN"
        case .skipIfXZero: return "x=0?"
        case .skipIfXGreaterThanY: return "x>y?"
        case .skipIfXLessThanY: return "x<y?"
        case .action(let a): return Self.describeAction(a)
        }
    }

    private static func describeAction(_ a: CalcAction) -> String {
        switch a {
        case .digit(let d): return d
        case .enter: return "ENTER"
        case .add: return "+"
        case .subtract: return "−"
        case .multiply: return "×"
        case .divide: return "÷"
        case .square: return "x²"
        case .sqrt: return "√x"
        case .power: return "yˣ"
        case .swapXY: return "x↔y"
        case .rollDown: return "R↓"
        case .rollUp: return "R↑"
        case .drop: return "DROP"
        case .lastX: return "LASTx"
        case .constant(let c): return c
        case .storeVariable(let v): return "STO \(v)"
        case .recallVariable(let v): return "RCL \(v)"
        case .pushValue(let v): return v.description
        default: return String(describing: a)
        }
    }
}

public struct KeystrokeProgram: Sendable, Hashable, Codable, Identifiable {
    /// Version of the step format (`KeystrokeStep` / `CalcAction`). Bump it whenever a case is added,
    /// renamed or changes meaning, so an older Coral (iOS or Android) reports "made by a newer version"
    /// instead of failing to read the program.
    public static let currentStepsVersion = 1

    public let id: UUID
    public var name: String
    public var steps: [KeystrokeStep]
    public var updatedAt: Date
    public var stepsVersion: Int

    public init(id: UUID = UUID(), name: String, steps: [KeystrokeStep], updatedAt: Date = Date(),
                stepsVersion: Int = KeystrokeProgram.currentStepsVersion) {
        self.id = id
        self.name = name
        self.steps = steps
        self.updatedAt = updatedAt
        self.stepsVersion = stepsVersion
    }

    private enum CodingKeys: String, CodingKey { case id, name, steps, updatedAt, stepsVersion }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        steps = try c.decode([KeystrokeStep].self, forKey: .steps)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        // Programs written before versioning (Coral 1.0.0) carry no version: they are version 1.
        stepsVersion = try c.decodeIfPresent(Int.self, forKey: .stepsVersion) ?? 1
    }
}

/// Runs classic RPN keystroke programs (full run or single-step `SST`) against a `CalculatorEngine`.
public struct KeystrokeRunner: Sendable {
    public private(set) var pc: Int = 0
    public private(set) var callStack: [Int] = []
    public private(set) var isFinished: Bool = false

    public init() {}

    public mutating func reset(toLabel label: String? = nil, in program: KeystrokeProgram) {
        callStack = []
        isFinished = false
        if let label, let idx = program.steps.firstIndex(of: .label(label)) {
            pc = idx
        } else {
            pc = 0
        }
    }

    /// Executes a single step (`SST`) of the keystroke program.
    public mutating func step(program: KeystrokeProgram, engine: inout CalculatorEngine) {
        guard !isFinished, pc >= 0, pc < program.steps.count else {
            isFinished = true
            return
        }
        let prevMode = engine.inputMode
        if prevMode != .rpn { engine.switchMode(to: .rpn) }

        let currentStep = program.steps[pc]
        switch currentStep {
        case .label:
            pc += 1
        case .goto(let target):
            if let idx = program.steps.firstIndex(of: .label(target)) {
                pc = idx + 1
            } else {
                isFinished = true
            }
        case .xeq(let target):
            if let idx = program.steps.firstIndex(of: .label(target)) {
                callStack.append(pc + 1)
                pc = idx + 1
            } else {
                isFinished = true
            }
        case .rtn:
            if let ret = callStack.popLast() {
                pc = ret
            } else {
                isFinished = true
            }
        case .skipIfXZero:
            let cond = (engine.rpn.x.decimalValue ?? .one).isZero
            pc += cond ? 1 : 2 // Classic RPN rule: DO if true, SKIP next step if false
        case .skipIfXGreaterThanY:
            let x = engine.rpn.x.decimalValue ?? .zero
            let y = engine.rpn.y.decimalValue ?? .zero
            pc += (x > y) ? 1 : 2
        case .skipIfXLessThanY:
            let x = engine.rpn.x.decimalValue ?? .zero
            let y = engine.rpn.y.decimalValue ?? .zero
            pc += (x < y) ? 1 : 2
        case .action(let action):
            engine.perform(action)
            pc += 1
        }

        if pc >= program.steps.count {
            isFinished = true
        }
    }

    /// Runs the program to completion (up to `maxSteps` to prevent infinite loops).
    public static func run(
        program: KeystrokeProgram,
        fromLabel label: String? = nil,
        engine: inout CalculatorEngine,
        maxSteps: Int = 5_000
    ) {
        var runner = KeystrokeRunner()
        runner.reset(toLabel: label, in: program)
        var count = 0
        while !runner.isFinished && count < maxSteps {
            runner.step(program: program, engine: &engine)
            count += 1
        }
    }
}

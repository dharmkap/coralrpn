import CoralEngine
import CoralMath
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

/// Everything the Android app keeps between launches, saved as one JSON file.
/// Uses the engine's own Codable types, so values round-trip exactly.
public struct EngineSnapshot: Codable, Equatable {
    public static let currentVersion = 1
    public var version = currentVersion

    // Settings
    public var inputMode: InputMode
    public var angleMode: AngleMode
    public var displayFormat: DisplayFormat
    public var preferExact: Bool
    public var useThousandsSeparator: Bool
    public var useSIPrefixes: Bool
    public var stackMode: RPNStackMode
    public var numberBase: NumberBase
    public var wordSize: WordSize
    public var isSignedBaseN: Bool

    // Calculator state
    public var stack: [CalcValue]       // X first
    public var lastX: CalcValue
    public var ans: CalcValue
    public var lastExpression: String

    // User data
    public var variables: [String: CalcValue]
    public var formulas: [UserFormula]
    public var programs: [KeystrokeProgram]
    public var history: [CalcHistoryRecord]

    public init(_ e: CalculatorEngine) {
        inputMode = e.inputMode
        angleMode = e.angleMode
        displayFormat = e.displayFormat
        preferExact = e.preferExact
        useThousandsSeparator = e.useThousandsSeparator
        useSIPrefixes = e.useSIPrefixes
        stackMode = e.rpn.mode
        numberBase = e.numberBase
        wordSize = e.wordSize
        isSignedBaseN = e.isSignedBaseN
        stack = e.rpn.levels
        lastX = e.rpn.lastX
        ans = e.algebraic.ans
        lastExpression = e.algebraic.lastExpression
        variables = e.variables
        formulas = e.userFormulas
        programs = e.keystrokePrograms
        history = e.recentHistory
    }

    /// A fresh engine holding this snapshot. Typing in progress is not saved: it starts empty.
    public var engine: CalculatorEngine {
        var e = CalculatorEngine(inputMode: inputMode, stackMode: stackMode, angleMode: angleMode)
        e.displayFormat = displayFormat
        e.preferExact = preferExact
        e.useThousandsSeparator = useThousandsSeparator
        e.useSIPrefixes = useSIPrefixes
        e.rpn = RPNEngine(mode: stackMode, levels: stack, lastX: lastX)
        e.algebraic = AlgebraicEngine(ans: ans, lastExpression: lastExpression)
        e.numberBase = numberBase
        e.wordSize = wordSize
        e.isSignedBaseN = isSignedBaseN
        e.variables = variables
        e.userFormulas = formulas
        e.keystrokePrograms = programs
        e.recentHistory = history
        return e
    }
}

extension BridgeSession {
    public var snapshotJSON: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys  // stable output, so an unchanged state writes the same file
        let data = (try? encoder.encode(EngineSnapshot(engine))) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    /// Replaces the engine with a saved snapshot. Returns false, changing nothing,
    /// for a file that doesn't decode or comes from a newer app version.
    public mutating func restore(snapshotJSON json: String) -> Bool {
        guard let snap = try? JSONDecoder().decode(EngineSnapshot.self, from: Data(json.utf8)),
              snap.version <= EngineSnapshot.currentVersion else { return false }
        self = BridgeSession(engine: snap.engine)
        return true
    }
}

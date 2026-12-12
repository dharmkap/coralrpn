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

/// Stack capacity/behavior mode for RPN.
public enum RPNStackMode: String, Sendable, Hashable, Codable, CaseIterable {
    case classic4 = "Classic 4-Level"
    case unlimited = "Unlimited Stack"
}

/// Classic RPN stack engine supporting both 4-level (X, Y, Z, T with T-replication)
/// and unlimited scrollable stack modes.
public struct RPNEngine: Sendable {
    public var mode: RPNStackMode {
        didSet { normalizeForMode() }
    }

    /// Stack items from bottom (index 0 = X) upward (index 1 = Y, index 2 = Z, index 3 = T, ...).
    public private(set) var levels: [CalcValue]
    public private(set) var lastX: CalcValue = .zero

    /// Active numeric entry buffer (nil when not mid-typing a number).
    public private(set) var entryBuffer: String? = nil

    /// Active integer entry base (DEC = standard decimal/exact, HEX/OCT/BIN = programmer Base-N).
    public var numberBase: NumberBase = .dec

    /// Active Base-N programmer word width and signedness.
    public var wordSize: WordSize = .bits64
    public var isSignedBaseN: Bool = true

    /// Classic RPN stack-lift flag. When true, starting a new number or constant lifts the stack first.
    public private(set) var stackLiftEnabled: Bool = true

    public init(mode: RPNStackMode = .classic4) {
        self.mode = mode
        self.levels = mode == .classic4 ? [.zero, .zero, .zero, .zero] : []
    }

    /// Restores a saved stack (levels from X upward), e.g. after the app restarts.
    public init(mode: RPNStackMode, levels: [CalcValue], lastX: CalcValue) {
        self.mode = mode
        self.levels = levels
        self.lastX = lastX
        normalizeForMode()
    }

    // MARK: - Register Accessors

    public var x: CalcValue {
        levels.first ?? .zero
    }

    public var y: CalcValue {
        levels.count > 1 ? levels[1] : .zero
    }

    public var z: CalcValue {
        levels.count > 2 ? levels[2] : .zero
    }

    public var t: CalcValue {
        levels.count > 3 ? levels[3] : .zero
    }

    public var isEditing: Bool {
        entryBuffer != nil
    }

    /// Returns levels ordered for display from top (T / highest) down to bottom (X / L1).
    public var displayLevelsTopToBottom: [(label: String, value: CalcValue, isX: Bool)] {
        if mode == .classic4 {
            let names = ["X", "Y", "Z", "T"]
            return (0..<4).reversed().map { idx in
                let val = idx < levels.count ? levels[idx] : .zero
                return (names[idx], val, idx == 0)
            }
        } else {
            if levels.isEmpty {
                return [("L1", .zero, true)]
            }
            return levels.indices.reversed().map { idx in
                ("L\(idx + 1)", levels[idx], idx == 0)
            }
        }
    }

    private mutating func normalizeForMode() {
        switch mode {
        case .classic4:
            if levels.count < 4 {
                levels.append(contentsOf: Array(repeating: CalcValue.zero, count: 4 - levels.count))
            } else if levels.count > 4 {
                levels = Array(levels.prefix(4))
            }
        case .unlimited:
            // Trim leading zero padding only if stack was untouched 4-zeros
            if levels == [.zero, .zero, .zero, .zero] {
                levels = []
            }
        }
    }

    // MARK: - Low-Level Stack Primitives

    public mutating func pushValue(_ value: CalcValue, liftIfEnabled: Bool = true) {
        commitEntryIfNeeded()
        switch mode {
        case .classic4:
            if liftIfEnabled && stackLiftEnabled {
                levels.insert(value, at: 0)
                if levels.count > 4 { levels.removeLast() }
            } else {
                if levels.isEmpty {
                    levels = [value, .zero, .zero, .zero]
                } else {
                    levels[0] = value
                }
            }
        case .unlimited:
            if liftIfEnabled && stackLiftEnabled {
                levels.insert(value, at: 0)
            } else if levels.isEmpty {
                levels.insert(value, at: 0)
            } else {
                levels[0] = value
            }
        }
        stackLiftEnabled = true
    }

    /// Replaces X without lifting (used when carrying value over from Algebraic mode).
    public mutating func setX(_ value: CalcValue) {
        entryBuffer = nil
        if mode == .classic4 {
            if levels.count < 4 { normalizeForMode() }
            levels[0] = value
        } else {
            if levels.isEmpty {
                levels.append(value)
            } else {
                levels[0] = value
            }
        }
        stackLiftEnabled = true
    }

    private mutating func liftStackForNewEntry() {
        switch mode {
        case .classic4:
            if stackLiftEnabled {
                levels.insert(.zero, at: 0)
                if levels.count > 4 { levels.removeLast() }
            }
        case .unlimited:
            if stackLiftEnabled || levels.isEmpty {
                levels.insert(.zero, at: 0)
            }
        }
    }

    // MARK: - Digit & Entry Buffer Editing

    private func isValidDigit(_ digit: String, for base: NumberBase) -> Bool {
        switch base {
        case .dec:
            return digit == "." || (digit.count == 1 && digit.first!.isNumber)
        case .bin:
            return digit == "0" || digit == "1"
        case .oct:
            return digit.count == 1 && ("0"..."7").contains(digit)
        case .hex:
            guard digit.count == 1 else { return false }
            let u = digit.uppercased()
            return ("0"..."9").contains(u) || ("A"..."F").contains(u)
        }
    }

    public mutating func inputDigit(_ rawDigit: String) {
        let digit = rawDigit.uppercased()
        guard isValidDigit(digit, for: numberBase) else { return }
        if entryBuffer == nil {
            liftStackForNewEntry()
            entryBuffer = (digit == ".") ? "0." : digit
        } else if var buf = entryBuffer {
            if digit == "." {
                if buf.contains(".") || buf.contains("e") || buf.contains("E") { return }
                buf += "."
            } else {
                // Cap exponent entry at 4 digits (|exp| <= BigDecimal.maxEntryExponent).
                if numberBase == .dec, let eIdx = buf.firstIndex(where: { $0 == "e" || $0 == "E" }),
                   buf[buf.index(after: eIdx)...].filter(\.isNumber).count >= 4 { return }
                if buf == "0" { buf = digit }
                else if buf == "-0" { buf = "-" + digit }
                else { buf += digit }
            }
            entryBuffer = buf
        }
        syncEntryBufferToX()
    }

    public mutating func inputExponent() {
        if entryBuffer == nil {
            liftStackForNewEntry()
            entryBuffer = "1e"
        } else if var buf = entryBuffer {
            if buf.contains("e") || buf.contains("E") { return }
            if buf.isEmpty || buf == "-" { buf += "1" }
            buf += "e"
            entryBuffer = buf
        }
        syncEntryBufferToX()
    }

    public mutating func toggleSign() {
        if var buf = entryBuffer {
            if let eIdx = buf.firstIndex(of: "e") {
                let afterE = buf.index(after: eIdx)
                if afterE < buf.endIndex && buf[afterE] == "-" {
                    buf.remove(at: afterE)
                } else {
                    buf.insert("-", at: afterE)
                }
            } else if buf.hasPrefix("-") {
                buf.removeFirst()
            } else {
                buf.insert("-", at: buf.startIndex)
            }
            entryBuffer = buf
            syncEntryBufferToX()
        } else {
            applyUnary { MathOperations.negate($0) }
        }
    }

    public mutating func backspace() {
        if var buf = entryBuffer {
            buf.removeLast()
            if buf.isEmpty || buf == "-" {
                entryBuffer = nil
                if !levels.isEmpty { levels[0] = .zero }
                stackLiftEnabled = false
            } else {
                entryBuffer = buf
                syncEntryBufferToX()
            }
        } else {
            clearX()
        }
    }

    private mutating func syncEntryBufferToX() {
        guard let buf = entryBuffer else { return }
        if numberBase != .dec {
            if let baseInt = BaseNInteger(buf, base: numberBase, wordSize: wordSize, isSigned: isSignedBaseN) {
                let val: CalcValue = .integer(baseInt)
                if levels.isEmpty {
                    levels.append(val)
                } else {
                    levels[0] = val
                }
            }
            return
        }
        // Parse forgivingly while typing (e.g. "1e" or "1e-" parses mantissa)
        var parseStr = buf
        if parseStr.hasSuffix("e") { parseStr.removeLast() }
        else if parseStr.hasSuffix("e-") { parseStr.removeLast(2) }
        if let val = CalcValue(parseStr) {
            if levels.isEmpty {
                levels.append(val)
            } else {
                levels[0] = val
            }
        }
    }

    public mutating func commitEntryIfNeeded() {
        guard entryBuffer != nil else { return }
        syncEntryBufferToX()
        entryBuffer = nil
    }

    // MARK: - Stack Manipulation

    /// Classic RPN ENTER: duplicates X into Y (pushing stack up) and disables stack lift for next entry.
    public mutating func enter() {
        commitEntryIfNeeded()
        let currentX = x
        switch mode {
        case .classic4:
            levels.insert(currentX, at: 0)
            if levels.count > 4 { levels.removeLast() }
        case .unlimited:
            if levels.isEmpty {
                levels = [currentX, currentX]
            } else {
                levels.insert(currentX, at: 0)
            }
        }
        stackLiftEnabled = false
    }

    public mutating func clearX() {
        entryBuffer = nil
        if mode == .classic4 {
            if levels.count < 4 { normalizeForMode() }
            levels[0] = .zero
        } else {
            if !levels.isEmpty { levels[0] = .zero }
        }
        stackLiftEnabled = false
    }

    public mutating func clearStack() {
        entryBuffer = nil
        levels = mode == .classic4 ? [.zero, .zero, .zero, .zero] : []
        stackLiftEnabled = false
    }

    public mutating func swapXY() {
        commitEntryIfNeeded()
        if levels.count < 2 {
            if mode == .classic4 { normalizeForMode() } else { return }
        }
        levels.swapAt(0, 1)
        stackLiftEnabled = true
    }

    public mutating func rollDown() {
        commitEntryIfNeeded()
        guard levels.count >= 2 else { return }
        let bottom = levels.removeFirst()
        levels.append(bottom)
        stackLiftEnabled = true
    }

    public mutating func rollUp() {
        commitEntryIfNeeded()
        guard levels.count >= 2 else { return }
        let top = levels.removeLast()
        levels.insert(top, at: 0)
        stackLiftEnabled = true
    }

    public mutating func drop() {
        commitEntryIfNeeded()
        switch mode {
        case .classic4:
            if levels.count < 4 { normalizeForMode() }
            let topT = levels[3]
            levels.removeFirst()
            levels.append(topT) // T replicates on drop
        case .unlimited:
            if !levels.isEmpty { levels.removeFirst() }
        }
        stackLiftEnabled = true
    }

    public mutating func recallLastX() {
        pushValue(lastX, liftIfEnabled: true)
    }

    // MARK: - Operations

    @discardableResult
    public mutating func applyUnary(_ op: (CalcValue) -> CalcValue) -> CalcValue {
        commitEntryIfNeeded()
        let currentX = x
        let result = op(currentX)
        if result.isError {
            // Preserve X register on error; caller displays error banner
            return result
        }
        lastX = currentX
        if levels.isEmpty {
            levels.append(result)
        } else {
            levels[0] = result
        }
        stackLiftEnabled = true
        return result
    }

    /// Applies binary operation `op(Y, X)` (RPN order: Y op X).
    @discardableResult
    public mutating func applyBinary(_ op: (CalcValue, CalcValue) -> CalcValue) -> CalcValue {
        commitEntryIfNeeded()
        if mode == .unlimited && levels.count < 2 {
            return .error(.stackUnderflow)
        }
        if mode == .classic4 && levels.count < 4 {
            normalizeForMode()
        }
        let currentX = x
        let currentY = y
        let result = op(currentY, currentX)
        if result.isError {
            // Preserve stack on error, report error
            return result
        }
        lastX = currentX
        switch mode {
        case .classic4:
            let topT = levels[3]
            levels.removeFirst()
            levels[0] = result
            levels.append(topT) // Classic T-replication
        case .unlimited:
            levels.removeFirst()
            levels[0] = result
        }
        stackLiftEnabled = true
        return result
    }
}

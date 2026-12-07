import SwiftUI
import CoralMath
import CoralEngine

enum SoftMenuPalette: String, CaseIterable, Identifiable {
    case sci = "SCI"
    case cplx = "CPLX"
    case mat = "MAT"
    case unit = "UNIT"
    case base = "BASE"
    case stat = "STAT"
    case graph = "GRAPH"
    case fin = "FIN"
    case prog = "PROG"
    case ai = "AI"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .sci: return "function"
        case .cplx: return "i.circle"
        case .mat: return "square.grid.3x3"
        case .unit: return "ruler"
        case .base: return "number.square"
        case .stat: return "chart.bar"
        case .graph: return "waveform.path.ecg"
        case .fin: return "dollarsign.circle"
        case .prog: return "chevron.left.forwardslash.chevron.right"
        case .ai: return "sparkles"
        }
    }
}

enum LCDTintStyle: String, CaseIterable, Identifiable {
    case warmIvory = "Warm Ivory"
    case sageGreen = "Sage Green"

    var id: String { rawValue }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum ActiveSheet: Identifiable {
    case settings
    case history
    case variables
    case help
    case graph
    case finance
    case matrix
    case stats
    case units
    case programs
    case ai

    var id: String { String(describing: self) }
}

@MainActor
@Observable
final class CalculatorViewModel {
    var engine: CalculatorEngine {
        didSet {
            persistEnginePreferencesIfChanged(from: oldValue)
        }
    }
    var isSecondActive: Bool = false
    var activePalette: SoftMenuPalette = .sci
    var activeSheet: ActiveSheet? = nil
    var copiedBannerVisible: Bool = false
    var isHelpInspectMode: Bool = false
    var inspectedKeyHelp: KeyHelpEntry? = nil
    var statusBannerText: String? = nil
    var aiResponses: [AIQueryResponse] = []
    var recentAIPrompts: [String] = [] {
        didSet { UserDefaults.standard.set(recentAIPrompts, forKey: "coral.recentAIPrompts") }
    }

    // Live Keystroke Macro Recorder
    var isRecordingMacro: Bool = false
    var recordingMacroName: String = ""
    var recordedSteps: [KeystrokeStep] = []

    private struct UndoSnapshot {
        let rpn: RPNEngine
        let algebraic: AlgebraicEngine
    }
    private var undoStack: [UndoSnapshot] = []
    var canUndo: Bool { !undoStack.isEmpty }

    // User preferences
    var hapticsEnabled: Bool = true {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "coral.hapticsEnabled") }
    }
    var soundEnabled: Bool = false {
        didSet { UserDefaults.standard.set(soundEnabled, forKey: "coral.soundEnabled") }
    }
    var fixedPlaces: Int = 4 {
        didSet {
            UserDefaults.standard.set(fixedPlaces, forKey: "coral.fixedPlaces")
            syncDisplayFormat()
        }
    }
    var defaultInputMode: InputMode = .rpn {
        didSet { UserDefaults.standard.set(defaultInputMode.rawValue, forKey: "coral.defaultInputMode") }
    }
    var appearanceMode: AppearanceMode = .system {
        didSet { UserDefaults.standard.set(appearanceMode.rawValue, forKey: "coral.appearanceMode") }
    }
    var lcdTint: LCDTintStyle = .warmIvory {
        didSet { UserDefaults.standard.set(lcdTint.rawValue, forKey: "coral.lcdTint") }
    }
    static let registerFontRange: ClosedRange<Double> = 16...28

    var registerFontSize: Double = 24 {
        didSet {
            let clamped = min(max(registerFontSize, Self.registerFontRange.lowerBound), Self.registerFontRange.upperBound)
            if clamped != registerFontSize {
                registerFontSize = clamped
                return
            }
            UserDefaults.standard.set(registerFontSize, forKey: "coral.registerFontSize")
        }
    }

    // Format cycling state
    var formatKind: FormatKind = .normal {
        didSet {
            UserDefaults.standard.set(formatKind.rawValue, forKey: "coral.formatKind")
            syncDisplayFormat()
        }
    }

    enum FormatKind: String, CaseIterable {
        case normal = "NORM"
        case fix = "FIX"
        case sci = "SCI"
        case eng = "ENG"
    }

    init() {
        let defaults = UserDefaults.standard
        let initialInputMode: InputMode
        if let rawInput = defaults.string(forKey: "coral.defaultInputMode"),
           let savedMode = InputMode(rawValue: rawInput) {
            initialInputMode = savedMode
        } else {
            initialInputMode = .rpn
        }
        self.defaultInputMode = initialInputMode
        self.engine = CalculatorEngine(inputMode: initialInputMode, stackMode: .classic4, angleMode: .deg)

        if let rawAppearance = defaults.string(forKey: "coral.appearanceMode"),
           let mode = AppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = mode
        }
        if let rawTint = defaults.string(forKey: "coral.lcdTint"),
           let tint = LCDTintStyle(rawValue: rawTint) {
            self.lcdTint = tint
        }
        let savedFontSize = defaults.double(forKey: "coral.registerFontSize")
        if savedFontSize > 0 {
            self.registerFontSize = min(max(savedFontSize, Self.registerFontRange.lowerBound), Self.registerFontRange.upperBound)
        }
        if let rawStack = defaults.string(forKey: "coral.stackMode"),
           let stackMode = RPNStackMode(rawValue: rawStack) {
            self.engine.rpn.mode = stackMode
        }
        if let rawAngle = defaults.string(forKey: "coral.angleMode"),
           let angle = AngleMode(rawValue: rawAngle) {
            self.engine.angleMode = angle
        }
        if defaults.object(forKey: "coral.fixedPlaces") != nil {
            self.fixedPlaces = min(max(defaults.integer(forKey: "coral.fixedPlaces"), 0), 12)
        }
        if let rawFormat = defaults.string(forKey: "coral.formatKind"),
           let kind = FormatKind(rawValue: rawFormat) {
            self.formatKind = kind
        }
        if defaults.object(forKey: "coral.preferExact") != nil {
            self.engine.preferExact = defaults.bool(forKey: "coral.preferExact")
        }
        if defaults.object(forKey: "coral.useThousandsSeparator") != nil {
            self.engine.useThousandsSeparator = defaults.bool(forKey: "coral.useThousandsSeparator")
        }
        if defaults.object(forKey: "coral.useSIPrefixes") != nil {
            self.engine.useSIPrefixes = defaults.bool(forKey: "coral.useSIPrefixes")
        }
        if defaults.object(forKey: "coral.hapticsEnabled") != nil {
            self.hapticsEnabled = defaults.bool(forKey: "coral.hapticsEnabled")
        }
        if defaults.object(forKey: "coral.soundEnabled") != nil {
            self.soundEnabled = defaults.bool(forKey: "coral.soundEnabled")
        }
        if let savedPrompts = defaults.stringArray(forKey: "coral.recentAIPrompts") {
            self.recentAIPrompts = savedPrompts
        }
        self.syncDisplayFormat()
        CoralPersistenceController.shared.loadInto(engine: &self.engine)
    }

    private func persistEnginePreferencesIfChanged(from old: CalculatorEngine) {
        let defaults = UserDefaults.standard
        if engine.angleMode != old.angleMode {
            defaults.set(engine.angleMode.rawValue, forKey: "coral.angleMode")
        }
        if engine.preferExact != old.preferExact {
            defaults.set(engine.preferExact, forKey: "coral.preferExact")
        }
        if engine.useThousandsSeparator != old.useThousandsSeparator {
            defaults.set(engine.useThousandsSeparator, forKey: "coral.useThousandsSeparator")
        }
        if engine.useSIPrefixes != old.useSIPrefixes {
            defaults.set(engine.useSIPrefixes, forKey: "coral.useSIPrefixes")
        }
    }

    func recordAIPrompt(_ prompt: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recentAIPrompts.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        recentAIPrompts.insert(trimmed, at: 0)
        if recentAIPrompts.count > 10 {
            recentAIPrompts = Array(recentAIPrompts.prefix(10))
        }
    }

    func syncDisplayFormat() {
        switch formatKind {
        case .normal: engine.displayFormat = .normal
        case .fix: engine.displayFormat = .fix(fixedPlaces)
        case .sci: engine.displayFormat = .sci(fixedPlaces)
        case .eng: engine.displayFormat = .eng(fixedPlaces)
        }
    }

    func cycleDisplayFormat() {
        let all = FormatKind.allCases
        if let idx = all.firstIndex(of: formatKind) {
            formatKind = all[(idx + 1) % all.count]
        }
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func setStackMode(_ mode: RPNStackMode) {
        engine.rpn.mode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "coral.stackMode")
        FeedbackService.shared.trigger(.digit, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func resetToDefaults() {
        defaultInputMode = .rpn
        engine.switchMode(to: .rpn)
        appearanceMode = .system
        lcdTint = .warmIvory
        registerFontSize = 24
        engine.rpn.mode = .classic4
        engine.angleMode = .deg
        engine.numberBase = .dec
        engine.wordSize = .bits64
        engine.isSignedBaseN = true
        fixedPlaces = 4
        formatKind = .normal
        engine.preferExact = true
        engine.useThousandsSeparator = true
        engine.useSIPrefixes = true
        hapticsEnabled = true
        soundEnabled = false

        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "coral.defaultInputMode")
        defaults.removeObject(forKey: "coral.appearanceMode")
        defaults.removeObject(forKey: "coral.lcdTint")
        defaults.removeObject(forKey: "coral.registerFontSize")
        defaults.removeObject(forKey: "coral.xRegisterFontSize")
        defaults.removeObject(forKey: "coral.stackRegisterFontSize")
        defaults.removeObject(forKey: "coral.stackMode")
        defaults.removeObject(forKey: "coral.angleMode")
        defaults.removeObject(forKey: "coral.formatKind")
        defaults.removeObject(forKey: "coral.fixedPlaces")
        defaults.removeObject(forKey: "coral.preferExact")
        defaults.removeObject(forKey: "coral.useThousandsSeparator")
        defaults.removeObject(forKey: "coral.useSIPrefixes")
        defaults.removeObject(forKey: "coral.hapticsEnabled")
        defaults.removeObject(forKey: "coral.soundEnabled")
        defaults.removeObject(forKey: "coral.hideWelcomeSplash")

        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner("DEFAULTS RESTORED")
    }

    func switchInputMode(to mode: InputMode) {
        engine.switchMode(to: mode)
        isSecondActive = false
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func toggleSecond() {
        isSecondActive.toggle()
        FeedbackService.shared.trigger(.digit, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func toggleHelpInspectMode() {
        isHelpInspectMode.toggle()
        if isHelpInspectMode {
            isSecondActive = false
        }
        FeedbackService.shared.trigger(.digit, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func inspectKey(primary: String, secondary: String?) {
        inspectedKeyHelp = KeyHelpCatalog.entry(primary: primary, secondary: secondary)
        FeedbackService.shared.trigger(.digit, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func toggleExactDecimal() {
        engine.toggleExactDecimal()
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func cycleAngleMode() {
        engine.cycleAngleMode()
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func cycleNumberBase() {
        let order: [NumberBase] = [.dec, .hex, .oct, .bin]
        let idx = order.firstIndex(of: engine.numberBase) ?? 0
        let next = order[(idx + 1) % order.count]
        perform(.convertBase(next), feedback: .action)
    }

    func cycleWordSize() {
        pushUndoSnapshot()
        engine.cycleWordSize()
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner("\(engine.wordSize.rawValue)-BIT")
    }

    func toggleSignedBaseN() {
        pushUndoSnapshot()
        engine.toggleSignedBaseN()
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner(engine.isSignedBaseN ? "SIGNED" : "UNSIGNED")
    }

    func startMacroRecording(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        recordingMacroName = trimmed.isEmpty ? "Macro \(engine.keystrokePrograms.count + 1)" : trimmed
        recordedSteps = []
        isRecordingMacro = true
        isHelpInspectMode = false
        activeSheet = nil
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func finishMacroRecording() {
        guard isRecordingMacro else { return }
        if !recordedSteps.isEmpty {
            var steps = recordedSteps
            steps.append(.rtn)
            let prog = KeystrokeProgram(name: recordingMacroName, steps: steps)
            engine.keystrokePrograms.append(prog)
            CoralPersistenceController.shared.saveKeystrokePrograms(engine.keystrokePrograms)
            showStatusBanner("SAVED \(recordingMacroName.uppercased())")
        } else {
            showStatusBanner("NO STEPS RECORDED")
        }
        isRecordingMacro = false
        recordedSteps = []
        FeedbackService.shared.trigger(.primary, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func cancelMacroRecording() {
        isRecordingMacro = false
        recordedSteps = []
        showStatusBanner("REC CANCELLED")
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
    }

    func perform(_ action: CalcAction, feedback: FeedbackService.Kind = .action) {
        switch action {
        case .cursorLeft, .cursorRight:
            break
        default:
            pushUndoSnapshot()
            if isRecordingMacro {
                recordedSteps.append(.action(action))
            }
        }
        if let rec = engine.perform(action) {
            CoralPersistenceController.shared.saveHistoryEntry(rec)
            WidgetBridge.publish(rec)
        }
        switch action {
        case .storeVariable(let name), .memoryAdd(let name), .memorySubtract(let name):
            CoralPersistenceController.shared.saveVariable(name: name, value: engine.variables[name])
        case .memoryClear(let name):
            CoralPersistenceController.shared.saveVariable(name: name, value: nil)
        default:
            break
        }
        if isSecondActive {
            isSecondActive = false
        }
        let kind: FeedbackService.Kind = engine.lastErrorMessage != nil ? .error : feedback
        FeedbackService.shared.trigger(kind, haptics: hapticsEnabled, sound: soundEnabled)
    }

    private func pushUndoSnapshot() {
        undoStack.append(UndoSnapshot(rpn: engine.rpn, algebraic: engine.algebraic))
        if undoStack.count > 30 {
            undoStack.removeFirst(undoStack.count - 30)
        }
    }

    func undo() {
        guard let snap = undoStack.popLast() else { return }
        engine.rpn = snap.rpn
        engine.algebraic = snap.algebraic
        engine.lastErrorMessage = nil
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner("UNDONE")
    }

    func pullStackValueToX(_ value: CalcValue, label: String) {
        perform(.pushValue(value), feedback: .digit)
        showStatusBanner("PULLED \(label) → X")
    }

    func showStatusBanner(_ text: String) {
        withAnimation(.easeOut(duration: 0.15)) {
            statusBannerText = text
        }
        Task {
            try? await Task.sleep(for: .seconds(1.1))
            await MainActor.run {
                if self.statusBannerText == text {
                    withAnimation(.easeIn(duration: 0.2)) {
                        self.statusBannerText = nil
                    }
                }
            }
        }
    }

    func copyCurrentValue() {
        copyValue(engine.currentValue)
    }

    func copyValue(_ value: CalcValue) {
        UIPasteboard.general.string = engine.format(value)
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner("COPIED")
    }

    func storeValueToMemory(_ value: CalcValue, name: String = "M") {
        engine.variables[name] = value
        CoralPersistenceController.shared.saveVariable(name: name, value: value)
        FeedbackService.shared.trigger(.action, haptics: hapticsEnabled, sound: soundEnabled)
        showStatusBanner("STORED → \(name)")
    }

    func pasteFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            FeedbackService.shared.trigger(.error, haptics: hapticsEnabled, sound: soundEnabled)
            showStatusBanner("CLIPBOARD EMPTY")
            return
        }
        let cleaned = raw
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")

        let parsed: CalcValue? = {
            if cleaned.hasPrefix("0x") || cleaned.hasPrefix("-0x") {
                if let b = BaseNInteger(cleaned, base: .hex, wordSize: engine.wordSize, isSigned: engine.isSignedBaseN) {
                    return .integer(b)
                }
            } else if cleaned.hasPrefix("0b") || cleaned.hasPrefix("-0b") {
                if let b = BaseNInteger(cleaned, base: .bin, wordSize: engine.wordSize, isSigned: engine.isSignedBaseN) {
                    return .integer(b)
                }
            } else if cleaned.hasPrefix("0o") || cleaned.hasPrefix("-0o") {
                if let b = BaseNInteger(cleaned, base: .oct, wordSize: engine.wordSize, isSigned: engine.isSignedBaseN) {
                    return .integer(b)
                }
            }
            if engine.numberBase != .dec,
               let b = BaseNInteger(cleaned, base: engine.numberBase, wordSize: engine.wordSize, isSigned: engine.isSignedBaseN) {
                return .integer(b)
            }
            if let direct = CalcValue(cleaned) {
                return direct
            }
            let evaluated = AlgebraicEvaluator.evaluateString(
                cleaned,
                angleMode: engine.angleMode,
                ans: engine.currentValue,
                variables: engine.variables
            )
            return evaluated.isError ? nil : evaluated
        }()

        guard let value = parsed else {
            FeedbackService.shared.trigger(.error, haptics: hapticsEnabled, sound: soundEnabled)
            showStatusBanner("INVALID PASTE")
            return
        }
        perform(.pushValue(value), feedback: .digit)
        showStatusBanner("PASTED")
    }

    func selectPalette(_ palette: SoftMenuPalette) {
        isSecondActive = false
        FeedbackService.shared.trigger(.digit, haptics: hapticsEnabled, sound: soundEnabled)
        switch palette {
        case .graph: activeSheet = .graph
        case .fin: activeSheet = .finance
        case .mat: activeSheet = .matrix
        case .stat: activeSheet = .stats
        case .unit: activeSheet = .units
        case .prog: activeSheet = .programs
        case .ai: activeSheet = .ai
        case .sci:
            activePalette = .sci
        case .cplx, .base:
            activePalette = (activePalette == palette) ? .sci : palette
        }
    }

    var currentValueHasExactForm: Bool {
        if case .real(let exact) = engine.currentValue {
            return exact.hasExactSymbolicForm
        }
        return false
    }
}

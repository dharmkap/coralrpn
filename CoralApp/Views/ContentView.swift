import SwiftUI
import CoralMath
import CoralEngine

struct ContentView: View {
    @State private var vm = CalculatorViewModel()
    @FocusState private var isKeyboardFocused: Bool
    @AppStorage("coral.hideWelcomeSplash") private var hideWelcomeSplash: Bool = false
    @State private var showingWelcomeSplash: Bool = false
    @State private var showingStorageWarning: Bool = false
    @State private var didCheckSplash: Bool = false

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height

            Group {
                if isLandscape {
                    HStack(spacing: 6) {
                        DisplayAreaView(vm: vm)
                            .frame(width: geo.size.width * 0.37)
                        KeypadView(vm: vm, isCompactHeight: true)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    let fontBoost = max(0, (vm.registerFontSize - 24) * 3.5)
                    let baseDisplayHeight = min(max(geo.size.height * 0.285, 206), 246)
                    let displayHeight = min(baseDisplayHeight + fontBoost, geo.size.height * 0.33)
                    VStack(spacing: 5) {
                        DisplayAreaView(vm: vm)
                            .frame(height: displayHeight)
                        KeypadView(vm: vm, isCompactHeight: false)
                            .frame(maxHeight: .infinity)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(CoralTheme.chassisBackground.ignoresSafeArea())
        .preferredColorScheme(vm.appearanceMode.colorScheme)
        .focusable()
        .focused($isKeyboardFocused)
        .focusEffectDisabled()
        .onAppear {
            isKeyboardFocused = true
            #if DEBUG
            if applyDebugDemoIfRequested() {
                didCheckSplash = true
                return
            }
            #endif
            if !didCheckSplash {
                didCheckSplash = true
                if !hideWelcomeSplash {
                    showingWelcomeSplash = true
                }
            }
            // Shown after the splash closes (onChange below) so the two never compete.
            if CoralPersistenceController.shared.isInMemoryOnly && !showingWelcomeSplash {
                showingStorageWarning = true
            }
        }
        .onChange(of: showingWelcomeSplash) { _, isShowing in
            if !isShowing && CoralPersistenceController.shared.isInMemoryOnly {
                showingStorageWarning = true
            }
        }
        .alert("Storage Unavailable", isPresented: $showingStorageWarning) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Coral couldn't open its saved data. History, variables, formulas, and macros will work this session but won't be saved. Restarting your device may fix this.")
        }
        .onKeyPress { press in
            handleHardwareKey(press)
        }
        .sheet(item: $vm.activeSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView(vm: vm)
            case .history:
                HistoryView(vm: vm)
            case .variables:
                VariablesView(vm: vm)
            case .help:
                HelpView()
            case .graph:
                GraphView(vm: vm)
            case .finance:
                FinanceSolverView(vm: vm)
            case .poly:
                PolynomialView(vm: vm)
            case .matrix:
                MatrixView(vm: vm)
            case .stats:
                StatsView(vm: vm)
            case .units:
                UnitsView(vm: vm)
            case .programs:
                ProgramsView(vm: vm)
            case .ai:
                AIAssistantView(vm: vm)
            }
        }
        .sheet(item: $vm.inspectedKeyHelp) { entry in
            KeyHelpSheetView(entry: entry, currentMode: vm.engine.inputMode) {
                vm.isHelpInspectMode = false
                vm.activeSheet = .help
            }
        }
        .sheet(isPresented: $showingWelcomeSplash) {
            WelcomeSplashView(hideOnFutureLaunches: $hideWelcomeSplash) {
                showingWelcomeSplash = false
            }
            .interactiveDismissDisabled(false)
        }
    }

    private func handleHardwareKey(_ press: KeyPress) -> KeyPress.Result {
        guard vm.activeSheet == nil, vm.inspectedKeyHelp == nil else {
            return .ignored
        }

        if press.modifiers.contains(.command) && press.characters.lowercased() == "z" {
            vm.undo()
            return .handled
        }

        switch press.key {
        case .return:
            vm.perform(vm.engine.inputMode == .rpn ? .enter : .evaluate, feedback: .primary)
            return .handled
        case .delete:
            vm.perform(.backspace, feedback: .digit)
            return .handled
        case .escape:
            vm.perform(.clearEntry)
            return .handled
        case .tab:
            if vm.engine.inputMode == .rpn {
                vm.perform(.swapXY)
                return .handled
            }
            return .ignored
        default:
            break
        }

        if vm.engine.numberBase == .hex,
           press.characters.count == 1,
           "abcdefABCDEF".contains(press.characters) {
            vm.perform(.digit(press.characters.uppercased()), feedback: .digit)
            return .handled
        }

        switch press.characters {
        case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".":
            vm.perform(.digit(press.characters), feedback: .digit)
            return .handled
        case "+": vm.perform(.add); return .handled
        case "-": vm.perform(.subtract); return .handled
        case "*": vm.perform(.multiply); return .handled
        case "/": vm.perform(.divide); return .handled
        case "^": vm.perform(.power); return .handled
        case "!": vm.perform(.factorial); return .handled
        case "%": vm.perform(.percent); return .handled
        case "(": vm.perform(.leftParen, feedback: .digit); return .handled
        case ")": vm.perform(.rightParen, feedback: .digit); return .handled
        case ",": vm.perform(.comma, feedback: .digit); return .handled
        case "=": vm.perform(vm.engine.inputMode == .rpn ? .enter : .evaluate, feedback: .primary); return .handled
        case "e", "E": vm.perform(.exponent, feedback: .digit); return .handled
        case "s": vm.perform(.sin); return .handled
        case "c": vm.perform(.cos); return .handled
        case "t": vm.perform(.tan); return .handled
        case "l": vm.perform(.ln); return .handled
        case "p": vm.perform(.constant("π")); return .handled
        default: return .ignored
        }
    }

    #if DEBUG
    private func applyDebugDemoIfRequested() -> Bool {
        guard let demo = DebugDemo.name else { return false }
        vm.activeSheet = nil
        vm.perform(.clearAll)
        switch demo {
        case "blank":
            vm.switchInputMode(to: .rpn)
        case "rpn_exact", "shift", "keyhelp", "theme_dark":
            vm.switchInputMode(to: .rpn)
            vm.perform(.pushValue(.real(.radical(coeff: Rational(1, 2), radicand: BigInt(2)))))
            vm.perform(.pushValue(.real(.rational(Rational(4, 5)))))
            vm.perform(.pushValue(AlgebraicEvaluator.evaluateString("3*pi/2 + 4/5")))
            if demo == "shift" { vm.isSecondActive = true }
            if demo == "keyhelp" {
                vm.isHelpInspectMode = true
                vm.inspectKey(primary: "sin", secondary: "sin⁻¹")
            }
            if demo == "theme_dark" { // persists like the Settings toggles; reset with defaults delete
                vm.appearanceMode = .dark
                vm.lcdTint = .sageGreen
            }
        case "cplx":
            vm.switchInputMode(to: .rpn)
            vm.selectPalette(.cplx)
            vm.perform(.pushValue(.complex(ComplexNumber(re: BigDecimal(1), im: BigDecimal(-2), displayForm: .rectangular))))
            vm.perform(.pushValue(.complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(4), displayForm: .rectangular))))
            vm.perform(.pushValue(.complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(4), displayForm: .polar))))
        case "base_hex":
            vm.switchInputMode(to: .rpn)
            vm.selectPalette(.base)
            vm.perform(.convertBase(.hex))
            vm.perform(.digit("F"))
            vm.perform(.digit("F"))
            vm.perform(.enter)
            vm.perform(.digit("1"))
            vm.perform(.digit("A"))
        case "ai":
            vm.activeSheet = .ai
            Task {
                let q = UserDefaults.standard.string(forKey: "coralAIQuery") ?? "What is 27% of the speed of light."  // -coralAIQuery "…"
                let reply = await CoralAIService.shared.solveNaturalLanguage(q, engine: vm.engine)
                vm.aiResponses = [reply]
            }
        case "graph", "graph_solver":
            vm.activeSheet = .graph
        case "matrix", "matrix_help":
            vm.activeSheet = .matrix
        case "finance":
            vm.activeSheet = .finance
        case "poly", "poly_help":
            vm.activeSheet = .poly
        case "programs_formulas", "programs_macros":
            vm.activeSheet = .programs
        case "scanner":
            vm.activeSheet = .ai
        case "history_explain":
            let v1 = AlgebraicEvaluator.evaluateString("3*pi/2 + 4/5")
            let v2 = AlgebraicEvaluator.evaluateString("sin(45)", angleMode: .deg)
            let v3 = AlgebraicEvaluator.evaluateString("5!")
            vm.engine.recentHistory = [
                CalcHistoryRecord(mode: .algebraic, expression: "3*pi/2 + 4/5", result: v1, formattedResult: vm.engine.format(v1)),
                CalcHistoryRecord(mode: .rpn, expression: "45 sin", result: v2, formattedResult: vm.engine.format(v2)),
                CalcHistoryRecord(mode: .rpn, expression: "5 x!", result: v3, formattedResult: vm.engine.format(v3))
            ]
            vm.activeSheet = .history
        default:
            return false
        }
        return true
    }
    #endif
}

#Preview {
    ContentView()
}

#if DEBUG
/// Screenshot demo selected with the launch argument `-coralDemo <name>`.
/// Foundation parses `-key value` launch arguments into UserDefaults' argument domain (not persisted).
enum DebugDemo {
    static var name: String? { UserDefaults.standard.string(forKey: "coralDemo") }
}
#endif

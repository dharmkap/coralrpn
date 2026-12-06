import SwiftUI
import CoralMath
import CoralEngine

struct KeypadView: View {
    @Bindable var vm: CalculatorViewModel
    var isCompactHeight: Bool = false
    @Environment(\.colorScheme) private var colorScheme

    private let colSpacing: CGFloat = 5
    private var rowSpacing: CGFloat { isCompactHeight ? 3 : 4.5 }

    var body: some View {
        VStack(spacing: 5) {
            softMenuBar
                .padding(.horizontal, 8)
            hardwareKeypadDeck
        }
        .padding(.bottom, 2)
    }

    // MARK: - Contextual Soft-Menu Strip (Preserved)

    private var softMenuBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(SoftMenuPalette.allCases) { palette in
                    let isSelected = vm.activePalette == palette
                    Button {
                        if vm.isHelpInspectMode {
                            vm.inspectKey(primary: palette.rawValue, secondary: nil)
                        } else {
                            vm.selectPalette(palette)
                        }
                    } label: {
                        Text(palette.rawValue)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .tracking(0.5)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? CoralTheme.digitKeyFill : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(isSelected ? CoralTheme.keyBorder : Color.clear, lineWidth: 0.5)
                            )
                            .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .coralGlass(in: RoundedRectangle(cornerRadius: 9, style: .continuous), interactive: true)
        }
    }

    // MARK: - High-Contrast Two-Tone Hardware Deck

    private var hardwareKeypadDeck: some View {
        GeometryReader { deckGeo in
            let softRowHeight: CGFloat = isCompactHeight ? 24 : 34
            let baseSoftKeyWidth = max(44, (deckGeo.size.width - 12 - colSpacing * 5) / 6.32)
            let topBottomPadding: CGFloat = isCompactHeight ? 8 : 12
            let dividerAllowance: CGFloat = 2.75 // 0.75 line + 2 vertical padding
            let totalRows = 9 // 1 permanent HP softkey row + 4 sci/mode rows + 4 numeric rows
            let totalRowSpacing = CGFloat(totalRows - 1) * rowSpacing
            let usableHeight = max(
                isCompactHeight ? 210 : 260,
                deckGeo.size.height - topBottomPadding - dividerAllowance - totalRowSpacing - softRowHeight
            )
            // Allocate 48% to the 4 scientific/mode rows and 52% to the 4 numeric rows
            let sciRowHeight: CGFloat = isCompactHeight
                ? min(max((usableHeight * 0.48) / 4.0, 25), 44)
                : min(max((usableHeight * 0.48) / 4.0, 42), 72)
            let numRowHeight: CGFloat = isCompactHeight
                ? min(max((usableHeight * 0.52) / 4.0, 27), 48)
                : min(max((usableHeight * 0.52) / 4.0, 46), 78)

            VStack(spacing: rowSpacing) {
                Group {
                    if vm.activePalette == .cplx {
                        complexSoftRow
                    } else if vm.activePalette == .base {
                        baseNSoftRow(keyWidth: baseSoftKeyWidth)
                    } else if vm.engine.numberBase == .hex {
                        hexDigitsSoftRow
                    } else {
                        blankSoftRow
                    }
                }
                .frame(height: softRowHeight)

                scientificRow1
                    .frame(height: sciRowHeight)
                scientificRow2
                    .frame(height: sciRowHeight)
                numberTheoryRow
                    .frame(height: sciRowHeight)
                modeAdaptiveRow
                    .frame(height: sciRowHeight)

                Rectangle()
                    .fill(CoralTheme.keypadDeckDivider)
                    .frame(height: 0.75)
                    .padding(.vertical, 1)

                numericPadGrid(rowHeight: numRowHeight)
            }
            .padding(.horizontal, 6)
            .padding(.top, 6)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                LinearGradient(
                    colors: [CoralTheme.keypadDeckTop, CoralTheme.keypadDeckBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(vm.isHelpInspectMode ? Color.accentColor : Color.white.opacity(colorScheme == .dark ? 0.14 : 0.72))
                    .frame(height: vm.isHelpInspectMode ? 2 : 1)
            }
        }
    }

    // MARK: - Permanent HP-Style 6-Softkey Row

    private var blankSoftRow: some View {
        let isLight = (colorScheme == .light)
        return HStack(spacing: colSpacing) {
            ForEach(0..<6, id: \.self) { _ in
                let capShape = RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                let wellShape = RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                ZStack {
                    wellShape
                        .fill(CoralTheme.keyWell)
                        .padding(-0.75)

                    capShape
                        .fill(
                            LinearGradient(
                                colors: [
                                    CoralTheme.functionCapTop.opacity(isLight ? 0.85 : 0.72),
                                    CoralTheme.functionCapMid.opacity(isLight ? 0.82 : 0.68),
                                    CoralTheme.functionCapBottom.opacity(isLight ? 0.85 : 0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(
                            color: .black.opacity(isLight ? 0.18 : 0.55),
                            radius: 1.0,
                            x: 0,
                            y: 1.2
                        )
                        .overlay(
                            capShape
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(isLight ? 0.75 : 0.22),
                                            Color.white.opacity(isLight ? 0.15 : 0.04),
                                            Color.black.opacity(isLight ? 0.24 : 0.52)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.85
                                )
                        )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .accessibilityHidden(true)
    }

    private var complexSoftRow: some View {
        HStack(spacing: colSpacing) {
            keyButton(primary: "i", legendAbove: nil, reserveLegendSpace: false, style: .memory) { vm.perform(.constant("i")) }
            keyButton(primary: "conj", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.conjugate) }
            keyButton(primary: "Re", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.realPart) }
            keyButton(primary: "Im", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.imagPart) }
            keyButton(primary: "arg", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.argument) }
            keyButton(primary: "R↔P", legendAbove: nil, reserveLegendSpace: false, style: .memory) { vm.perform(.togglePolarRect) }
        }
    }

    private var hexDigitsSoftRow: some View {
        HStack(spacing: colSpacing) {
            ForEach(["A", "B", "C", "D", "E", "F"], id: \.self) { hexDigit in
                keyButton(primary: hexDigit, legendAbove: nil, reserveLegendSpace: false, style: .digit) {
                    vm.perform(.digit(hexDigit), feedback: .digit)
                }
            }
        }
    }

    private func baseNSoftRow(keyWidth: CGFloat) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: colSpacing) {
                if vm.engine.numberBase == .hex {
                    ForEach(["A", "B", "C", "D", "E", "F"], id: \.self) { hexDigit in
                        keyButton(primary: hexDigit, legendAbove: nil, reserveLegendSpace: false, style: .digit) {
                            vm.perform(.digit(hexDigit), feedback: .digit)
                        }
                        .frame(width: keyWidth)
                    }
                }
                ForEach(NumberBase.allCases, id: \.self) { b in
                    keyButton(
                        primary: b.label,
                        legendAbove: nil,
                        reserveLegendSpace: false,
                        style: vm.engine.numberBase == b ? .accent : .memory
                    ) {
                        vm.perform(.convertBase(b))
                    }
                    .frame(width: keyWidth)
                }
                keyButton(
                    primary: "\(vm.engine.wordSize.rawValue)b",
                    legendAbove: nil,
                    reserveLegendSpace: false,
                    style: .utility
                ) {
                    vm.cycleWordSize()
                }
                .frame(width: keyWidth)
                keyButton(
                    primary: vm.engine.isSignedBaseN ? "SGN" : "UNS",
                    legendAbove: nil,
                    reserveLegendSpace: false,
                    style: .utility
                ) {
                    vm.toggleSignedBaseN()
                }
                .frame(width: keyWidth)
                keyButton(primary: "AND", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.bitwiseAnd) }.frame(width: keyWidth)
                keyButton(primary: "OR", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.bitwiseOr) }.frame(width: keyWidth)
                keyButton(primary: "XOR", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.bitwiseXor) }.frame(width: keyWidth)
                keyButton(primary: "NOT", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.bitwiseNot) }.frame(width: keyWidth)
                keyButton(primary: "<<", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.shiftLeft) }.frame(width: keyWidth)
                keyButton(primary: ">>", legendAbove: nil, reserveLegendSpace: false, style: .function) { vm.perform(.shiftRight) }.frame(width: keyWidth)
            }
            .padding(.trailing, 18)
        }
        .overlay(alignment: .trailing) {
            ZStack(alignment: .trailing) {
                LinearGradient(
                    colors: [Color.clear, CoralTheme.keypadDeckTop.opacity(0.92)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 24)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 2)
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Scientific Function Rows (Brushed Titanium Group)

    private var scientificRow1: some View {
        HStack(spacing: colSpacing) {
            shiftKey("GCD", shifted: "LCM", style: .function, action: .gcd, shiftedAction: .lcm)
            shiftKey("HYP", shifted: "Δ%", style: .function, action: .hypot, shiftedAction: .percentChange)
            shiftKey("FIB", shifted: "P≥x", style: .function, action: .fibonacci, shiftedAction: .nextPrime)
            shiftKey("FLR", shifted: "CEIL", style: .function, action: .floor, shiftedAction: .ceil)
            shiftKey("FP", shifted: "IP", style: .function, action: .fracPart, shiftedAction: .intPart)
            shiftKey("RND", shifted: "RAN", style: .function, action: .round, shiftedAction: .random)
        }
    }

    private var scientificRow2: some View {
        HStack(spacing: colSpacing) {
            shiftKey("sinh", shifted: "sinh⁻¹", style: .function, action: .sinh, shiftedAction: .asinh)
            shiftKey("cosh", shifted: "cosh⁻¹", style: .function, action: .cosh, shiftedAction: .acosh)
            shiftKey("tanh", shifted: "tanh⁻¹", style: .function, action: .tanh, shiftedAction: .atanh)
            shiftKey("sin", shifted: "sin⁻¹", style: .trig, action: .sin, shiftedAction: .asin)
            shiftKey("cos", shifted: "cos⁻¹", style: .trig, action: .cos, shiftedAction: .acos)
            shiftKey("tan", shifted: "tan⁻¹", style: .trig, action: .tan, shiftedAction: .atan)
        }
    }

    // MARK: - Primary Scientific Row (Directly Above ENTER)

    private var numberTheoryRow: some View {
        HStack(spacing: colSpacing) {
            keyButton(
                primary: "2nd",
                legendAbove: "AI",
                reserveLegendSpace: true,
                style: vm.isSecondActive ? .shiftActive : .shift,
                isShiftHighlighted: vm.isSecondActive,
                action: {
                    if vm.isSecondActive {
                        vm.selectPalette(.ai)
                    } else {
                        withAnimation(.easeInOut(duration: 0.12)) {
                            vm.toggleSecond()
                        }
                    }
                },
                longPressAction: {
                    vm.selectPalette(.ai)
                }
            )

            shiftKey("ln", shifted: "eˣ", style: .function, action: .ln, shiftedAction: .exp)
            shiftKey("log", shifted: "10ˣ", style: .function, action: .log10, shiftedAction: .pow10)
            shiftKey("x²", shifted: "√x", style: .power, action: .square, shiftedAction: .sqrt)
            shiftKey("xʸ", shifted: "ʸ√x", style: .power, action: .power, shiftedAction: .nthRoot)
            shiftKey("1/x", shifted: "x!", style: .power, action: .reciprocal, shiftedAction: .factorial)
        }
    }

    // MARK: - Stack / Memory / Mode Row (HP-Style Wide Middle-Left ENTER in RPN Mode)

    private var modeAdaptiveRow: some View {
        GeometryReader { geo in
            let singleCol = (geo.size.width - colSpacing * 5) / 6
            let doubleCol = singleCol * 2 + colSpacing

            HStack(spacing: colSpacing) {
                if vm.engine.inputMode == .rpn {
                    dualKey(
                        primary: "ENTER",
                        shifted: "LASTx",
                        style: .accent,
                        primaryAction: { vm.perform(.enter, feedback: .primary) },
                        shiftedAction: { vm.perform(.lastX) }
                    )
                    .frame(width: doubleCol)

                    shiftKey("x↔y", shifted: "R↑", style: .memory, action: .swapXY, shiftedAction: .rollUp)
                    shiftKey("R↓", shifted: "DROP", style: .memory, action: .rollDown, shiftedAction: .drop)
                    shiftKey("π", shifted: "e", style: .memory, action: .constant("π"), shiftedAction: .constant("e"))
                    shiftKey("STO", shifted: "RCL", style: .memory, action: .storeVariable("M"), shiftedAction: .recallVariable("M"))
                } else {
                    keyButton(primary: "(", legendAbove: nil, reserveLegendSpace: true, style: .memory) {
                        vm.perform(.leftParen, feedback: .digit)
                    }
                    dualKey(
                        primary: ")",
                        shifted: ",",
                        style: .memory,
                        primaryAction: { vm.perform(.rightParen, feedback: .digit) },
                        shiftedAction: { vm.perform(.comma, feedback: .digit) }
                    )
                    dualKey(
                        primary: "ANS",
                        shifted: "AC",
                        style: .memory,
                        primaryAction: { vm.perform(.constant("ANS")) },
                        shiftedAction: { vm.perform(.clearAll) }
                    )
                    shiftKey("π", shifted: "e", style: .memory, action: .constant("π"), shiftedAction: .constant("e"))
                    shiftKey("STO", shifted: "RCL", style: .memory, action: .storeVariable("M"), shiftedAction: .recallVariable("M"))
                    dualKey(
                        primary: "S↔D",
                        shifted: "φ",
                        style: .memory,
                        primaryAction: { vm.toggleExactDecimal() },
                        shiftedAction: { vm.perform(.constant("φ")) }
                    )
                }
            }
        }
    }

    // MARK: - Main Numeric & Operator Grid (Every Key Populated with Shifted Functions)

    private func numericPadGrid(rowHeight: CGFloat) -> some View {
        VStack(spacing: rowSpacing) {
            // Row: 7(x³) 8(∛x) 9(log₂) ÷(2ˣ) ⌫(AC)
            HStack(spacing: colSpacing) {
                digitDualKey("7", shifted: "x³", shiftedAction: { vm.perform(.cube) })
                digitDualKey("8", shifted: "∛x", shiftedAction: { vm.perform(.cbrt) })
                digitDualKey("9", shifted: "log₂", shiftedAction: { vm.perform(.log2) })
                opDualKey("÷", action: .divide, shifted: "2ˣ", shiftedAction: { vm.perform(.pow2) })
                dualKey(
                    primary: "⌫",
                    shifted: "AC",
                    style: .clear,
                    primaryAction: { vm.perform(.backspace) },
                    shiftedAction: { vm.perform(.clearAll) }
                )
            }
            .frame(height: rowHeight)

            // Row: 4(nPr) 5(nCr) 6(mod) ×(i) CLx(MC)
            HStack(spacing: colSpacing) {
                digitDualKey("4", shifted: "nPr", shiftedAction: { vm.perform(.nPr) })
                digitDualKey("5", shifted: "nCr", shiftedAction: { vm.perform(.nCr) })
                digitDualKey("6", shifted: "mod", shiftedAction: { vm.perform(.modulo) })
                opDualKey("×", action: .multiply, shifted: "i", shiftedAction: { vm.perform(.constant("i")) })
                dualKey(
                    primary: vm.engine.inputMode == .rpn ? "CLx" : "C",
                    shifted: "MC",
                    style: .clear,
                    primaryAction: { vm.perform(.clearEntry) },
                    shiftedAction: { vm.perform(.memoryClear("M")) }
                )
            }
            .frame(height: rowHeight)

            // Row: 1(M+) 2(M−) 3(R↔P) −(HEX) EE(%)
            HStack(spacing: colSpacing) {
                digitDualKey("1", shifted: "M+", shiftedAction: { vm.perform(.memoryAdd("M")) })
                digitDualKey("2", shifted: "M−", shiftedAction: { vm.perform(.memorySubtract("M")) })
                digitDualKey("3", shifted: "R↔P", shiftedAction: { vm.perform(.togglePolarRect) })
                opDualKey("−", action: .subtract, shifted: "HEX", shiftedAction: { vm.perform(.convertBase(.hex)) })
                dualKey(
                    primary: "EE",
                    shifted: "%",
                    style: .utility,
                    primaryAction: { vm.perform(.exponent, feedback: .digit) },
                    shiftedAction: { vm.perform(.percent, feedback: .action) }
                )
            }
            .frame(height: rowHeight)

            // Row: ±(|x|) 0(MAT) .(UNIT) +(STAT) S↔D(φ) / =(ANS)
            HStack(spacing: colSpacing) {
                dualKey(
                    primary: "±",
                    shifted: "|x|",
                    style: .digit,
                    primaryAction: { vm.perform(.toggleSign, feedback: .digit) },
                    shiftedAction: { vm.perform(.abs, feedback: .action) }
                )
                digitDualKey("0", shifted: "MAT", shiftedAction: { vm.selectPalette(.mat) })
                digitDualKey(".", shifted: "UNIT", shiftedAction: { vm.selectPalette(.unit) })
                opDualKey("+", action: .add, shifted: "STAT", shiftedAction: { vm.selectPalette(.stat) })
                if vm.engine.inputMode == .rpn {
                    dualKey(
                        primary: "S↔D",
                        shifted: "φ",
                        style: .memory,
                        primaryAction: { vm.toggleExactDecimal() },
                        shiftedAction: { vm.perform(.constant("φ")) }
                    )
                } else {
                    dualKey(
                        primary: "=",
                        shifted: "ANS",
                        style: .accent,
                        primaryAction: { vm.perform(.evaluate, feedback: .primary) },
                        shiftedAction: { vm.perform(.constant("ANS")) }
                    )
                }
            }
            .frame(height: rowHeight)
        }
    }

    // MARK: - Key Builders

    private typealias KeyStyle = KeypadKeyStyle

    private func isDigitEnabledInCurrentBase(_ d: String) -> Bool {
        switch vm.engine.numberBase {
        case .dec: return true
        case .hex: return d != "."
        case .oct: return ("0"..."7").contains(d)
        case .bin: return d == "0" || d == "1"
        }
    }

    private func digitDualKey(_ d: String, shifted: String, shiftedAction: @escaping () -> Void) -> some View {
        let enabled = vm.isSecondActive || isDigitEnabledInCurrentBase(d)
        return dualKey(
            primary: d,
            shifted: shifted,
            style: .digit,
            primaryAction: { vm.perform(.digit(d), feedback: .digit) },
            shiftedAction: shiftedAction
        )
        .opacity(enabled ? 1.0 : 0.42)
    }

    private func opDualKey(_ label: String, action: CalcAction, shifted: String, shiftedAction: @escaping () -> Void) -> HardwareKeyButton {
        dualKey(
            primary: label,
            shifted: shifted,
            style: .op,
            primaryAction: { vm.perform(action, feedback: .action) },
            shiftedAction: shiftedAction
        )
    }

    private func shiftKey(
        _ primary: String,
        shifted: String,
        style: KeyStyle,
        action: CalcAction,
        shiftedAction: CalcAction
    ) -> HardwareKeyButton {
        dualKey(
            primary: primary,
            shifted: shifted,
            style: style,
            primaryAction: { vm.perform(action) },
            shiftedAction: { vm.perform(shiftedAction) }
        )
    }

    /// A hardware key with a sculpted primary cap and an amber shifted legend printed on the faceplate above it.
    private func dualKey(
        primary: String,
        shifted: String,
        style: KeyStyle,
        primaryAction: @escaping () -> Void,
        shiftedAction: @escaping () -> Void
    ) -> HardwareKeyButton {
        let isShifted = vm.isSecondActive
        return keyButton(
            primary: primary,
            legendAbove: shifted,
            reserveLegendSpace: true,
            style: style,
            isShiftHighlighted: isShifted,
            action: {
                if isShifted {
                    shiftedAction()
                } else {
                    primaryAction()
                }
            },
            longPressAction: shiftedAction
        )
    }

    private func keyButton(
        primary: String,
        legendAbove: String?,
        reserveLegendSpace: Bool,
        style: KeyStyle,
        isShiftHighlighted: Bool = false,
        action: @escaping () -> Void,
        longPressAction: (() -> Void)? = nil
    ) -> HardwareKeyButton {
        HardwareKeyButton(
            primary: primary,
            legendAbove: legendAbove,
            reserveLegendSpace: reserveLegendSpace,
            style: style,
            isCompactHeight: isCompactHeight,
            isShiftHighlighted: isShiftHighlighted,
            isHelpInspectMode: vm.isHelpInspectMode,
            onInspect: { vm.inspectKey(primary: primary, secondary: legendAbove) },
            action: action,
            longPressAction: longPressAction
        )
    }
}

// MARK: - Standalone Hardware Key View (Prevents Deep Generic Stack Frames)

private enum KeypadKeyStyle {
    case digit, function, trig, power, memory, utility, clear, op, accent, shift, shiftActive
}

private struct HardwareKeyButton: View {
    let primary: String
    let legendAbove: String?
    let reserveLegendSpace: Bool
    let style: KeypadKeyStyle
    let isCompactHeight: Bool
    let isShiftHighlighted: Bool
    let isHelpInspectMode: Bool
    let onInspect: () -> Void
    let action: () -> Void
    let longPressAction: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isUpperDeck = (style == .function || style == .trig || style == .power || style == .memory || style == .shift || style == .shiftActive)
        let capRadius: CGFloat = isUpperDeck ? 4.5 : 5.5
        let isColoredCap = (style == .shift || style == .shiftActive || style == .accent)
        let isLightCap = (colorScheme == .light) && !isColoredCap

        let capStyle = HardwareKeycapStyle(
            gradientColors: capGradient(for: style),
            cornerRadius: capRadius,
            isLightCap: isLightCap,
            isColoredCap: isColoredCap,
            shiftGlowActive: isShiftHighlighted || style == .shiftActive
        )

        let capLabel = ZStack {
            Group {
                if primary == "ENTER" {
                    HStack(spacing: 4) {
                        Text("ENTER")
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                } else {
                    Text(primary)
                }
            }
            .font(fontForStyle(style))
            .lineLimit(1)
            .minimumScaleFactor(0.68)
            .foregroundStyle(foregroundForStyle(style))
            .shadow(
                color: isLightCap ? .clear : .black.opacity(style == .shift || style == .shiftActive ? 0.22 : 0.45),
                radius: 0.5,
                y: 0.75
            )

            // Active LED bar at top of the amber `2nd` key when armed
            if style == .shiftActive {
                VStack {
                    Capsule()
                        .fill(Color.white.opacity(0.95))
                        .frame(width: 14, height: 2)
                        .shadow(color: .white.opacity(0.85), radius: 2)
                        .padding(.top, 2.5)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 2.5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)

        VStack(spacing: isCompactHeight ? 1 : 2) {
            if reserveLegendSpace {
                Group {
                    if let legend = legendAbove {
                        Text(legend)
                            .font(.system(size: isCompactHeight ? 11 : 14.5, weight: .bold))
                            .tracking(0.1)
                            .foregroundStyle(isShiftHighlighted ? CoralTheme.shiftAmberBright : CoralTheme.shiftAmber)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .shadow(
                                color: isShiftHighlighted ? CoralTheme.shiftAmber.opacity(0.7) : .clear,
                                radius: 3
                            )
                    } else {
                        Color.clear
                    }
                }
                .frame(height: isCompactHeight ? 13 : 18)
            }

            Group {
                if isHelpInspectMode {
                    Button(action: onInspect) {
                        capLabel
                    }
                    .buttonStyle(capStyle)
                } else if let longPressAction {
                    DualActionKey(tapAction: action, longPressAction: longPressAction, style: capStyle) {
                        capLabel
                    }
                } else {
                    Button(action: action) { capLabel }
                        .buttonStyle(capStyle)
                }
            }
        }
    }

    private func capGradient(for style: KeypadKeyStyle) -> [Color] {
        switch style {
        case .digit:
            return [CoralTheme.digitCapTop, CoralTheme.digitCapMid, CoralTheme.digitCapBottom]
        case .function:
            return [CoralTheme.functionCapTop, CoralTheme.functionCapMid, CoralTheme.functionCapBottom]
        case .trig:
            return [CoralTheme.trigCapTop, CoralTheme.trigCapMid, CoralTheme.trigCapBottom]
        case .power:
            return [CoralTheme.powerCapTop, CoralTheme.powerCapMid, CoralTheme.powerCapBottom]
        case .memory:
            return [CoralTheme.memoryCapTop, CoralTheme.memoryCapMid, CoralTheme.memoryCapBottom]
        case .utility, .op:
            return [CoralTheme.operatorCapTop, CoralTheme.operatorCapMid, CoralTheme.operatorCapBottom]
        case .clear:
            return [CoralTheme.clearCapTop, CoralTheme.clearCapMid, CoralTheme.clearCapBottom]
        case .shift, .shiftActive:
            return [CoralTheme.shiftCapTop, CoralTheme.shiftCapMid, CoralTheme.shiftCapBottom]
        case .accent:
            return [CoralTheme.accentCapTop, CoralTheme.accentCapMid, CoralTheme.accentCapBottom]
        }
    }

    private func fontForStyle(_ style: KeypadKeyStyle) -> Font {
        switch style {
        case .digit: return .system(size: 23, weight: .semibold)
        case .op: return .system(size: 25, weight: .semibold)
        case .accent: return .system(size: 18, weight: .bold, design: .monospaced)
        case .utility, .clear: return .system(size: 17, weight: .semibold)
        case .function, .trig, .power, .memory: return .system(size: 17, weight: .semibold)
        case .shift, .shiftActive: return .system(size: 16, weight: .heavy)
        }
    }

    private func foregroundForStyle(_ style: KeypadKeyStyle) -> Color {
        switch style {
        case .digit:
            return CoralTheme.digitGlyph
        case .op, .utility:
            return CoralTheme.operatorGlyph
        case .clear:
            return CoralTheme.clearGlyph
        case .accent:
            return .white
        case .function:
            return CoralTheme.functionGlyph
        case .trig:
            return CoralTheme.trigGlyph
        case .power:
            return CoralTheme.powerGlyph
        case .memory:
            return CoralTheme.memoryGlyph
        case .shift, .shiftActive:
            return Color(red: 0.14, green: 0.08, blue: 0.01)
        }
    }
}

// MARK: - 3D Sculpted Mechanical Keycap Style

private struct HardwareKeycapStyle: ButtonStyle {
    let gradientColors: [Color]
    let cornerRadius: CGFloat
    let isLightCap: Bool
    let isColoredCap: Bool
    let shiftGlowActive: Bool

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let capShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let wellShape = RoundedRectangle(cornerRadius: cornerRadius + 1, style: .continuous)

        let topRimOpacity: Double = {
            if isLightCap { return pressed ? 0.35 : 0.85 }
            if isColoredCap { return pressed ? 0.18 : 0.42 }
            return pressed ? 0.08 : 0.24
        }()

        ZStack {
            // Recessed key well in the faceplate
            wellShape
                .fill(CoralTheme.keyWell)
                .padding(-0.75)

            // 3D sculpted keycap body
            configuration.label
                .background(
                    capShape
                        .fill(
                            LinearGradient(
                                colors: gradientColors,
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(
                            color: .black.opacity(isLightCap ? (pressed ? 0.10 : 0.28) : (pressed ? 0.25 : 0.72)),
                            radius: pressed ? 0.4 : 1.5,
                            x: 0,
                            y: pressed ? 0.4 : 1.8
                        )
                )
                // Crisp top specular bevel rim + bottom edge
                .overlay(
                    capShape
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(topRimOpacity),
                                    Color.white.opacity(isLightCap ? 0.15 : 0.04),
                                    Color.black.opacity(isLightCap ? 0.25 : 0.55)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.9
                        )
                )
                // Active amber rim when `2nd` is armed
                .overlay(
                    capShape
                        .strokeBorder(
                            shiftGlowActive ? CoralTheme.shiftAmberBright.opacity(0.85) : Color.clear,
                            lineWidth: 1.35
                        )
                )
                .offset(y: pressed ? 1.4 : 0)
                .brightness(pressed ? -0.05 : 0)
                .animation(.easeOut(duration: 0.05), value: pressed)
        }
    }
}

// MARK: - Dual Tap / Long-Press Key Wrapper

private struct DualActionKey<Label: View, Style: ButtonStyle>: View {
    let tapAction: () -> Void
    let longPressAction: () -> Void
    let style: Style
    @ViewBuilder let label: () -> Label

    @State private var suppressedTap = false

    var body: some View {
        Button {
            if suppressedTap {
                suppressedTap = false
                return
            }
            tapAction()
        } label: {
            label()
        }
        .buttonStyle(style)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.35)
                .onEnded { _ in
                    suppressedTap = true
                    longPressAction()
                }
        )
    }
}

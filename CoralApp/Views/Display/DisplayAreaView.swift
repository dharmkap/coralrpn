import SwiftUI
import CoralMath
import CoralEngine

struct DisplayAreaView: View {
    @Bindable var vm: CalculatorViewModel

    private var primaryInk: Color { CoralTheme.lcdPrimaryInk }
    private var secondaryInk: Color { CoralTheme.lcdSecondaryInk }
    private var mutedInk: Color { CoralTheme.lcdMutedInk }
    private var dividerColor: Color { CoralTheme.lcdDivider }
    private var chipFill: Color { CoralTheme.lcdChipFill }
    private var accentInk: Color { CoralTheme.lcdAccentInk }

    private var lcdGradientColors: [Color] {
        switch vm.lcdTint {
        case .warmIvory: return [CoralTheme.lcdBackgroundTop, CoralTheme.lcdBackgroundBottom]
        case .sageGreen: return [CoralTheme.lcdSageTop, CoralTheme.lcdSageBottom]
        }
    }

    var body: some View {
        VStack(spacing: 5) {
            topToolbar
                .padding(.horizontal, 10)
            displaySurface
        }
        .padding(.top, 2)
    }

    // MARK: - Minimal Top Toolbar

    private var topToolbar: some View {
        HStack(spacing: 8) {
            // Compact segmented RPN / ALG switch
            HStack(spacing: 0) {
                ForEach(InputMode.allCases, id: \.self) { mode in
                    let selected = vm.engine.inputMode == mode
                    Button {
                        if vm.isHelpInspectMode {
                            vm.inspectKey(primary: mode.rawValue, secondary: nil)
                        } else {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                vm.switchInputMode(to: mode)
                            }
                        }
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .tracking(0.5)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(
                                selected ? CoralTheme.digitKeyFill : Color.clear,
                                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                            )
                            .foregroundStyle(selected ? .primary : .secondary)
                            .shadow(color: selected ? .black.opacity(0.08) : .clear, radius: 1, y: 0.5)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .coralGlass(in: RoundedRectangle(cornerRadius: 9, style: .continuous), interactive: true)

            Spacer(minLength: 0)

            // Utility icons grouped in a floating Liquid Glass capsule
            HStack(spacing: 1) {
                Button {
                    vm.undo()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(vm.canUndo ? Color.primary : Color.secondary.opacity(0.35))
                        .frame(width: 30, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!vm.canUndo)
                .accessibilityLabel("Undo")

                toolbarIcon("clock.arrow.circlepath", label: "History") {
                    vm.activeSheet = .history
                }
                toolbarIcon("memorychip", label: "Variables & Memory") {
                    vm.activeSheet = .variables
                }
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        vm.toggleHelpInspectMode()
                    }
                } label: {
                    Image(systemName: vm.isHelpInspectMode ? "questionmark.circle.fill" : "questionmark.circle")
                        .font(.system(size: 15, weight: vm.isHelpInspectMode ? .semibold : .regular))
                        .foregroundStyle(vm.isHelpInspectMode ? Color.accentColor : .secondary)
                        .frame(width: 30, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Interactive Key Help")
                toolbarIcon("gearshape", label: "Settings") {
                    vm.activeSheet = .settings
                }
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .coralGlass(in: Capsule(), interactive: true)
        }
    }

    private func toolbarIcon(_ systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Precision Instrument Display Screen (OLED Dark or R47 Reflective LCD)

    private var displaySurface: some View {
        VStack(spacing: 0) {
            annunciatorBar
                .padding(.horizontal, 12)
                .padding(.top, 7)
                .padding(.bottom, 5)

            Rectangle()
                .fill(dividerColor)
                .frame(height: 0.75)

            ZStack(alignment: .topLeading) {
                VStack(alignment: .trailing, spacing: 2) {
                    if vm.engine.inputMode == .rpn {
                        rpnStackDisplay
                    } else {
                        algebraicDisplay
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)

                if vm.isRecordingMacro {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 7, height: 7)
                        Text("REC \(vm.recordingMacroName) (\(vm.recordedSteps.count))")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button("Save") {
                            vm.finishMacroRecording()
                        }
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.26), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        Button("Cancel") {
                            vm.cancelMacroRecording()
                        }
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .coralGlass(tint: Color.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 8, style: .continuous), interactive: true)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .transition(.opacity)
                } else if vm.isHelpInspectMode {
                    HStack(spacing: 8) {
                        Image(systemName: "questionmark.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Tap any key for help")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Button("Guide") {
                            vm.isHelpInspectMode = false
                            vm.activeSheet = .help
                        }
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                        Button("Done") {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                vm.isHelpInspectMode = false
                            }
                        }
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .coralGlass(tint: Color.accentColor.opacity(0.85), in: RoundedRectangle(cornerRadius: 8, style: .continuous), interactive: true)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .transition(.opacity)
                } else if let error = vm.engine.lastErrorMessage {
                    HStack(spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10, weight: .semibold))
                        Text(error)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .coralGlass(tint: Color.red.opacity(0.85), in: Capsule())
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                } else if let banner = vm.statusBannerText {
                    Text(banner)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(primaryInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .coralGlass(in: Capsule())
                        .padding(.horizontal, 12)
                        .padding(.top, 6)
                        .transition(.opacity)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 168, maxHeight: .infinity)
        .background(
            ZStack {
                LinearGradient(
                    colors: lcdGradientColors,
                    startPoint: .top,
                    endPoint: .bottom
                )
                // Subtle anti-glare sapphire cover-glass sheen
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.22),
                        Color.white.opacity(0.05),
                        Color.clear,
                        Color.black.opacity(0.05)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .allowsHitTesting(false)
            }
        )
        .overlay(alignment: .top) {
            VStack(spacing: 0) {
                Rectangle().fill(CoralTheme.lcdBezel).frame(height: 1.5)
                Rectangle().fill(Color.white.opacity(0.32)).frame(height: 0.75)
            }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(CoralTheme.lcdBezel).frame(height: 2)
        }
        .contentShape(Rectangle())
        .onLongPressGesture {
            vm.copyCurrentValue()
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 36, coordinateSpace: .local)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy) * 1.4 else { return }
                    if dx < -36 {
                        vm.perform(.backspace, feedback: .digit)
                    } else if dx > 36 {
                        if vm.engine.inputMode == .rpn {
                            vm.perform(.swapXY, feedback: .action)
                        } else {
                            vm.undo()
                        }
                    }
                }
        )
    }

    // MARK: - Integrated Annunciator Strip

    private var annunciatorBar: some View {
        HStack(spacing: 8) {
            annunciatorButton(
                vm.engine.angleMode.rawValue,
                helpKey: vm.engine.angleMode.rawValue,
                highlighted: false
            ) {
                vm.cycleAngleMode()
            }
            annunciatorButton(
                vm.engine.displayFormat.label,
                helpKey: "FMT_\(vm.formatKind.rawValue)",
                highlighted: false
            ) {
                vm.cycleDisplayFormat()
            }
            annunciatorButton(
                vm.engine.preferExact ? "EXACT" : "FLT",
                helpKey: vm.engine.preferExact ? "EXACT" : "DEC_MODE",
                highlighted: vm.currentValueHasExactForm
            ) {
                vm.toggleExactDecimal()
            }
            annunciatorButton(
                vm.engine.numberBase.label,
                helpKey: vm.engine.numberBase.label,
                highlighted: vm.engine.numberBase != .dec
            ) {
                vm.cycleNumberBase()
            }

            Spacer(minLength: 4)

            if vm.isSecondActive {
                Text("2ND")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(CoralTheme.lcdPrimaryInk)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(CoralTheme.shiftCapTop, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .transition(.opacity)
            } else {
                Text(vm.engine.inputMode == .rpn ? "STACK" : "EXPR")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.6)
                    .foregroundStyle(mutedInk)
            }
        }
    }

    private func annunciatorButton(_ text: String, helpKey: String, highlighted: Bool, action: @escaping () -> Void) -> some View {
        Button {
            if vm.isHelpInspectMode {
                vm.inspectKey(primary: helpKey, secondary: nil)
            } else {
                action()
            }
        } label: {
            Text(text)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(0.5)
                .foregroundStyle(highlighted ? accentInk : secondaryInk)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    highlighted ? accentInk.opacity(0.14) : chipFill,
                    in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - RPN Stack Display

    private var rpnStackDisplay: some View {
        let rows = vm.engine.rpn.displayLevelsTopToBottom
        return Group {
            if vm.engine.rpn.mode == .classic4 {
                VStack(spacing: 3) {
                    ForEach(rows, id: \.label) { row in
                        if row.isX {
                            Rectangle()
                                .fill(dividerColor)
                                .frame(height: 0.75)
                                .padding(.vertical, 2)
                        }
                        rpnRow(label: row.label, value: row.value, isX: row.isX)
                    }
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 3) {
                            ForEach(rows, id: \.label) { row in
                                if row.isX {
                                    Rectangle()
                                        .fill(dividerColor)
                                        .frame(height: 0.75)
                                        .padding(.vertical, 2)
                                }
                                rpnRow(label: row.label, value: row.value, isX: row.isX)
                                    .id(row.label)
                            }
                        }
                    }
                    .onChange(of: rows.count) {
                        withAnimation(.easeOut(duration: 0.15)) {
                            proxy.scrollTo("L1", anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    private func rpnRow(label: String, value: CalcValue, isX: Bool) -> some View {
        let rowContent = HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .font(.system(size: isX ? 11 : 10, weight: .bold, design: .monospaced))
                .foregroundStyle(isX ? accentInk : mutedInk)
                .frame(width: 22, alignment: .leading)

            Spacer(minLength: 4)

            if isX, let buffer = vm.engine.rpn.entryBuffer {
                let displayBuffer = vm.engine.numberBase == .dec ? buffer : (vm.engine.numberBase.prefix + buffer)
                HStack(spacing: 1) {
                    Text(displayBuffer)
                        .font(.system(size: vm.registerFontSize, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                        .foregroundStyle(primaryInk)
                    BlinkingCaret(height: vm.registerFontSize * 0.88, color: accentInk)
                }
            } else {
                MathPrettyView(
                    text: vm.engine.format(value),
                    fontSize: vm.registerFontSize,
                    weight: .medium,
                    color: isX ? primaryInk : secondaryInk
                )
            }
        }
        .contentShape(Rectangle())

        return Group {
            if isX {
                rowContent
                    .highPriorityGesture(
                        DragGesture(minimumDistance: 24)
                            .onEnded { gesture in
                                if gesture.translation.width < -28,
                                   abs(gesture.translation.width) > abs(gesture.translation.height) * 1.4 {
                                    vm.perform(.backspace, feedback: .digit)
                                }
                            }
                    )
                    .contextMenu {
                        Button {
                            vm.copyValue(value)
                        } label: {
                            Label("Copy Value", systemImage: "doc.on.doc")
                        }
                        Button {
                            vm.pasteFromClipboard()
                        } label: {
                            Label("Paste into X", systemImage: "doc.on.clipboard")
                        }
                        Button {
                            vm.storeValueToMemory(value)
                        } label: {
                            Label("Store to Memory (M)", systemImage: "memorychip")
                        }
                    }
            } else {
                Button {
                    vm.pullStackValueToX(value, label: label)
                } label: {
                    rowContent
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button {
                        vm.pullStackValueToX(value, label: label)
                    } label: {
                        Label("Pull \(label) to X", systemImage: "arrow.down.to.line")
                    }
                    Button {
                        vm.copyValue(value)
                    } label: {
                        Label("Copy \(label)", systemImage: "doc.on.doc")
                    }
                    Button {
                        vm.storeValueToMemory(value)
                    } label: {
                        Label("Store \(label) to Memory (M)", systemImage: "memorychip")
                    }
                }
            }
        }
    }

    // MARK: - Algebraic Expression Display

    private var algebraicDisplay: some View {
        VStack(alignment: .trailing, spacing: 6) {
            if !vm.engine.algebraic.lastExpression.isEmpty {
                MathPrettyView(
                    text: vm.engine.algebraic.lastExpression,
                    fontSize: 12,
                    weight: .regular,
                    color: secondaryInk
                )
            } else {
                Spacer(minLength: 14)
            }

            let around = vm.engine.algebraic.textAroundCursor
            HStack(spacing: 4) {
                Button { vm.perform(.cursorLeft, feedback: .digit) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(mutedInk)
                        .frame(width: 20, height: 28)
                }
                .buttonStyle(.plain)

                if vm.engine.algebraic.isEmpty {
                    MathPrettyView(
                        text: vm.engine.format(vm.engine.algebraic.ans),
                        fontSize: vm.registerFontSize,
                        weight: .medium,
                        color: primaryInk
                    )
                    .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    let exprSize = max(vm.registerFontSize - 2, 18)
                    GeometryReader { geo in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 0) {
                                Text(around.before)
                                    .font(.system(size: exprSize, weight: .medium, design: .monospaced))
                                    .foregroundStyle(primaryInk)
                                BlinkingCaret(height: exprSize * 0.92, color: accentInk)
                                Text(around.after)
                                    .font(.system(size: exprSize, weight: .medium, design: .monospaced))
                                    .foregroundStyle(primaryInk)
                            }
                            .frame(minWidth: geo.size.width, minHeight: geo.size.height, alignment: .trailing)
                        }
                        .defaultScrollAnchor(.trailing)
                    }
                    .frame(height: exprSize + 10)
                }

                Button { vm.perform(.cursorRight, feedback: .digit) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(mutedInk)
                        .frame(width: 20, height: 28)
                }
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { gesture in
                        if gesture.translation.width < -28,
                           abs(gesture.translation.width) > abs(gesture.translation.height) * 1.4 {
                            vm.perform(.backspace, feedback: .digit)
                        }
                    }
            )
            .contextMenu {
                Button {
                    vm.copyCurrentValue()
                } label: {
                    Label("Copy Value", systemImage: "doc.on.doc")
                }
                Button {
                    vm.pasteFromClipboard()
                } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                }
                Button {
                    vm.storeValueToMemory(vm.engine.currentValue)
                } label: {
                    Label("Store to Memory (M)", systemImage: "memorychip")
                }
            }

            Rectangle()
                .fill(dividerColor)
                .frame(height: 0.75)

            HStack {
                Text("ANS")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(0.5)
                    .foregroundStyle(mutedInk)
                Spacer()
                if let preview = vm.engine.algebraicLivePreviewText {
                    let ansSize = max(vm.registerFontSize - 4, 16)
                    HStack(spacing: 4) {
                        Text("=")
                            .font(.system(size: ansSize, weight: .semibold, design: .monospaced))
                            .foregroundStyle(accentInk)
                        MathPrettyView(
                            text: preview,
                            fontSize: ansSize,
                            weight: .semibold,
                            color: accentInk
                        )
                    }
                } else {
                    MathPrettyView(
                        text: vm.engine.format(vm.engine.algebraic.ans),
                        fontSize: max(vm.registerFontSize - 4, 16),
                        weight: .medium,
                        color: secondaryInk
                    )
                }
            }
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

private struct BlinkingCaret: View {
    let height: CGFloat
    let color: Color
    @State private var visible = true

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(width: 2, height: height)
            .opacity(visible ? 1 : 0.15)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                    visible.toggle()
                }
            }
    }
}

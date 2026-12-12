import SwiftUI
import CoralMath
import CoralEngine

struct GraphFunctionItem: Identifiable {
    let id = UUID()
    var expression: String
    var color: Color
    var isEnabled: Bool = true
}

struct GraphView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var tab = 0
    @State private var functions: [GraphFunctionItem] = [
        GraphFunctionItem(expression: "", color: .accentColor)
    ]
    @State private var xMin: Double = -8
    @State private var xMax: Double = 8
    @State private var yMin: Double = -5
    @State private var yMax: Double = 5
    @State private var traceX: Double? = nil
    @State private var dragStartBounds: (Double, Double, Double, Double)? = nil
    @State private var dragStartTranslation: CGSize = .zero
    @State private var pinchStartBounds: GraphViewport.Bounds? = nil

    // Solver state
    @State private var solverExpr = "x^2 - 2"
    @State private var solverA = "0"
    @State private var solverB = "3"
    @State private var solverX0 = "1"
    @State private var solverOutput: String = ""
    @State private var solverLastValue: Double? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mode", selection: $tab) {
                    Text("2D Graph").tag(0)
                    Text("Numerical Solver").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if tab == 0 {
                    graphTab
                } else {
                    solverTab
                }
            }
            .navigationTitle("Graphing & Solver")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            .onAppear {
                if DebugDemo.name == "graph",
                   functions.count == 1,
                   functions[0].expression.isEmpty {
                    functions = [
                        GraphFunctionItem(expression: "sin(x)", color: .accentColor),
                        GraphFunctionItem(expression: "0.25*x^2 - 1", color: .blue)
                    ]
                }
            }
            #endif
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .graph)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // MARK: - 2D Graph Tab

    private var graphTab: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topTrailing) {
                graphCanvas
                    .frame(height: 300)
                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)

                // Zoom controls
                HStack(spacing: 6) {
                    Button { zoom(factor: 0.7) } label: { Image(systemName: "plus.magnifyingglass") }
                    Button { zoom(factor: 1.4) } label: { Image(systemName: "minus.magnifyingglass") }
                    Button { resetViewport() } label: { Image(systemName: "arrow.counterclockwise") }
                }
                .font(.caption.weight(.semibold))
                .padding(8)
                .background(.ultraThinMaterial, in: Capsule())
                .padding(.trailing, 24)
                .padding(.top, 8)
            }

            if let tx = traceX, let first = functions.first(where: \.isEnabled) {
                let ty = evalExpr(first.expression, at: tx)
                HStack {
                    Text(String(format: "x = %.4f", tx))
                    Spacer()
                    Text(ty.isFinite ? String(format: "f₁(x) = %.4f", ty) : "undefined")
                        .foregroundStyle(Color.accentColor)
                }
                .font(.system(.caption, design: .monospaced).weight(.semibold))
                .padding(.horizontal, 18)
            }

            List {
                Section("Functions f(x)") {
                    ForEach(Array(functions.indices), id: \.self) { idx in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(functions[idx].color)
                                .frame(width: 10, height: 10)
                            Text("f\(subscriptDigit(idx + 1))(x) =")
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(.secondary)
                            TextField("e.g. sin(x)", text: $functions[idx].expression)
                                .font(.system(.body, design: .monospaced))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                            Toggle("", isOn: $functions[idx].isEnabled).labelsHidden()
                        }
                    }
                    .onDelete { offsets in
                        functions.remove(atOffsets: offsets)
                        if functions.isEmpty {
                            functions = [GraphFunctionItem(expression: "", color: .accentColor)]
                        }
                    }

                    HStack {
                        Button {
                            let palette: [Color] = [.accentColor, .blue, .green, .purple, .orange, .pink]
                            let col = palette[functions.count % palette.count]
                            functions.append(GraphFunctionItem(expression: "", color: col))
                        } label: {
                            Label("Add Function", systemImage: "plus.circle")
                        }
                        .buttonStyle(.borderless)

                        Spacer()

                        Menu {
                            Button("sin(x) & 0.25x² − 1") {
                                functions = [
                                    GraphFunctionItem(expression: "sin(x)", color: .accentColor),
                                    GraphFunctionItem(expression: "0.25*x^2 - 1", color: .blue)
                                ]
                            }
                            Button("sin(x) & cos(x)") {
                                functions = [
                                    GraphFunctionItem(expression: "sin(x)", color: .accentColor),
                                    GraphFunctionItem(expression: "cos(x)", color: .blue)
                                ]
                            }
                            Button("x³ − 3x (Cubic)") {
                                functions = [
                                    GraphFunctionItem(expression: "x^3 - 3*x", color: .accentColor)
                                ]
                            }
                            Divider()
                            Button("Clear All", role: .destructive) {
                                functions = [GraphFunctionItem(expression: "", color: .accentColor)]
                                traceX = nil
                            }
                        } label: {
                            Label("Examples", systemImage: "sparkles")
                        }
                    }
                }
            }
        }
    }

    private var graphCanvas: some View {
        let minX = xMin
        let maxX = xMax
        let minY = yMin
        let maxY = yMax
        return GeometryReader { geo in
            Canvas { ctx, size in
                let w = size.width
                let h = size.height

                func toScreenX(_ x: Double) -> CGFloat {
                    CGFloat((x - minX) / (maxX - minX)) * w
                }
                func toScreenY(_ y: Double) -> CGFloat {
                    h - CGFloat((y - minY) / (maxY - minY)) * h
                }

                // Grid lines
                let gridStepX = niceStep((xMax - xMin) / 6.0)
                let gridStepY = niceStep((yMax - yMin) / 6.0)
                var gx = ceil(xMin / gridStepX) * gridStepX
                while gx <= xMax {
                    let sx = toScreenX(gx)
                    var p = Path()
                    p.move(to: CGPoint(x: sx, y: 0))
                    p.addLine(to: CGPoint(x: sx, y: h))
                    ctx.stroke(p, with: .color(.secondary.opacity(0.18)), lineWidth: 0.7)
                    gx += gridStepX
                }
                var gy = ceil(yMin / gridStepY) * gridStepY
                while gy <= yMax {
                    let sy = toScreenY(gy)
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: sy))
                    p.addLine(to: CGPoint(x: w, y: sy))
                    ctx.stroke(p, with: .color(.secondary.opacity(0.18)), lineWidth: 0.7)
                    gy += gridStepY
                }

                // Axes
                let axisY = toScreenY(0)
                if axisY >= 0 && axisY <= h {
                    var p = Path()
                    p.move(to: CGPoint(x: 0, y: axisY))
                    p.addLine(to: CGPoint(x: w, y: axisY))
                    ctx.stroke(p, with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
                }
                let axisX = toScreenX(0)
                if axisX >= 0 && axisX <= w {
                    var p = Path()
                    p.move(to: CGPoint(x: axisX, y: 0))
                    p.addLine(to: CGPoint(x: axisX, y: h))
                    ctx.stroke(p, with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
                }

                // Plot enabled functions
                let samples = max(120, Int(w))
                for fn in functions where fn.isEnabled && !fn.expression.trimmingCharacters(in: .whitespaces).isEmpty {
                    let tokens = AlgebraicEvaluator.tokenize(fn.expression)
                    var path = Path()
                    var penDown = false
                    var prevSY: CGFloat = 0

                    for i in 0...samples {
                        let x = xMin + (xMax - xMin) * Double(i) / Double(samples)
                        let y = evalTokens(tokens, at: x)
                        if y.isFinite && abs(y) < 1e6 {
                            let sx = toScreenX(x)
                            let sy = toScreenY(y)
                            if penDown && abs(sy - prevSY) < h * 1.5 {
                                path.addLine(to: CGPoint(x: sx, y: sy))
                            } else {
                                path.move(to: CGPoint(x: sx, y: sy))
                                penDown = true
                            }
                            prevSY = sy
                        } else {
                            penDown = false
                        }
                    }
                    ctx.stroke(path, with: .color(fn.color), lineWidth: 2.2)
                }

                // Trace crosshair
                if let tx = traceX {
                    let sx = toScreenX(tx)
                    var line = Path()
                    line.move(to: CGPoint(x: sx, y: 0))
                    line.addLine(to: CGPoint(x: sx, y: h))
                    ctx.stroke(line, with: .color(.accentColor.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // While pinching the pinch owns the viewport; panning resumes from wherever it left it.
                        if pinchStartBounds != nil { dragStartBounds = nil; return }
                        if dragStartBounds == nil {
                            dragStartBounds = (xMin, xMax, yMin, yMax)
                            dragStartTranslation = value.translation
                        }
                        let tx = value.translation.width - dragStartTranslation.width
                        let ty = value.translation.height - dragStartTranslation.height
                        if abs(value.translation.width) < 3 && abs(value.translation.height) < 3 {
                            let x = xMin + (xMax - xMin) * Double(value.location.x / geo.size.width)
                            traceX = x
                        } else if let b = dragStartBounds {
                            let dx = -Double(tx / geo.size.width) * (b.1 - b.0)
                            let dy = Double(ty / geo.size.height) * (b.3 - b.2)
                            xMin = b.0 + dx; xMax = b.1 + dx
                            yMin = b.2 + dy; yMax = b.3 + dy
                        }
                    }
                    .onEnded { _ in dragStartBounds = nil }
            )
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        if pinchStartBounds == nil {
                            pinchStartBounds = GraphViewport.Bounds(xMin: xMin, xMax: xMax, yMin: yMin, yMax: yMax)
                        }
                        guard let start = pinchStartBounds else { return }
                        let b = GraphViewport.pinched(start, scale: value.magnification, anchor: value.startAnchor)
                        xMin = b.xMin; xMax = b.xMax; yMin = b.yMin; yMax = b.yMax
                    }
                    .onEnded { _ in pinchStartBounds = nil }
            )
        }
    }

    // MARK: - Numerical Solver Tab

    private var solverTab: some View {
        Form {
            Section("Function f(x)") {
                TextField("e.g. x^2 - 2", text: $solverExpr)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section("Interval / Point") {
                HStack {
                    Text("Lower bound a")
                    Spacer()
                    TextField("0", text: $solverA).multilineTextAlignment(.trailing).keyboardType(.numbersAndPunctuation)
                }
                HStack {
                    Text("Upper bound b")
                    Spacer()
                    TextField("3", text: $solverB).multilineTextAlignment(.trailing).keyboardType(.numbersAndPunctuation)
                }
                HStack {
                    Text("Derivative point x₀")
                    Spacer()
                    TextField("1", text: $solverX0).multilineTextAlignment(.trailing).keyboardType(.numbersAndPunctuation)
                }
            }

            Section("Compute") {
                Button("Find Roots f(x) = 0 in [a, b]") {
                    guard let a = Double(solverA), let b = Double(solverB), a < b else { return }
                    let tokens = AlgebraicEvaluator.tokenize(solverExpr)
                    let roots = NumericalCalculus.findRoots({ evalTokens(tokens, at: $0) }, in: a...b)
                    if roots.isEmpty {
                        solverOutput = "No roots found in [\(a), \(b)]"
                        solverLastValue = nil
                    } else {
                        solverOutput = roots.map { String(format: "x = %.8g", $0) }.joined(separator: "\n")
                        solverLastValue = roots.first
                    }
                }
                Button("Definite Integral ∫ₐᵇ f(x) dx") {
                    guard let a = Double(solverA), let b = Double(solverB) else { return }
                    let tokens = AlgebraicEvaluator.tokenize(solverExpr)
                    let val = NumericalCalculus.integrate({ evalTokens(tokens, at: $0) }, from: a, to: b)
                    solverOutput = String(format: "∫ f(x) dx = %.10g", val)
                    solverLastValue = val
                }
                Button("Derivative f'(x₀)") {
                    guard let x0 = Double(solverX0) else { return }
                    let tokens = AlgebraicEvaluator.tokenize(solverExpr)
                    let val = NumericalCalculus.derivative({ evalTokens(tokens, at: $0) }, at: x0)
                    solverOutput = String(format: "f'(\(x0)) = %.10g", val)
                    solverLastValue = val
                }
            }

            if !solverOutput.isEmpty {
                Section("Result") {
                    Text(solverOutput)
                        .font(.system(.body, design: .monospaced))
                    if let val = solverLastValue, val.isFinite {
                        Button("Push Result to Calculator") {
                            vm.perform(.pushValue(CalcValue(BigDecimal(val))))
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func evalExpr(_ expr: String, at x: Double) -> Double {
        evalTokens(AlgebraicEvaluator.tokenize(expr), at: x)
    }

    private func evalTokens(_ tokens: [ExprToken], at x: Double) -> Double {
        let vars: [String: CalcValue] = ["x": CalcValue(BigDecimal(x))]
        let res = AlgebraicEvaluator.evaluate(tokens: tokens, angleMode: .rad, variables: vars)
        return res.decimalValue?.doubleValue ?? .nan
    }

    private func zoom(factor: Double) {
        let cx = (xMin + xMax) / 2.0, rx = (xMax - xMin) / 2.0 * factor
        let cy = (yMin + yMax) / 2.0, ry = (yMax - yMin) / 2.0 * factor
        xMin = cx - rx; xMax = cx + rx
        yMin = cy - ry; yMax = cy + ry
    }

    private func resetViewport() {
        xMin = -8; xMax = 8; yMin = -5; yMax = 5; traceX = nil
    }

    private func niceStep(_ raw: Double) -> Double {
        let exp = pow(10.0, floor(log10(max(raw, 1e-9))))
        let frac = raw / exp
        if frac < 1.5 { return exp }
        if frac < 3.5 { return 2 * exp }
        if frac < 7.5 { return 5 * exp }
        return 10 * exp
    }

    private func subscriptDigit(_ n: Int) -> String {
        let map: [Character: Character] = [
            "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄",
            "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉"
        ]
        return String(String(n).map { map[$0] ?? $0 })
    }
}

/// Viewport math for the graph's pinch-to-zoom.
enum GraphViewport {
    struct Bounds: Equatable { var xMin, xMax, yMin, yMax: Double }

    /// `start` zoomed by `scale` (> 1 zooms in) about `anchor`, the pinch point as a fraction of the
    /// view (x from the left, y from the top), so the graph point under the fingers stays under them.
    /// Spans are kept between 1e-9 and 1e9 so a wild pinch can't collapse or overflow the axes.
    static func pinched(_ start: Bounds, scale: CGFloat, anchor: UnitPoint) -> Bounds {
        let k = Double(max(scale, 1e-6))
        let w = start.xMax - start.xMin, h = start.yMax - start.yMin
        let nw = min(max(w / k, 1e-9), 1e9), nh = min(max(h / k, 1e-9), 1e9)
        let ax = Double(anchor.x), ay = Double(anchor.y)
        let px = start.xMin + w * ax          // graph x under the fingers
        let py = start.yMax - h * ay          // graph y under the fingers (screen y runs down)
        return Bounds(xMin: px - nw * ax, xMax: px - nw * ax + nw,
                      yMin: py + nh * ay - nh, yMax: py + nh * ay)
    }
}

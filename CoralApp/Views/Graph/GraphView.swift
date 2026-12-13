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
    /// The result with π/2, √2, 1/3 in place of their decimals; nil when no result has such a form.
    @State private var solverExactOutput: String? = nil
    /// Decimal / Exact switch on the result, kept across Compute taps like the main display's S↔D.
    @State private var solverShowExact = false
    @State private var solverLastValue: Double? = nil
    /// nil: the first plotted function; -1: the custom expression; n: functions[n].
    @State private var solverSource: Int? = nil
    /// a and b as last filled from the graph's visible range; they follow the view until the user edits them.
    @State private var autoA = "0"
    @State private var autoB = "3"
    @State private var solverMarks: SolverMarks? = nil
    /// Bumped on every Compute tap, so the form scrolls to the result even when it reads the same as before.
    @State private var solveCount = 0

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
            .onChange(of: tab) { if tab == 1 { fillRangeIfUntouched() } }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                // POLY's Graph button: plot the polynomial it sent.
                if let expression = vm.pendingGraphExpression {
                    vm.pendingGraphExpression = nil
                    tab = 0
                    functions = [GraphFunctionItem(expression: expression, color: .accentColor)]
                }
            }
            #if DEBUG
            .onAppear {
                if DebugDemo.name == "graph" || DebugDemo.name == "graph_solver",
                   functions.count == 1,
                   functions[0].expression.isEmpty {
                    functions = [
                        GraphFunctionItem(expression: "sin(x)", color: .accentColor),
                        GraphFunctionItem(expression: "0.25*x^2 - 1", color: .blue)
                    ]
                    if DebugDemo.name == "graph_solver" {
                        tab = 1
                        useVisibleRange()
                        runSolver(.roots)
                    }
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
                        .accessibilityLabel("Zoom in")
                    Button { zoom(factor: 1.4) } label: { Image(systemName: "minus.magnifyingglass") }
                        .accessibilityLabel("Zoom out")
                    Button { resetViewport() } label: { Image(systemName: "arrow.counterclockwise") }
                        .accessibilityLabel("Reset view")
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

                let bounds = GraphViewport.Bounds(xMin: minX, xMax: maxX, yMin: minY, yMax: maxY)
                GraphDrawing.gridAndAxes(ctx, size: size, bounds)
                func toScreenX(_ x: Double) -> CGFloat { GraphDrawing.point(x, 0, size, bounds).x }

                // Plot enabled functions
                for fn in functions where fn.isEnabled && !fn.expression.trimmingCharacters(in: .whitespaces).isEmpty {
                    let tokens = AlgebraicEvaluator.tokenize(fn.expression)
                    let path = GraphDrawing.curve({ GraphMath.evaluate(tokens, at: $0) }, size: size, bounds, samples: max(120, Int(w)))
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
        ScrollViewReader { proxy in
        Form {
            Section("Function f(x)") {
                Picker("Solve", selection: Binding(get: { solverIndex ?? -1 }, set: { solverSource = $0; solverMarks = nil })) {
                    ForEach(namedFunctionIndices, id: \.self) { idx in
                        Text("f\(subscriptDigit(idx + 1))(x) = \(functions[idx].expression)").tag(idx)
                    }
                    Text("Custom").tag(-1)
                }
                if solverIndex == nil {
                    TextField("e.g. x^2 - 2", text: $solverExpr)
                        .font(.system(.body, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }

            Section {
                solverPlot
                    .listRowInsets(EdgeInsets())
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
                Button("Use Visible Range") { useVisibleRange() }
            }

            Section("Compute") {
                Button("Find Roots f(x) = 0 in [a, b]") { runSolver(.roots) }
                Button("Definite Integral ∫ₐᵇ f(x) dx") { runSolver(.integral) }
                Button("Derivative f'(x₀)") { runSolver(.derivative) }
            }

            if !solverOutput.isEmpty {
                Section("Result") {
                    let exact = solverShowExact ? solverExactOutput : nil
                    if solverExactOutput != nil {
                        Picker("Show result as", selection: $solverShowExact) {
                            Text("Decimal").tag(false)
                            Text("Exact").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                    Text(exact ?? solverOutput)
                        .font(.system(.body, design: .monospaced))
                        .id("solverResult")
                    if let val = solverLastValue, val.isFinite {
                        Button("Push Result to Calculator") {
                            vm.perform(.pushValue(.real(GraphMath.pushValue(val, exact: exact != nil))))
                            dismiss()
                        }
                    }
                }
            }
        }
        .onAppear { fillRangeIfUntouched() }
        // The result is below the Compute buttons, often off screen: bring it into view.
        .onChange(of: solveCount) {
            Task { @MainActor in withAnimation { proxy.scrollTo("solverResult", anchor: .center) } }
        }
        }
    }

    /// The chosen function over a, b and x₀, with the last result marked: roots as dots, the integral's
    /// area shaded, the tangent at x₀.
    private var solverPlot: some View {
        let expr = solverExpression
        let marks = solverMarks?.expression == expr ? solverMarks : nil
        let w = GraphMath.solverWindow(expression: expr, a: solverA, b: solverB, x0: solverX0, fallback: (xMin, xMax),
                                       roots: marks?.roots ?? [])
        let bounds = GraphViewport.Bounds(xMin: w.xMin, xMax: w.xMax, yMin: w.yMin, yMax: w.yMax)
        let color = solverColor
        return Canvas { ctx, size in
            let tokens = AlgebraicEvaluator.tokenize(expr)
            let f = { (x: Double) in GraphMath.evaluate(tokens, at: x) }
            let pt = { (x: Double, y: Double) in GraphDrawing.point(x, y, size, bounds) }
            GraphDrawing.gridAndAxes(ctx, size: size, bounds)
            if let m = marks, m.op == .integral, let a = m.a, let b = m.b {
                let span = bounds.yMax - bounds.yMin
                var area = Path()
                area.move(to: pt(min(a, b), 0))
                for i in 0...160 {
                    let x = min(a, b) + abs(b - a) * Double(i) / 160
                    let y = f(x)
                    if y.isFinite { area.addLine(to: pt(x, min(max(y, bounds.yMin - span), bounds.yMax + span))) }
                }
                area.addLine(to: pt(max(a, b), 0))
                area.closeSubpath()
                ctx.fill(area, with: .color(color.opacity(0.25)))
            }
            ctx.stroke(GraphDrawing.curve(f, size: size, bounds, samples: max(120, Int(size.width))), with: .color(color), lineWidth: 2.2)
            if let m = marks, m.op == .derivative, let x0 = m.x0, let slope = m.value, slope.isFinite, case let y0 = f(x0), y0.isFinite {
                var tangent = Path()
                tangent.move(to: pt(bounds.xMin, y0 + slope * (bounds.xMin - x0)))
                tangent.addLine(to: pt(bounds.xMax, y0 + slope * (bounds.xMax - x0)))
                ctx.stroke(tangent, with: .color(.orange), style: StrokeStyle(lineWidth: 1.6, dash: [6, 4]))
                GraphDrawing.dot(ctx, at: pt(x0, y0), color: .orange)
            }
            for root in marks?.roots ?? [] {
                GraphDrawing.dot(ctx, at: pt(root, 0), color: color)
            }
        }
        .frame(height: 200)
        .background(Color(.secondarySystemBackground))
        .accessibilityElement()
        .accessibilityLabel("Plot of \(expr)")
        .accessibilityValue(solverOutput)
    }

    private var namedFunctionIndices: [Int] {
        functions.indices.filter { !functions[$0].expression.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    /// The plotted function the solver works on, or nil for the custom expression.
    private var solverIndex: Int? {
        if solverSource == -1 { return nil }
        if let s = solverSource, namedFunctionIndices.contains(s) { return s }
        return namedFunctionIndices.first
    }

    private var solverExpression: String { solverIndex.map { functions[$0].expression } ?? solverExpr }
    private var solverColor: Color { solverIndex.map { functions[$0].color } ?? .accentColor }

    private func useVisibleRange() {
        solverA = GraphMath.rangeText(xMin)
        solverB = GraphMath.rangeText(xMax)
        autoA = solverA
        autoB = solverB
    }

    private func fillRangeIfUntouched() {
        if solverA == autoA && solverB == autoB { useVisibleRange() }
    }

    // MARK: - Helpers

    /// The shared GraphMath (CoralEngine) does the work, as in the Android app.
    private func runSolver(_ op: GraphMath.SolverOperation) {
        let expr = solverExpression
        guard let r = GraphMath.solveWithExact(op, expression: expr, a: solverA, b: solverB, x0: solverX0) else { return }
        solverOutput = r.output
        solverExactOutput = r.exactOutput
        solverLastValue = r.value
        solverMarks = SolverMarks(op: op, expression: expr, roots: r.roots, a: Double(solverA), b: Double(solverB),
                                  x0: Double(solverX0), value: r.value)
        solveCount += 1
    }

    private func evalExpr(_ expr: String, at x: Double) -> Double {
        GraphMath.evaluate(expr, at: x)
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

/// The solver's last result, for marking on its plot.
struct SolverMarks {
    var op: GraphMath.SolverOperation
    var expression: String
    var roots: [Double]
    var a, b, x0: Double?
    var value: Double?
}

/// Drawing shared by the graph and the solver's plot.
enum GraphDrawing {
    static func point(_ x: Double, _ y: Double, _ size: CGSize, _ b: GraphViewport.Bounds) -> CGPoint {
        CGPoint(x: CGFloat((x - b.xMin) / (b.xMax - b.xMin)) * size.width,
                y: size.height - CGFloat((y - b.yMin) / (b.yMax - b.yMin)) * size.height)
    }

    static func gridAndAxes(_ ctx: GraphicsContext, size: CGSize, _ b: GraphViewport.Bounds) {
        let w = size.width, h = size.height
        let stepX = niceStep((b.xMax - b.xMin) / 6.0), stepY = niceStep((b.yMax - b.yMin) / 6.0)
        var gx = ceil(b.xMin / stepX) * stepX
        while gx <= b.xMax {
            let sx = point(gx, 0, size, b).x
            var p = Path()
            p.move(to: CGPoint(x: sx, y: 0))
            p.addLine(to: CGPoint(x: sx, y: h))
            ctx.stroke(p, with: .color(.secondary.opacity(0.18)), lineWidth: 0.7)
            gx += stepX
        }
        var gy = ceil(b.yMin / stepY) * stepY
        while gy <= b.yMax {
            let sy = point(0, gy, size, b).y
            var p = Path()
            p.move(to: CGPoint(x: 0, y: sy))
            p.addLine(to: CGPoint(x: w, y: sy))
            ctx.stroke(p, with: .color(.secondary.opacity(0.18)), lineWidth: 0.7)
            gy += stepY
        }
        let origin = point(0, 0, size, b)
        if origin.y >= 0 && origin.y <= h {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: origin.y))
            p.addLine(to: CGPoint(x: w, y: origin.y))
            ctx.stroke(p, with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
        }
        if origin.x >= 0 && origin.x <= w {
            var p = Path()
            p.move(to: CGPoint(x: origin.x, y: 0))
            p.addLine(to: CGPoint(x: origin.x, y: h))
            ctx.stroke(p, with: .color(.primary.opacity(0.5)), lineWidth: 1.2)
        }
    }

    /// f over the window, lifting the pen where it's undefined or jumps (asymptotes).
    static func curve(_ f: (Double) -> Double, size: CGSize, _ b: GraphViewport.Bounds, samples: Int) -> Path {
        var path = Path()
        var penDown = false
        var prevSY: CGFloat = 0
        for i in 0...samples {
            let x = b.xMin + (b.xMax - b.xMin) * Double(i) / Double(samples)
            let y = f(x)
            if y.isFinite && abs(y) < 1e6 {
                let p = point(x, y, size, b)
                if penDown && abs(p.y - prevSY) < size.height * 1.5 { path.addLine(to: p) } else { path.move(to: p); penDown = true }
                prevSY = p.y
            } else {
                penDown = false
            }
        }
        return path
    }

    static func dot(_ ctx: GraphicsContext, at p: CGPoint, color: Color) {
        let r: CGFloat = 5
        let circle = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
        ctx.fill(circle, with: .color(color))
        ctx.stroke(circle, with: .color(.white), lineWidth: 1.5)
    }

    static func niceStep(_ raw: Double) -> Double {
        let exp = pow(10.0, floor(log10(max(raw, 1e-9))))
        let frac = raw / exp
        if frac < 1.5 { return exp }
        if frac < 3.5 { return 2 * exp }
        if frac < 7.5 { return 5 * exp }
        return 10 * exp
    }
}

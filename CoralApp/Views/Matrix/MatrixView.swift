import SwiftUI
import CoralMath
import CoralEngine

struct MatrixView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var rowsA = 2
    @State private var colsA = 2
    @State private var gridA: [[String]] = [["1", "2"], ["3", "4"]]

    @State private var rowsB = 2
    @State private var colsB = 2
    @State private var gridB: [[String]] = [["5", "6"], ["7", "8"]]

    @State private var editingTarget = 0 // 0 = A, 1 = B
    @State private var resultText: String = ""
    @State private var lastResultValue: CalcValue? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack(spacing: 8) {
                        Picker("Matrix", selection: $editingTarget) {
                            Text("Matrix A").tag(0)
                            Text("Matrix B").tag(1)
                        }
                        .pickerStyle(.segmented)

                        Button(action: swapAB) {
                            Label("A ⇄ B", systemImage: "arrow.left.arrow.right")
                                .labelStyle(.iconOnly)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityLabel("Swap matrices A and B")
                    }

                    dimensionControls
                    matrixGridEditor

                    // Operations
                    VStack(spacing: 8) {
                        Text("Operations")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                            opBtn("det(A)") { runDet() }
                            opBtn("A⁻¹") { runInv() }
                            opBtn("RREF(A)") { runRREF() }
                            opBtn("Aᵀ") { runTranspose() }
                            opBtn("A + B") { runBinary(.add) }
                            opBtn("A − B") { runBinary(.sub) }
                            opBtn("A × B") { runBinary(.mul) }
                            opBtn("Ax = B") { runSolve() }
                            opBtn("A · B") { runDot() }
                            opBtn("A ×₃ B") { runCross() }
                            opBtn("‖A‖") { runNorm() }
                            opBtn("tr(A)") { runTrace() }
                        }
                    }

                    if !resultText.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Result")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let val = lastResultValue {
                                    Button("Push to Calculator") {
                                        vm.perform(.pushValue(val))
                                        dismiss()
                                    }
                                    .font(.caption.weight(.semibold))
                                    .buttonStyle(.borderedProminent)
                                    .controlSize(.small)
                                }
                            }
                            Text(resultText)
                                .font(.system(.body, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Matrices & Vectors")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .matrix)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var dimensionControls: some View {
        let rowsBinding = editingTarget == 0 ? $rowsA : $rowsB
        let colsBinding = editingTarget == 0 ? $colsA : $colsB
        return HStack {
            Stepper("Rows: \(rowsBinding.wrappedValue)", value: rowsBinding, in: 1...4)
                .onChange(of: rowsBinding.wrappedValue) { resizeActiveGrid() }
            Stepper("Cols: \(colsBinding.wrappedValue)", value: colsBinding, in: 1...4)
                .onChange(of: colsBinding.wrappedValue) { resizeActiveGrid() }
        }
        .font(.caption)
    }

    private var matrixGridEditor: some View {
        let rCount = editingTarget == 0 ? rowsA : rowsB
        let cCount = editingTarget == 0 ? colsA : colsB
        return VStack(spacing: 6) {
            ForEach(0..<rCount, id: \.self) { r in
                HStack(spacing: 6) {
                    ForEach(0..<cCount, id: \.self) { c in
                        TextField("0", text: cellBinding(r: r, c: c))
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.center)
                            .font(.system(.body, design: .monospaced))
                            .padding(.vertical, 8)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
    }

    private func cellBinding(r: Int, c: Int) -> Binding<String> {
        Binding(
            get: {
                let grid = editingTarget == 0 ? gridA : gridB
                guard r < grid.count, c < grid[r].count else { return "0" }
                return grid[r][c]
            },
            set: { newVal in
                if editingTarget == 0 {
                    if r < gridA.count && c < gridA[r].count { gridA[r][c] = newVal }
                } else {
                    if r < gridB.count && c < gridB[r].count { gridB[r][c] = newVal }
                }
            }
        )
    }

    private func swapAB() {
        swap(&gridA, &gridB)
        swap(&rowsA, &rowsB)
        swap(&colsA, &colsB)
    }

    private func resizeActiveGrid() {
        func resize(_ grid: inout [[String]], rows: Int, cols: Int) {
            var next = Array(repeating: Array(repeating: "0", count: cols), count: rows)
            for r in 0..<min(rows, grid.count) {
                for c in 0..<min(cols, grid[r].count) {
                    next[r][c] = grid[r][c]
                }
            }
            grid = next
        }
        if editingTarget == 0 { resize(&gridA, rows: rowsA, cols: colsA) }
        else { resize(&gridB, rows: rowsB, cols: colsB) }
    }

    private func parseMatrix(_ grid: [[String]]) -> MatrixValue? {
        let parsed = grid.map { row in row.map { BigDecimal($0.trimmingCharacters(in: .whitespaces)) ?? .zero } }
        return MatrixValue(elements: parsed)
    }

    private func opBtn(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .foregroundStyle(Color.accentColor)
        }
        .buttonStyle(.plain)
    }

    private enum MatBinOp { case add, sub, mul }

    private func setResult(_ val: CalcValue?) {
        guard let val else {
            lastResultValue = nil
            resultText = "Dimension mismatch or singular matrix"
            return
        }
        lastResultValue = val
        resultText = vm.engine.format(val)
    }

    private func runDet() {
        guard let a = parseMatrix(gridA), let d = a.determinant() else { setResult(nil); return }
        setResult(.real(ExactReal(d)))
    }

    private func runInv() {
        guard let a = parseMatrix(gridA), let inv = a.inverse() else { setResult(nil); return }
        setResult(.matrix(inv))
    }

    private func runRREF() {
        guard let a = parseMatrix(gridA) else { setResult(nil); return }
        setResult(.matrix(a.rref()))
    }

    private func runTranspose() {
        guard let a = parseMatrix(gridA) else { setResult(nil); return }
        setResult(.matrix(a.transposed()))
    }

    private func runNorm() {
        guard let a = parseMatrix(gridA) else { setResult(nil); return }
        setResult(.real(ExactReal(a.norm())))
    }

    private func runTrace() {
        guard let a = parseMatrix(gridA), let t = a.trace() else { setResult(nil); return }
        setResult(.real(ExactReal(t)))
    }

    private func runBinary(_ op: MatBinOp) {
        guard let a = parseMatrix(gridA), let b = parseMatrix(gridB) else { setResult(nil); return }
        switch op {
        case .add: setResult((a + b).map { .matrix($0) })
        case .sub: setResult((a - b).map { .matrix($0) })
        case .mul: setResult((a * b).map { .matrix($0) })
        }
    }

    private func runSolve() {
        guard let a = parseMatrix(gridA), let b = parseMatrix(gridB), let sol = a.solve(b: b) else { setResult(nil); return }
        setResult(.matrix(sol))
    }

    private func runDot() {
        guard let a = parseMatrix(gridA), let b = parseMatrix(gridB), let d = MatrixValue.dot(a, b) else { setResult(nil); return }
        setResult(.real(ExactReal(d)))
    }

    private func runCross() {
        guard let a = parseMatrix(gridA), let b = parseMatrix(gridB), let c = MatrixValue.cross(a, b) else { setResult(nil); return }
        setResult(.matrix(c))
    }
}

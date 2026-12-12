import SwiftUI
import CoralMath
import CoralEngine

struct FinanceSolverView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var tab = 0 // 0 = TVM, 1 = Polynomial

    // TVM state
    @State private var nText = "360"
    @State private var iyText = "6.5"
    @State private var pvText = "400000"
    @State private var pmtText = "-2528.27"
    @State private var fvText = "0"
    @State private var periodsPerYear = 12
    @State private var beginMode = false
    @State private var tvmStatus = ""

    // Polynomial state
    @State private var polyDegree = 2 // 2 = Quadratic, 3 = Cubic
    @State private var coeffA = "1"
    @State private var coeffB = "-3"
    @State private var coeffC = "2"
    @State private var coeffD = "0"
    @State private var polyRoots: [CalcValue] = []
    @State private var polyError: String? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Solver", selection: $tab) {
                    Text("TVM Finance").tag(0)
                    Text("Polynomial").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if tab == 0 {
                    tvmTab
                } else {
                    polynomialTab
                }
            }
            .navigationTitle("Finance & Polynomial")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .finance)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    // MARK: - TVM Financial Solver

    private var tvmTab: some View {
        Form {
            Section("Time Value of Money") {
                tvmRow(label: "N", subtitle: "Periods", text: $nText) { solveN() }
                tvmRow(label: "I/Y", subtitle: "Annual %", text: $iyText) { solveIY() }
                tvmRow(label: "PV", subtitle: "Present Val", text: $pvText) { solvePV() }
                tvmRow(label: "PMT", subtitle: "Payment", text: $pmtText) { solvePMT() }
                tvmRow(label: "FV", subtitle: "Future Val", text: $fvText) { solveFV() }
            }

            Section("Compounding") {
                Picker("Payments / Year", selection: $periodsPerYear) {
                    Text("1 (Annual)").tag(1)
                    Text("4 (Quarterly)").tag(4)
                    Text("12 (Monthly)").tag(12)
                }
                Toggle("Begin of Period (BGN)", isOn: $beginMode)
            }

            if !tvmStatus.isEmpty {
                Section("Result") {
                    Text(tvmStatus)
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
    }

    private func tvmRow(label: String, subtitle: String, text: Binding<String>, onSolve: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(label)
                    .font(.system(.headline, design: .monospaced))
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 64, alignment: .leading)

            TextField("0", text: text)
                .keyboardType(.numbersAndPunctuation)
                .font(.system(.body, design: .monospaced))
                .multilineTextAlignment(.trailing)

            Button("Solve") {
                onSolve()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)

            Button {
                if let d = Double(text.wrappedValue.trimmingCharacters(in: .whitespaces)) {
                    vm.perform(.pushValue(.real(ExactReal(BigDecimal(d)))))
                    dismiss()
                }
            } label: {
                Image(systemName: "arrow.up.right.square")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Push \(label) to stack")
        }
    }

    /// Solves one field with the shared TVMSolver (CoralEngine), as the Android app does.
    private func solve(_ unknown: TVMSolver.Unknown) {
        let answer = TVMSolver.solve(unknown, n: nText, iy: iyText, pv: pvText, pmt: pmtText, fv: fvText,
                                     periodsPerYear: periodsPerYear, begin: beginMode)
        tvmStatus = answer.status
        guard let text = answer.text else { return }
        switch unknown {
        case .n: nText = text
        case .iy: iyText = text
        case .pv: pvText = text
        case .pmt: pmtText = text
        case .fv: fvText = text
        }
    }

    private func solvePV() { solve(.pv) }
    private func solveFV() { solve(.fv) }
    private func solvePMT() { solve(.pmt) }
    private func solveN() { solve(.n) }
    private func solveIY() { solve(.iy) }

    // MARK: - Polynomial Root Solver (Quadratic & Cubic, Real + Complex Roots)

    private var polynomialTab: some View {
        Form {
            Section("Degree") {
                Picker("Equation", selection: $polyDegree) {
                    Text("Quadratic (ax² + bx + c)").tag(2)
                    Text("Cubic (ax³ + bx² + cx + d)").tag(3)
                }
                .pickerStyle(.segmented)
            }

            Section("Coefficients") {
                coeffRow("a", text: $coeffA)
                coeffRow("b", text: $coeffB)
                coeffRow("c", text: $coeffC)
                if polyDegree == 3 {
                    coeffRow("d", text: $coeffD)
                }
                Button("Solve Roots") {
                    solvePolynomial()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
            }

            if let err = polyError {
                Section("Error") {
                    Text(err).foregroundStyle(.red)
                }
            }

            if !polyRoots.isEmpty {
                Section("Roots") {
                    ForEach(Array(polyRoots.enumerated()), id: \.offset) { idx, root in
                        HStack {
                            Text("x\(idx + 1) =")
                                .font(.system(.subheadline, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Text(vm.engine.format(root))
                                .font(.system(.body, design: .monospaced))
                            Spacer()
                            Button("Push") {
                                vm.perform(.pushValue(root))
                                dismiss()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }
            }
        }
    }

    private func coeffRow(_ name: String, text: Binding<String>) -> some View {
        HStack {
            Text("\(name) =")
                .font(.system(.headline, design: .monospaced))
                .frame(width: 36, alignment: .leading)
            TextField("0", text: text)
                .keyboardType(.numbersAndPunctuation)
                .font(.system(.body, design: .monospaced))
                .multilineTextAlignment(.trailing)
        }
    }

    private func solvePolynomial() {
        switch PolynomialSolver.roots(degree: polyDegree, a: coeffA, b: coeffB, c: coeffC, d: coeffD) {
        case .success(let roots):
            polyError = nil
            polyRoots = roots
        case .failure(let error):
            polyError = error.message
            polyRoots = []
        }
    }
}

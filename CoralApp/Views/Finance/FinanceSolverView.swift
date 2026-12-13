import SwiftUI
import CoralMath
import CoralEngine

struct FinanceSolverView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    // TVM state
    @State private var nText = "360"
    @State private var iyText = "6.5"
    @State private var pvText = "400000"
    @State private var pmtText = "-2528.27"
    @State private var fvText = "0"
    @State private var periodsPerYear = 12
    @State private var beginMode = false
    @State private var tvmStatus = ""

    var body: some View {
        NavigationStack {
            tvmTab
            .navigationTitle("Finance (TVM)")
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
}

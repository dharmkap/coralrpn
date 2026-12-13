import SwiftUI
import CoralMath
import CoralEngine

/// POLY: quadratic and cubic roots (real and complex), with Push to the stack and Graph to GRAPH.
struct PolynomialView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    // The last entry is kept (also across launches), so reopening POLY after Push or Graph shows it again.
    @AppStorage("coral.poly.degree") private var degree = 2 // 2 = Quadratic, 3 = Cubic
    @AppStorage("coral.poly.a") private var coeffA = "1"
    @AppStorage("coral.poly.b") private var coeffB = "-3"
    @AppStorage("coral.poly.c") private var coeffC = "2"
    @AppStorage("coral.poly.d") private var coeffD = "0"
    @State private var roots: [CalcValue] = []
    @State private var error: String? = nil

    private var graphExpression: String? {
        PolynomialSolver.graphExpression(degree: degree, a: coeffA, b: coeffB, c: coeffC, d: coeffD)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Equation", selection: $degree) {
                        Text("Quadratic").tag(2)
                        Text("Cubic").tag(3)
                    }
                    .pickerStyle(.segmented)
                    Text(degree == 2 ? "ax² + bx + c = 0" : "ax³ + bx² + cx + d = 0")
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Section("Coefficients") {
                    coeffRow("a", text: $coeffA)
                    coeffRow("b", text: $coeffB)
                    coeffRow("c", text: $coeffC)
                    if degree == 3 {
                        coeffRow("d", text: $coeffD)
                    }
                    HStack {
                        Button("Solve Roots") { solve() }
                            .buttonStyle(.borderedProminent)
                            .frame(maxWidth: .infinity)
                        Button {
                            guard let expression = graphExpression else { return }
                            // Swapping the sheet presents GRAPH; dismiss() here would race it.
                            vm.pendingGraphExpression = expression
                            vm.activeSheet = .graph
                        } label: {
                            Label("Graph", systemImage: "waveform.path.ecg")
                        }
                        .buttonStyle(.bordered)
                        .disabled(graphExpression == nil)
                        .accessibilityHint("Plots the polynomial in GRAPH")
                    }
                }

                if let error {
                    Section("Error") {
                        Text(error).foregroundStyle(.red)
                    }
                }

                if !roots.isEmpty {
                    Section("Roots") {
                        ForEach(Array(roots.enumerated()), id: \.offset) { idx, root in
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
            .navigationTitle("Polynomial")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: degree) { roots = []; error = nil }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .poly)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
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

    private func solve() {
        switch PolynomialSolver.roots(degree: degree, a: coeffA, b: coeffB, c: coeffC, d: coeffD) {
        case .success(let found):
            error = nil
            roots = found
        case .failure(let failure):
            error = failure.message
            roots = []
        }
    }
}

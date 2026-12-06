import SwiftUI
import CoralMath
import CoralEngine

struct StatsView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var tab = 0
    @State private var xInput = "1, 2, 3, 4, 5"
    @State private var yInput = "2.1, 3.9, 6.2, 8.0, 9.8"
    @State private var regressionKind: RegressionKind = .linear

    // Distribution inputs
    @State private var distKind = 0 // 0=Normal, 1=Binomial, 2=Poisson
    @State private var distX = "1.96"
    @State private var distParam1 = "0"   // mean / n / lambda
    @State private var distParam2 = "1"   // stdDev / p

    private func parseList(_ s: String) -> [Double] {
        s.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\n" })
            .compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mode", selection: $tab) {
                    Text("Data & Fit").tag(0)
                    Text("Distributions").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)

                if tab == 0 {
                    dataAndRegressionTab
                } else {
                    distributionsTab
                }
            }
            .navigationTitle("Statistics & Probability")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    WorkspaceHelpButton(topic: .stats)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var dataAndRegressionTab: some View {
        let xs = parseList(xInput)
        let ys = parseList(yInput)
        let statsX = StatisticsEngine.oneVar(xs)
        let reg = StatisticsEngine.regression(regressionKind, xs: xs, ys: ys)

        return Form {
            Section("Data Lists (comma-separated)") {
                VStack(alignment: .leading) {
                    Text("X values").font(.caption).foregroundStyle(.secondary)
                    TextField("1, 2, 3, 4, 5", text: $xInput)
                        .font(.system(.body, design: .monospaced))
                }
                VStack(alignment: .leading) {
                    Text("Y values (for 2-var regression)").font(.caption).foregroundStyle(.secondary)
                    TextField("2.1, 3.9, 6.2, 8.0, 9.8", text: $yInput)
                        .font(.system(.body, design: .monospaced))
                }
            }

            if let s = statsX {
                Section("1-Variable Summary (X)") {
                    statRow("n", "\(s.count)")
                    statRow("Mean (x̄)", fmt(s.mean), pushValue: s.mean)
                    statRow("Sample σ (sₓ)", fmt(s.sampleStdDev), pushValue: s.sampleStdDev)
                    statRow("Pop σ (σₓ)", fmt(s.populationStdDev), pushValue: s.populationStdDev)
                    statRow("Min / Median / Max", "\(fmt(s.min)) / \(fmt(s.median)) / \(fmt(s.max))")
                    statRow("Q1 / Q3 / IQR", "\(fmt(s.q1)) / \(fmt(s.q3)) / \(fmt(s.iqr))")
                }
            }

            Section("Regression") {
                Picker("Model", selection: $regressionKind) {
                    ForEach(RegressionKind.allCases) { kind in
                        Text(kind.rawValue).tag(kind)
                    }
                }
                if let r = reg {
                    statRow("Equation", r.equation)
                    statRow("R²", fmt(r.rSquared), pushValue: r.rSquared)
                } else {
                    Text("Provide matching X & Y lists (positive values for log/exp/power).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var distributionsTab: some View {
        Form {
            Section("Distribution") {
                Picker("Type", selection: $distKind) {
                    Text("Normal").tag(0)
                    Text("Binomial").tag(1)
                    Text("Poisson").tag(2)
                }
                .pickerStyle(.segmented)

                HStack {
                    Text(distKind == 0 ? "x" : "k")
                    Spacer()
                    TextField("Value", text: $distX)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
                HStack {
                    Text(distKind == 0 ? "Mean (μ)" : (distKind == 1 ? "Trials (n)" : "Rate (λ)"))
                    Spacer()
                    TextField("Param 1", text: $distParam1)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numbersAndPunctuation)
                }
                if distKind != 2 {
                    HStack {
                        Text(distKind == 0 ? "Std Dev (σ)" : "Prob (p)")
                        Spacer()
                        TextField("Param 2", text: $distParam2)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numbersAndPunctuation)
                    }
                }
            }

            Section("Results") {
                if distKind == 0, let x = Double(distX), let mu = Double(distParam1), let sig = Double(distParam2), sig > 0 {
                    let pdf = StatisticsEngine.normalPDF(x: x, mean: mu, stdDev: sig)
                    let cdf = StatisticsEngine.normalCDF(x: x, mean: mu, stdDev: sig)
                    statRow("PDF f(x)", fmt(pdf), pushValue: pdf)
                    statRow("CDF P(X ≤ x)", fmt(cdf), pushValue: cdf)
                    statRow("Upper Tail P(X > x)", fmt(1 - cdf), pushValue: 1 - cdf)
                } else if distKind == 1, let k = Int(distX), let n = Int(distParam1), let p = Double(distParam2) {
                    let pmf = StatisticsEngine.binomialPMF(k: k, n: n, p: p)
                    let cdf = StatisticsEngine.binomialCDF(k: k, n: n, p: p)
                    statRow("PMF P(X = k)", fmt(pmf), pushValue: pmf)
                    statRow("CDF P(X ≤ k)", fmt(cdf), pushValue: cdf)
                } else if distKind == 2, let k = Int(distX), let lam = Double(distParam1), lam > 0 {
                    let pmf = StatisticsEngine.poissonPMF(k: k, lambda: lam)
                    let cdf = StatisticsEngine.poissonCDF(k: k, lambda: lam)
                    statRow("PMF P(X = k)", fmt(pmf), pushValue: pmf)
                    statRow("CDF P(X ≤ k)", fmt(cdf), pushValue: cdf)
                } else {
                    Text("Enter valid numeric parameters.").foregroundStyle(.secondary)
                }
            }
        }
    }

    private func fmt(_ d: Double) -> String {
        String(format: "%.6g", d)
    }

    private func statRow(_ label: String, _ value: String, pushValue: Double? = nil) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
            if let v = pushValue, v.isFinite {
                Button {
                    vm.perform(.pushValue(CalcValue(BigDecimal(v))))
                    dismiss()
                } label: {
                    Image(systemName: "arrow.up.forward.square")
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

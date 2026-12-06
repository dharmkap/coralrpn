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

    // MARK: - TVM Financial Solver (HP-12C Style)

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

    private var tvmRate: Double {
        (Double(iyText) ?? 0) / 100.0 / Double(periodsPerYear)
    }

    private func solvePV() {
        let n = Double(nText) ?? 0
        let i = tvmRate
        let pmt = Double(pmtText) ?? 0
        let fv = Double(fvText) ?? 0
        let k = beginMode ? (1.0 + i) : 1.0
        let pv: Double
        if abs(i) < 1e-12 {
            pv = -(fv + pmt * n)
        } else {
            let factor = pow(1.0 + i, n)
            pv = -(fv + pmt * k * (factor - 1.0) / i) / factor
        }
        pvText = String(format: "%.2f", pv)
        tvmStatus = "PV = \(pvText)"
    }

    private func solveFV() {
        let n = Double(nText) ?? 0
        let i = tvmRate
        let pv = Double(pvText) ?? 0
        let pmt = Double(pmtText) ?? 0
        let k = beginMode ? (1.0 + i) : 1.0
        let fv: Double
        if abs(i) < 1e-12 {
            fv = -(pv + pmt * n)
        } else {
            let factor = pow(1.0 + i, n)
            fv = -(pv * factor + pmt * k * (factor - 1.0) / i)
        }
        fvText = String(format: "%.2f", fv)
        tvmStatus = "FV = \(fvText)"
    }

    private func solvePMT() {
        let n = Double(nText) ?? 0
        let i = tvmRate
        let pv = Double(pvText) ?? 0
        let fv = Double(fvText) ?? 0
        guard n > 0 else { tvmStatus = "N must be > 0"; return }
        let k = beginMode ? (1.0 + i) : 1.0
        let pmt: Double
        if abs(i) < 1e-12 {
            pmt = -(pv + fv) / n
        } else {
            let factor = pow(1.0 + i, n)
            pmt = -(pv * factor + fv) * i / (k * (factor - 1.0))
        }
        pmtText = String(format: "%.2f", pmt)
        tvmStatus = "PMT = \(pmtText)"
    }

    private func solveN() {
        let i = tvmRate
        let pv = Double(pvText) ?? 0
        let pmt = Double(pmtText) ?? 0
        let fv = Double(fvText) ?? 0
        let n: Double
        if abs(i) < 1e-12 {
            guard abs(pmt) > 1e-12 else { tvmStatus = "PMT must be non-zero"; return }
            n = -(pv + fv) / pmt
        } else {
            let k = beginMode ? (1.0 + i) : 1.0
            let num = pmt * k - fv * i
            let den = pmt * k + pv * i
            guard num / den > 0 else { tvmStatus = "No real solution for N"; return }
            n = log(num / den) / log(1.0 + i)
        }
        nText = String(format: "%.2f", n)
        tvmStatus = "N = \(nText)"
    }

    private func solveIY() {
        let n = Double(nText) ?? 0
        let pv = Double(pvText) ?? 0
        let pmt = Double(pmtText) ?? 0
        let fv = Double(fvText) ?? 0
        guard n > 0 else { tvmStatus = "N must be > 0"; return }

        func f(_ r: Double) -> Double {
            if abs(r) < 1e-12 { return pv + pmt * n + fv }
            let k = beginMode ? (1.0 + r) : 1.0
            let factor = pow(1.0 + r, n)
            return pv * factor + pmt * k * (factor - 1.0) / r + fv
        }

        var r = 0.05 / Double(periodsPerYear)
        for _ in 0..<80 {
            let y = f(r)
            let h = 1e-7
            let dy = (f(r + h) - f(r - h)) / (2 * h)
            guard abs(dy) > 1e-14 else { break }
            let next = r - y / dy
            if abs(next - r) < 1e-11 { r = next; break }
            r = max(-0.99, min(10.0, next))
        }
        let annualPct = r * Double(periodsPerYear) * 100.0
        iyText = String(format: "%.4f", annualPct)
        tvmStatus = "I/Y = \(iyText)%"
    }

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
        polyError = nil
        polyRoots = []
        guard let a = Double(coeffA), let b = Double(coeffB), let c = Double(coeffC), abs(a) > 1e-14 else {
            polyError = "Leading coefficient a must be non-zero."
            return
        }

        if polyDegree == 2 {
            let disc = b * b - 4 * a * c
            if disc >= 0 {
                let s = sqrt(disc)
                let r1 = (-b + s) / (2 * a)
                let r2 = (-b - s) / (2 * a)
                polyRoots = [
                    .real(ExactReal(BigDecimal(r1))),
                    .real(ExactReal(BigDecimal(r2)))
                ]
            } else {
                let re = -b / (2 * a)
                let im = sqrt(-disc) / (2 * a)
                polyRoots = [
                    .complex(ComplexNumber(re: BigDecimal(re), im: BigDecimal(im))),
                    .complex(ComplexNumber(re: BigDecimal(re), im: BigDecimal(-im)))
                ]
            }
        } else {
            guard let d = Double(coeffD) else { polyError = "Invalid coefficient d."; return }
            // Depressed cubic t^3 + pt + q = 0 where x = t - b/(3a)
            let p = (3 * a * c - b * b) / (3 * a * a)
            let q = (2 * b * b * b - 9 * a * b * c + 27 * a * a * d) / (27 * a * a * a)
            let shift = -b / (3 * a)
            let disc = (q * q) / 4.0 + (p * p * p) / 27.0

            if disc > 1e-12 {
                // 1 real root + 2 complex conjugate roots
                let s = sqrt(disc)
                let u = cbrt(-q / 2.0 + s)
                let v = cbrt(-q / 2.0 - s)
                let realRoot = u + v + shift
                let rePart = -(u + v) / 2.0 + shift
                let imPart = (u - v) * sqrt(3.0) / 2.0
                polyRoots = [
                    .real(ExactReal(BigDecimal(realRoot))),
                    .complex(ComplexNumber(re: BigDecimal(rePart), im: BigDecimal(imPart))),
                    .complex(ComplexNumber(re: BigDecimal(rePart), im: BigDecimal(-imPart)))
                ]
            } else if abs(disc) <= 1e-12 {
                let u = cbrt(-q / 2.0)
                let r1 = 2 * u + shift
                let r2 = -u + shift
                polyRoots = [
                    .real(ExactReal(BigDecimal(r1))),
                    .real(ExactReal(BigDecimal(r2))),
                    .real(ExactReal(BigDecimal(r2)))
                ]
            } else {
                // 3 distinct real roots (casus irreducibilis — trigonometric solution)
                let r = sqrt(-p * p * p / 27.0)
                let phi = acos(max(-1.0, min(1.0, -q / (2.0 * r))))
                let m = 2.0 * sqrt(-p / 3.0)
                let r1 = m * cos(phi / 3.0) + shift
                let r2 = m * cos((phi + 2.0 * .pi) / 3.0) + shift
                let r3 = m * cos((phi + 4.0 * .pi) / 3.0) + shift
                polyRoots = [
                    .real(ExactReal(BigDecimal(r1))),
                    .real(ExactReal(BigDecimal(r2))),
                    .real(ExactReal(BigDecimal(r3)))
                ]
            }
        }
    }
}

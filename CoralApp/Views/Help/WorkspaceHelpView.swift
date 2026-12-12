import SwiftUI

enum WorkspaceHelpTopic: String {
    case matrix
    case units
    case stats
    case graph
    case finance
    case programs
    case ai

    var title: String {
        switch self {
        case .matrix: return "Matrix Help"
        case .units: return "Units & Constants Help"
        case .stats: return "Statistics Help"
        case .graph: return "Graph & Solver Help"
        case .finance: return "Finance & Polynomial Help"
        case .programs: return "Programs & Formulas Help"
        case .ai: return "Coral AI & Scanner Help"
        }
    }

    var overview: String {
        switch self {
        case .matrix:
            return "Edit 2D matrices A and B (up to 4×4), run exact/high-precision linear algebra operations, and push any scalar or matrix result back to your calculator stack."
        case .units:
            return "Attach physical units to the active X/ANS value for automatic dimensional conversion, or push exact CODATA physical constants straight onto your stack."
        case .stats:
            return "Analyze 1-variable and 2-variable datasets, fit regression models with R² goodness-of-fit, and evaluate Normal, Binomial, and Poisson probability distributions."
        case .graph:
            return "Plot multiple y = f(x) curves simultaneously with interactive pan and trace, or switch to Numerical Solver for root-finding, derivatives, and definite integrals."
        case .finance:
            return "Solve Time Value of Money (TVM) loans and investments, or find all real and complex roots of Quadratic and Cubic polynomials."
        case .programs:
            return "Create reusable multi-parameter Algebraic formulas or run classic RPN keystroke programs directly on your live stack."
        case .ai:
            return "Ask math, unit conversion, or loan questions in plain English—100% on-device. Coral verifies every numeric answer with its exact math engine and shows the RPN keystrokes."
        }
    }

    var tips: [(heading: String, body: String)] {
        switch self {
        case .matrix:
            return [
                ("Editing Matrices", "Switch between Matrix A and Matrix B at the top, then adjust Rows and Cols. Tap any cell to type a value."),
                ("Unary Operations on A", "det(A) computes the determinant (square matrices), A⁻¹ computes the inverse, RREF(A) reduces to row-echelon form, and Aᵀ transposes A."),
                ("Binary Operations", "A + B and A − B require matching dimensions. A × B requires cols(A) == rows(B). Solve A·x = b solves the linear system using column 1 of B as b."),
                ("Push to Stack", "After running an operation, tap Push Result to Stack to send the scalar or matrix directly into your RPN X register or Algebraic ANS.")
            ]
        case .units:
            return [
                ("Attaching & Converting Units", "Enter a number on the calculator first (e.g., 100), open UNIT, pick a category or search, and tap a unit (e.g., km) to attach or convert it."),
                ("Compatible Operations", "Once values have units attached, you can add/subtract compatible units (e.g., m + ft) or multiply/divide them directly on the stack."),
                ("CODATA Constants", "Switch to the Constants tab to push physical constants like c (speed of light), h (Planck), G (gravitation), k_B, or N_A directly onto the stack.")
            ]
        case .stats:
            return [
                ("Data & Regression", "Enter comma- or space-separated numbers in X (and Y for 2-variable stats). Descriptive stats (mean, median, sample/population σ) update live."),
                ("Curve Fitting", "Choose Linear, Logarithmic, Exponential, or Power regression to inspect the fitted equation and R² correlation coefficient."),
                ("Distributions", "Switch to the Distributions tab to compute PDF/PMF and CDF values for Normal (μ, σ), Binomial (n, p), and Poisson (λ) distributions.")
            ]
        case .graph:
            return [
                ("Plotting Functions", "Enable or edit y = f(x) expressions using standard syntax like sin(x), 0.25*x^2 - 1, or exp(-x^2)."),
                ("Pan, Zoom & Trace", "Drag the plot to pan, use the zoom buttons to adjust bounds, and tap along the curve to trace exact (x, y) coordinates."),
                ("Numerical Solver", "Switch to Numerical Solver to find a root of f(x) = 0 on [a, b], compute f'(x₀), or evaluate the definite integral ∫ₐᵇ f(x) dx and push the result to X.")
            ]
        case .finance:
            return [
                ("TVM Sign Convention", "Follows standard cash-flow signs: money you receive (e.g., a loan PV = +400000) is positive; money you pay out (e.g., monthly PMT = −2528.27) is negative."),
                ("Solving Any TVM Variable", "Fill in any 4 of N, I/Y, PV, PMT, and FV, set Payments/Year and End/Begin mode, then tap Solve next to the 5th field. Tap the arrow icon to push any value straight to X."),
                ("Quadratic & Cubic Roots", "Switch to Polynomial, enter coefficients a, b, c (and d for cubic), and tap Solve Roots. Both real and complex conjugate roots (a + bi) are computed and can be pushed to the stack.")
            ]
        case .programs:
            return [
                ("Custom Formulas & AI Generator", "Describe a formula in plain English (e.g., \"cylinder volume\" or \"compound interest\") and tap AI to auto-fill Name, Parameters, and Body, or write your own expression manually."),
                ("Live Keystroke Recording", "In RPN Keystroke, enter a macro name and tap Record Live to record keystrokes directly on the main keypad (with a red ● REC counter on the LCD), or tap Generate with AI to build a macro from a description."),
                ("Running Macros", "Tap XEQ on any saved keystroke program to execute it directly against your live RPN stack."),
                ("Share & Import", "Tap ⋯ to export all formulas and programs as a file, or import one. Items already in Coral are skipped."),
                ("Shortcuts & Siri", "Say \"Run hyp in Coral\" to run a saved formula, or \"Calculate with Coral\" for any question. Both also appear in the Shortcuts app.")
            ]
        case .ai:
            return [
                ("Natural-Language Math", "Ask expressions (\"3*pi/2 + 4/5\"), unit conversions (\"convert 100 km to mi\"), loans (\"monthly payment on 400000 at 6.5% for 30 years\"), or functions (\"GCD of 48 and 18\")."),
                ("Verified Exact Results & RPN Steps", "Every numeric result is computed by CoralCore's deterministic math engine—never LLM guesswork—alongside the exact RPN keystrokes and a Push to X button."),
                ("Camera & Photo Math Scanner", "Tap the camera viewfinder icon in the top-left toolbar to scan a printed or handwritten equation on-device, check the recognized expression (handwriting and how far a root or fraction bar reaches can be misread), preview the exact result, and Push to X or Load in ALG."),
                ("Private & On-Device", "Answers come from Coral's offline solver—zero cloud uploads, zero API keys. On iOS 26+, Apple Intelligence writes History explanations and drafts formulas, which Coral checks.")
            ]
        }
    }
}

struct WorkspaceHelpButton: View {
    let topic: WorkspaceHelpTopic
    @State private var showingHelp = false

    var body: some View {
        Button {
            showingHelp = true
        } label: {
            Image(systemName: "questionmark.circle")
                .accessibilityLabel(topic.title)
        }
        .sheet(isPresented: $showingHelp) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(topic.overview)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        ForEach(topic.tips, id: \.heading) { tip in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(tip.heading)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(tip.body)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .padding(16)
                }
                .background(Color(.systemGroupedBackground))
                .navigationTitle(topic.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingHelp = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }
}

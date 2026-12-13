import SwiftUI

enum WorkspaceHelpTopic: String {
    case matrix
    case units
    case stats
    case graph
    case finance
    case poly
    case programs
    case ai

    var title: String {
        switch self {
        case .matrix: return "Matrix Help"
        case .units: return "Units & Constants Help"
        case .stats: return "Statistics Help"
        case .graph: return "Graph & Solver Help"
        case .finance: return "Finance (TVM) Help"
        case .poly: return "Polynomial Help"
        case .programs: return "Programs & Formulas Help"
        case .ai: return "Coral AI & Scanner Help"
        }
    }

    var overview: String {
        switch self {
        case .matrix:
            return "Edit matrices or vectors A and B (up to 4×4), run high-precision linear algebra on them, and push any scalar or matrix result back to your calculator stack."
        case .units:
            return "Attach physical units to the active X/ANS value for automatic dimensional conversion, or push exact CODATA physical constants straight onto your stack."
        case .stats:
            return "Analyze 1-variable and 2-variable datasets, fit regression models with R² goodness-of-fit, and evaluate Normal, Binomial, and Poisson probability distributions."
        case .graph:
            return "Plot multiple y = f(x) curves simultaneously with drag-to-pan, pinch-to-zoom and trace, or switch to Numerical Solver for root-finding, derivatives, and definite integrals."
        case .finance:
            return "Solve Time Value of Money (TVM) problems for loans, mortgages, savings and investments: fill in any four of N, I/Y, PV, PMT and FV and solve the fifth."
        case .poly:
            return "Solve quadratic and cubic equations for every real and complex root, push any root to the stack, or send the polynomial to GRAPH to see it."
        case .programs:
            return "Create reusable multi-parameter Algebraic formulas or run classic RPN keystroke programs directly on your live stack."
        case .ai:
            return "Ask math, unit conversion, or loan questions in plain English—100% on-device. Coral verifies every numeric answer with its exact math engine and shows the RPN keystrokes."
        }
    }

    /// What each button on the workspace does, like key help on the main keypad.
    var buttons: [(key: String, body: String)] {
        switch self {
        case .matrix:
            return [
                ("⇄", "Swap A and B: exchanges the two matrices, sizes included. Handy before A − B, A × B or Ax = B when the operands are the wrong way round."),
                ("det(A)", "Determinant of A. A must be square. Example: [[1, 2], [3, 4]] → −2."),
                ("A⁻¹", "Inverse of A. A must be square and not singular (determinant ≠ 0)."),
                ("RREF(A)", "Reduced row-echelon form of A, using Gauss-Jordan elimination. Works on any size; the leading 1s show the rank."),
                ("Aᵀ", "Transpose of A: rows become columns. A 2×3 matrix becomes 3×2."),
                ("A + B", "Adds A and B element by element. Both must be the same size."),
                ("A − B", "Subtracts B from A element by element. Both must be the same size."),
                ("A × B", "Matrix product A·B. The number of columns of A must equal the number of rows of B; the result is rows(A) × cols(B)."),
                ("Ax = B", "Solves the linear system A·x = B for x. A must be square and not singular, and B must have as many rows as A. Each column of B is solved, so a one-column B gives the solution vector."),
                ("A · B", "Dot product of two vectors (one row or one column each) with the same number of entries. Gives a scalar."),
                ("A ×₃ B", "Cross product of two 3-entry vectors. Gives a vector perpendicular to both."),
                ("‖A‖", "Length of A: the Euclidean norm for a vector, the Frobenius norm (square root of the sum of all squared entries) for a matrix."),
                ("tr(A)", "Trace of A: the sum of the diagonal entries. A must be square.")
            ]
        case .poly:
            return [
                ("Quadratic / Cubic", "Picks the equation: ax² + bx + c = 0 or ax³ + bx² + cx + d = 0. Enter the coefficients a, b, c (and d); a must not be 0."),
                ("Solve Roots", "Finds every root: 2 for a quadratic, 3 for a cubic, counting a repeated root twice. Complex roots come in conjugate pairs p ± qi."),
                ("Push", "Sends that root to X (RPN) or ANS (Algebraic) and returns to the calculator. A complex root arrives as a complex number."),
                ("Graph", "Opens GRAPH with y = your polynomial plotted. The real roots are where the curve crosses the x-axis; tap the curve to trace it.")
            ]
        default:
            return []
        }
    }

    var tips: [(heading: String, body: String)] {
        switch self {
        case .matrix:
            return [
                ("Editing Matrices", "Switch between Matrix A and Matrix B at the top, then adjust Rows and Cols. Tap any cell to type a value. A vector is a matrix with one row or one column."),
                ("Using a Result", "After running an operation, tap Push to Calculator to send the scalar or matrix to your RPN X register or Algebraic ANS.")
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
                ("Pan, Zoom & Trace", "Drag the plot to pan, pinch to zoom in or out around your fingers (or use the zoom buttons), and tap along the curve to trace exact (x, y) coordinates."),
                ("Numerical Solver", "Switch to Numerical Solver and pick a plotted function (f₁, f₂, …) or Custom. Find the roots of f(x) = 0 on [a, b], compute f'(x₀), or evaluate the definite integral ∫ₐᵇ f(x) dx, then push the result to X. a and b start as the graph's visible x-range (Use Visible Range resets them). The solver's plot marks each root with a dot, shades the integral's area, and draws the tangent line at x₀. When a result matches a simple exact form (a fraction, a multiple of π, or a square root such as √2 or √3/2), a Decimal / Exact switch appears: Exact shows it as π/2, √2 or 1/3, and Push then puts that exact value on the stack. The match is made from the decimal (to about 9 digits), so a result with no simple form stays a decimal.")
            ]
        case .finance:
            return [
                ("TVM Sign Convention", "Follows standard cash-flow signs: money you receive (e.g., a loan PV = +400000) is positive; money you pay out (e.g., monthly PMT = −2528.27) is negative."),
                ("Solving Any TVM Variable", "Fill in any 4 of N, I/Y, PV, PMT, and FV, set Payments/Year and End/Begin mode, then tap Solve next to the 5th field. Tap the arrow icon to push any value straight to X."),
                ("Quadratic & Cubic Roots", "The polynomial root solver has its own POLY tab on the palette strip.")
            ]
        case .poly:
            return [
                ("Quadratic Formula", "For ax² + bx + c = 0:\n\nx = (−b ± √(b² − 4ac)) / 2a"),
                ("The Discriminant", "Δ = b² − 4ac tells you what kind of roots to expect:\n• Δ > 0: two different real roots\n• Δ = 0: one repeated real root, x = −b / 2a\n• Δ < 0: two complex conjugate roots, −b/2a ± (√(−Δ) / 2a)·i"),
                ("Vertex & Axis of Symmetry", "The parabola y = ax² + bx + c turns at x = −b / 2a, its axis of symmetry. It opens upward when a > 0 and downward when a < 0."),
                ("Sum & Product of Roots", "Vieta's formulas let you check an answer.\nQuadratic: x₁ + x₂ = −b/a and x₁·x₂ = c/a.\nCubic: x₁ + x₂ + x₃ = −b/a, x₁x₂ + x₁x₃ + x₂x₃ = c/a and x₁·x₂·x₃ = −d/a."),
                ("How Cubics Are Solved", "Substituting x = t − b/3a gives t³ + pt + q = 0, with p = (3ac − b²) / 3a² and q = (2b³ − 9abc + 27a²d) / 27a³. Then Δ = q²/4 + p³/27:\n• Δ > 0: one real root and a complex pair (Cardano's formula)\n• Δ = 0: all real, at least two equal\n• Δ < 0: three different real roots (trigonometric method)\nEvery cubic has at least one real root."),
                ("Worked Examples", "x² − 3x + 2 = 0 → 2, 1\nx² − 4x + 4 = 0 → 2, 2 (Δ = 0)\nx² + 2x + 5 = 0 → −1 + 2i, −1 − 2i\nx³ − 6x² + 11x − 6 = 0 → 3, 1, 2\nx³ − 3x + 2 = 0 → −2, 1, 1"),
                ("Decimal Roots", "Roots are found numerically, so an irrational root shows as a decimal: x² − 2 = 0 gives 1.41421356237, not √2.")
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
                ("Natural-Language Math", "Ask expressions (\"3*pi/2 + 4/5\"), unit conversions (\"convert 100 km to mi\"), loans (\"monthly payment on 400000 at 6.5% for 30 years\"), or functions (\"GCD of 48 and 18\", \"log base 3 of 81\", \"log of 50 to base 2\")."),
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
        #if DEBUG
        .onAppear { if DebugDemo.name == "\(topic.rawValue)_help" { showingHelp = true } }
        #endif
        .sheet(isPresented: $showingHelp) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(topic.overview)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if !topic.buttons.isEmpty {
                            Text("Buttons")
                                .font(.subheadline.weight(.semibold))
                            ForEach(topic.buttons, id: \.key) { button in
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(button.key)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.accentColor)
                                        .frame(minWidth: 64)
                                        .padding(.vertical, 6)
                                        .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
                                    Text(button.body)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }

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

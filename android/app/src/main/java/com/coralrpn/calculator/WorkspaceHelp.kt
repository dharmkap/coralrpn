package com.coralrpn.calculator

import androidx.compose.material.icons.automirrored.outlined.HelpOutline
import androidx.compose.material.icons.Icons
import androidx.compose.material3.IconButton
import androidx.compose.material3.Icon
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp

/** A workspace's help sheet: iOS's WorkspaceHelpTopic, with the wording adjusted where Android differs. */
enum class WorkspaceHelp(
    val title: String,
    val overview: String,
    val buttons: List<Pair<String, String>> = emptyList(),
    val tips: List<Pair<String, String>>,
) {
    Matrix(
        "Matrix Help",
        "Edit matrices or vectors A and B (up to 4×4), run high-precision linear algebra on them, and push any scalar or matrix result back to your calculator stack.",
        buttons = listOf(
            "⇄" to "Swap A and B: exchanges the two matrices, sizes included. Handy before A − B, A × B or Ax = B when the operands are the wrong way round.",
            "det(A)" to "Determinant of A. A must be square. Example: [[1, 2], [3, 4]] → −2.",
            "A⁻¹" to "Inverse of A. A must be square and not singular (determinant ≠ 0).",
            "RREF(A)" to "Reduced row-echelon form of A, using Gauss-Jordan elimination. Works on any size; the leading 1s show the rank.",
            "Aᵀ" to "Transpose of A: rows become columns. A 2×3 matrix becomes 3×2.",
            "A + B" to "Adds A and B element by element. Both must be the same size.",
            "A − B" to "Subtracts B from A element by element. Both must be the same size.",
            "A × B" to "Matrix product A·B. The number of columns of A must equal the number of rows of B; the result is rows(A) × cols(B).",
            "Ax = B" to "Solves the linear system A·x = B for x. A must be square and not singular, and B must have as many rows as A. Each column of B is solved, so a one-column B gives the solution vector.",
            "A · B" to "Dot product of two vectors (one row or one column each) with the same number of entries. Gives a scalar.",
            "A ×₃ B" to "Cross product of two 3-entry vectors. Gives a vector perpendicular to both.",
            "‖A‖" to "Length of A: the Euclidean norm for a vector, the Frobenius norm (square root of the sum of all squared entries) for a matrix.",
            "tr(A)" to "Trace of A: the sum of the diagonal entries. A must be square.",
        ),
        tips = listOf(
            "Editing Matrices" to "Switch between Matrix A and Matrix B at the top, then adjust Rows and Cols. Tap any cell to type a value. A vector is a matrix with one row or one column.",
            "Using a Result" to "After running an operation, tap Push to Calculator to send the scalar or matrix to your RPN X register or Algebraic ANS.",
        ),
    ),
    Units(
        "Units & Constants Help",
        "Attach physical units to the active X/ANS value for automatic dimensional conversion, or push exact CODATA physical constants straight onto your stack.",
        tips = listOf(
            "Attaching & Converting Units" to "Enter a number on the calculator first (e.g., 100), open UNIT, pick a category or search, and tap a unit (e.g., km) to attach or convert it.",
            "Compatible Operations" to "Once values have units attached, you can add/subtract compatible units (e.g., m + ft) or multiply/divide them directly on the stack.",
            "CODATA Constants" to "Switch to the Constants tab to push physical constants like c (speed of light), h (Planck), G (gravitation), k_B, or N_A directly onto the stack.",
        ),
    ),
    Stats(
        "Statistics Help",
        "Analyze 1-variable and 2-variable datasets, fit regression models with R² goodness-of-fit, and evaluate Normal, Binomial, and Poisson probability distributions.",
        tips = listOf(
            "Data & Regression" to "Enter comma- or space-separated numbers in X (and Y for 2-variable stats). Descriptive stats (mean, median, sample/population σ) update live.",
            "Curve Fitting" to "Choose Linear, Logarithmic, Exponential, or Power regression to inspect the fitted equation and R² correlation coefficient.",
            "Distributions" to "Switch to the Distributions tab to compute PDF/PMF and CDF values for Normal (μ, σ), Binomial (n, p), and Poisson (λ) distributions.",
        ),
    ),
    Graph(
        "Graph & Solver Help",
        "Plot multiple y = f(x) curves simultaneously with drag-to-pan, pinch-to-zoom and trace, or switch to Numerical Solver for root-finding, derivatives, and definite integrals.",
        tips = listOf(
            "Plotting Functions" to "Enable or edit y = f(x) expressions using standard syntax like sin(x), 0.25*x^2 - 1, or exp(-x^2).",
            "Pan, Zoom & Trace" to "Drag the plot to pan, pinch to zoom in or out around your fingers (or use the zoom buttons), and tap along the curve to trace exact (x, y) coordinates.",
            "Numerical Solver" to "Switch to Numerical Solver and pick a plotted function (f₁, f₂, …) or Custom. Find the roots of f(x) = 0 on [a, b], compute f'(x₀), or evaluate the definite integral ∫ₐᵇ f(x) dx, then push the result to X. a and b start as the graph's visible x-range (Use Visible Range resets them). The solver's plot marks each root with a dot, shades the integral's area, and draws the tangent line at x₀. When a result matches a simple exact form (a fraction, a multiple of π, or a square root such as √2 or √3/2), a Decimal / Exact switch appears: Exact shows it as π/2, √2 or 1/3, and Push then puts that exact value on the stack. The match is made from the decimal (to about 9 digits), so a result with no simple form stays a decimal.",
        ),
    ),
    Finance(
        "Finance (TVM) Help",
        "Solve Time Value of Money (TVM) problems for loans, mortgages, savings and investments: fill in any four of N, I/Y, PV, PMT and FV and solve the fifth.",
        tips = listOf(
            "TVM Sign Convention" to "Follows standard cash-flow signs: money you receive (e.g., a loan PV = +400000) is positive; money you pay out (e.g., monthly PMT = −2528.27) is negative.",
            "Solving Any TVM Variable" to "Fill in any 4 of N, I/Y, PV, PMT, and FV, set Payments/Year and End/Begin mode, then tap Solve next to the 5th field. Tap ↗ to push any value straight to X.",
            "Quadratic & Cubic Roots" to "The polynomial root solver has its own POLY tab on the palette strip.",
        ),
    ),
    Poly(
        "Polynomial Help",
        "Solve quadratic and cubic equations for every real and complex root, push any root to the stack, or send the polynomial to GRAPH to see it.",
        buttons = listOf(
            "Quadratic / Cubic" to "Picks the equation: ax² + bx + c = 0 or ax³ + bx² + cx + d = 0. Enter the coefficients a, b, c (and d); a must not be 0.",
            "Solve Roots" to "Finds every root: 2 for a quadratic, 3 for a cubic, counting a repeated root twice. Complex roots come in conjugate pairs p ± qi.",
            "Push" to "Sends that root to X (RPN) or ANS (Algebraic) and returns to the calculator. A complex root arrives as a complex number.",
            "Graph" to "Opens GRAPH with y = your polynomial plotted. The real roots are where the curve crosses the x-axis; tap the curve to trace it.",
        ),
        tips = listOf(
            "Quadratic Formula" to "For ax² + bx + c = 0:\n\nx = (−b ± √(b² − 4ac)) / 2a",
            "The Discriminant" to "Δ = b² − 4ac tells you what kind of roots to expect:\n• Δ > 0: two different real roots\n• Δ = 0: one repeated real root, x = −b / 2a\n• Δ < 0: two complex conjugate roots, −b/2a ± (√(−Δ) / 2a)·i",
            "Vertex & Axis of Symmetry" to "The parabola y = ax² + bx + c turns at x = −b / 2a, its axis of symmetry. It opens upward when a > 0 and downward when a < 0.",
            "Sum & Product of Roots" to "Vieta's formulas let you check an answer.\nQuadratic: x₁ + x₂ = −b/a and x₁·x₂ = c/a.\nCubic: x₁ + x₂ + x₃ = −b/a, x₁x₂ + x₁x₃ + x₂x₃ = c/a and x₁·x₂·x₃ = −d/a.",
            "How Cubics Are Solved" to "Substituting x = t − b/3a gives t³ + pt + q = 0, with p = (3ac − b²) / 3a² and q = (2b³ − 9abc + 27a²d) / 27a³. Then Δ = q²/4 + p³/27:\n• Δ > 0: one real root and a complex pair (Cardano's formula)\n• Δ = 0: all real, at least two equal\n• Δ < 0: three different real roots (trigonometric method)\nEvery cubic has at least one real root.",
            "Worked Examples" to "x² − 3x + 2 = 0 → 2, 1\nx² − 4x + 4 = 0 → 2, 2 (Δ = 0)\nx² + 2x + 5 = 0 → −1 + 2i, −1 − 2i\nx³ − 6x² + 11x − 6 = 0 → 3, 1, 2\nx³ − 3x + 2 = 0 → −2, 1, 1",
            "Decimal Roots" to "Roots are found numerically, so an irrational root shows as a decimal: x² − 2 = 0 gives 1.41421356237, not √2.",
        ),
    ),
    Programs(
        "Programs & Formulas Help",
        "Create reusable multi-parameter Algebraic formulas or run classic RPN keystroke programs directly on your live stack.",
        tips = listOf(
            "Custom Formulas" to "Describe a formula in plain English (e.g., \"cylinder volume\" or \"compound interest\") and tap ✦ Fill to fill in Name, Parameters, and Body from Coral's templates, or write your own expression.",
            "Live Keystroke Recording" to "In RPN Keystroke, enter a macro name and tap Record Live to record keystrokes directly on the main keypad (with a red ● REC counter on the LCD), or tap ✦ Generate to add a macro from a description.",
            "Running Macros" to "Tap XEQ on any saved keystroke program to execute it directly against your live RPN stack.",
            "Share & Import" to "Tap ⋮ to share or export all formulas and programs as a file, or import one, including a file shared from Coral on iPhone or iPad. Items already in Coral are skipped.",
        ),
    ),
    Ai(
        "Coral AI Help",
        "Ask math, unit conversion, or loan questions in plain English, 100% on-device. Coral verifies every numeric answer with its exact math engine and shows the RPN keystrokes.",
        tips = listOf(
            "Natural-Language Math" to "Ask expressions (\"3*pi/2 + 4/5\"), unit conversions (\"convert 100 km to mi\"), loans (\"monthly payment on 400000 at 6.5% for 30 years\"), or functions (\"GCD of 48 and 18\", \"log base 3 of 81\", \"log of 50 to base 2\").",
            "Verified Exact Results & RPN Steps" to "Every numeric result is computed by CoralCore's deterministic math engine, never LLM guesswork, alongside the exact RPN keystrokes and a Push to X button.",
            "Recent Questions" to "Your last 10 questions appear under Recent. Tap one to ask it again, touch and hold to edit it, or tap ⓧ to remove it.",
            "Math Scanner" to "Tap the scanner icon to read a printed or handwritten equation from the camera or a photo. Gemini Nano, Google's on-device AI model, reads it on phones that have it (tap Download Gemini Nano if the scanner offers it); otherwise text recognition does. Check the expression before you use the result.",
            "Private & On-Device" to "Answers come from Coral's offline solver: no cloud uploads, no API keys. On phones with Gemini Nano, it also writes History explanations, on the device.",
        ),
    ),
}

/** The ? button in a workspace's title bar, and the help sheet it opens. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun WorkspaceHelpButton(help: WorkspaceHelp) {
    var open by rememberSaveable { mutableStateOf(false) }
    IconButton({ open = true }, Modifier.size(40.dp)) {
        Icon(Icons.AutoMirrored.Outlined.HelpOutline, contentDescription = help.title, tint = MaterialTheme.colorScheme.primary)
    }
    if (!open) return
    ModalBottomSheet({ open = false }) {
        Column(
            Modifier.verticalScroll(rememberScrollState()).navigationBarsPadding().padding(start = 20.dp, end = 20.dp, bottom = 24.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(help.title, style = MaterialTheme.typography.titleLarge)
            Text(help.overview, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
            if (help.buttons.isNotEmpty()) {
                Text("Buttons", style = MaterialTheme.typography.titleSmall)
                help.buttons.forEach { (key, body) ->
                    Row(verticalAlignment = Alignment.Top, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(
                            key, fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.primary, textAlign = TextAlign.Center,
                            style = MaterialTheme.typography.labelLarge,
                            modifier = Modifier.widthIn(min = 72.dp)
                                .background(MaterialTheme.colorScheme.primary.copy(alpha = 0.14f), RoundedCornerShape(8.dp))
                                .padding(horizontal = 8.dp, vertical = 6.dp),
                        )
                        Text(body, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.weight(1f))
                    }
                }
            }
            help.tips.forEach { (heading, body) ->
                Card(Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = MaterialTheme.colorScheme.surfaceVariant)) {
                    Column(Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text(heading, style = MaterialTheme.typography.titleSmall)
                        Text(body, style = MaterialTheme.typography.bodyMedium, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                }
            }
        }
    }
}

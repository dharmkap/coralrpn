import Testing
@testable import CoralEngine

@Suite("LaTeX in model explanations reads as plain math")
struct LaTeXTextTests {
    @Test("The History explanation Apple Intelligence actually returned")
    func observedExplanation() {
        let raw = """
        1. Multiply 3 by π: \\( 3\\pi \\)
        2. Add \\( \\frac{4}{5} \\): convert to common denominator and simplify to get \\( \\frac{15\\pi + 8}{10} \\)
        """
        #expect(LaTeXText.readable(raw) == """
        1. Multiply 3 by π: 3π
        2. Add 4/5: convert to common denominator and simplify to get (15π + 8)/10
        """)
    }

    @Test("Delimiters, powers, roots and operators")
    func pieces() {
        #expect(LaTeXText.readable("So $x^2 + y^{2}$ holds.") == "So x² + y² holds.")
        // Gemini Nano explaining R↔P on a polar value.
        #expect(LaTeXText.readable("Enter $20.8\\angle 95.8°$, then $\\leftrightarrow$ converts it.") == "Enter 20.8∠ 95.8°, then ↔ converts it.")
        #expect(LaTeXText.readable("\\[ \\sqrt{16 + 9} = 5 \\]") == "√(16 + 9) = 5")
        #expect(LaTeXText.readable("$$\\sqrt{2}$$") == "√2")
        #expect(LaTeXText.readable("That is \\(10^{-3}\\) m.") == "That is 10⁻³ m.")
        #expect(LaTeXText.readable("\\(3 \\times 4 \\div 2 \\approx 6\\)") == "3 × 4 ÷ 2 ≈ 6")
        #expect(LaTeXText.readable("\\(\\sqrt[3]{27} = 3\\)") == "³√27 = 3")
        #expect(LaTeXText.readable("\\(\\sin(30^\\circ) = \\frac{1}{2}\\)") == "sin(30°) = 1/2")
        #expect(LaTeXText.readable("\\(\\left( a + b \\right) \\cdot c\\)") == "(a + b) × c")
        #expect(LaTeXText.readable("\\(v = 3 \\text{ m/s}\\)") == "v = 3 m/s")
        #expect(LaTeXText.readable("Bare \\frac{1}{3} too.") == "Bare 1/3 too.")
    }

    @Test("Text without LaTeX is left alone")
    func plain() {
        let s = "• **Input:** `3*pi/2`\nCosts $5 and $10, about 50% off."
        #expect(LaTeXText.readable(s) == s)
    }
}

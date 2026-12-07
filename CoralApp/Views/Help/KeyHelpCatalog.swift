import Foundation

struct FunctionHelpDetail: Hashable, Identifiable {
    var id: String { "\(label)-\(title)" }
    let label: String
    let title: String
    let summary: String
    let rpnUsage: String
    let algUsage: String
    let example: String
}

struct KeyHelpEntry: Identifiable, Hashable {
    var id: String { "\(primary.label)|\(secondary?.label ?? "")" }
    let primary: FunctionHelpDetail
    let secondary: FunctionHelpDetail?
}

enum KeyHelpCatalog {
    static func entry(primary: String, secondary: String?) -> KeyHelpEntry {
        let p = detail(for: primary)
        let s = secondary.map { detail(for: $0) }
        return KeyHelpEntry(primary: p, secondary: s)
    }

    private static func detail(for key: String) -> FunctionHelpDetail {
        if let found = entries[key] {
            return found
        }
        return FunctionHelpDetail(
            label: key,
            title: key,
            summary: "Executes the \(key) operation.",
            rpnUsage: "Applies \(key) to the current stack register(s).",
            algUsage: "Inserts \(key) into the expression.",
            example: "Tap \(key) to apply."
        )
    }

    private static let entries: [String: FunctionHelpDetail] = [
        // MARK: - Shift
        "2nd": FunctionHelpDetail(
            label: "2nd",
            title: "Secondary Shift Key",
            summary: "Arms the amber secondary function printed above every key for your next keypress. You can also press and hold any key directly to invoke its amber function without tapping 2nd.",
            rpnUsage: "Tap 2nd, then tap any key with an amber label above it.",
            algUsage: "Tap 2nd, then tap any key with an amber label above it.",
            example: "5 → 2nd → 1/x (x!) = 120"
        ),

        // MARK: - Trig & Logs
        "sin": FunctionHelpDetail(
            label: "sin",
            title: "Sine",
            summary: "Computes the trigonometric sine of an angle using the active angle unit (DEG, RAD, or GRAD shown on the LCD).",
            rpnUsage: "X → sin(X)",
            algUsage: "sin(x)",
            example: "RPN: 30 → sin = 0.5 (in DEG)"
        ),
        "sin⁻¹": FunctionHelpDetail(
            label: "sin⁻¹",
            title: "Inverse Sine (Arcsine)",
            summary: "Computes the principal arcsine of x ∈ [−1, 1], returning an angle in the active angle unit.",
            rpnUsage: "X → sin⁻¹(X)",
            algUsage: "asin(x)",
            example: "RPN: 0.5 → 2nd → sin = 30°"
        ),
        "cos": FunctionHelpDetail(
            label: "cos",
            title: "Cosine",
            summary: "Computes the trigonometric cosine of an angle using the active angle unit (DEG, RAD, or GRAD).",
            rpnUsage: "X → cos(X)",
            algUsage: "cos(x)",
            example: "RPN: 60 → cos = 0.5 (in DEG)"
        ),
        "cos⁻¹": FunctionHelpDetail(
            label: "cos⁻¹",
            title: "Inverse Cosine (Arccosine)",
            summary: "Computes the principal arccosine of x ∈ [−1, 1] in the active angle unit.",
            rpnUsage: "X → cos⁻¹(X)",
            algUsage: "acos(x)",
            example: "RPN: 0.5 → 2nd → cos = 60°"
        ),
        "tan": FunctionHelpDetail(
            label: "tan",
            title: "Tangent",
            summary: "Computes the trigonometric tangent of an angle in the active angle unit.",
            rpnUsage: "X → tan(X)",
            algUsage: "tan(x)",
            example: "RPN: 45 → tan = 1 (in DEG)"
        ),
        "tan⁻¹": FunctionHelpDetail(
            label: "tan⁻¹",
            title: "Inverse Tangent (Arctangent)",
            summary: "Computes the principal arctangent of x in the active angle unit.",
            rpnUsage: "X → tan⁻¹(X)",
            algUsage: "atan(x)",
            example: "RPN: 1 → 2nd → tan = 45°"
        ),
        "ln": FunctionHelpDetail(
            label: "ln",
            title: "Natural Logarithm",
            summary: "Computes the base-e logarithm ln(x) for x > 0 (or principal complex logarithm for negative/complex inputs).",
            rpnUsage: "X → ln(X)",
            algUsage: "ln(x)",
            example: "RPN: e → ln = 1"
        ),
        "eˣ": FunctionHelpDetail(
            label: "eˣ",
            title: "Natural Exponential",
            summary: "Raises Euler's constant e (≈ 2.71828) to the power x.",
            rpnUsage: "X → eˣ",
            algUsage: "exp(x)",
            example: "RPN: 2 → 2nd → ln ≈ 7.389056"
        ),
        "log": FunctionHelpDetail(
            label: "log",
            title: "Common Logarithm (Base 10)",
            summary: "Computes the base-10 logarithm log₁₀(x).",
            rpnUsage: "X → log₁₀(X)",
            algUsage: "log(x)",
            example: "RPN: 1000 → log = 3"
        ),
        "10ˣ": FunctionHelpDetail(
            label: "10ˣ",
            title: "Power of 10",
            summary: "Computes 10 raised to the power x.",
            rpnUsage: "X → 10ˣ",
            algUsage: "10^x",
            example: "RPN: 3 → 2nd → log = 1000"
        ),

        // MARK: - Powers & Hyperbolics
        "x²": FunctionHelpDetail(
            label: "x²",
            title: "Square",
            summary: "Multiplies x by itself (x²).",
            rpnUsage: "X → X²",
            algUsage: "x²",
            example: "RPN: 12 → x² = 144"
        ),
        "√x": FunctionHelpDetail(
            label: "√x",
            title: "Square Root",
            summary: "Computes the principal square root √x. Supports exact symbolic/rational simplification and complex roots for negative inputs.",
            rpnUsage: "X → √X",
            algUsage: "√(x)",
            example: "RPN: 144 → 2nd → x² = 12"
        ),
        "xʸ": FunctionHelpDetail(
            label: "xʸ",
            title: "Power (Exponentiation)",
            summary: "Raises the base to the given exponent.",
            rpnUsage: "Y, X → Y^X",
            algUsage: "a^b",
            example: "RPN: 2 → ENTER → 10 → xʸ = 1024"
        ),
        "ʸ√x": FunctionHelpDetail(
            label: "ʸ√x",
            title: "Nth Root",
            summary: "Computes the X-th root of Y (i.e., Y^(1/X)).",
            rpnUsage: "Y, X → X-th root of Y",
            algUsage: "n ʸ√ x",
            example: "RPN: 81 → ENTER → 4 → 2nd → xʸ = 3"
        ),
        "1/x": FunctionHelpDetail(
            label: "1/x",
            title: "Reciprocal",
            summary: "Computes the multiplicative inverse 1 ÷ x.",
            rpnUsage: "X → 1/X",
            algUsage: "x^(−1)",
            example: "RPN: 4 → 1/x = 1/4 (or 0.25)"
        ),
        "x!": FunctionHelpDetail(
            label: "x!",
            title: "Factorial",
            summary: "Computes exact integer factorial n! = n × (n−1) × … × 1 using arbitrary-precision BigInt math.",
            rpnUsage: "X → X!",
            algUsage: "x!",
            example: "RPN: 5 → 2nd → 1/x = 120"
        ),
        "sinh": FunctionHelpDetail(
            label: "sinh",
            title: "Hyperbolic Sine",
            summary: "Computes sinh(x) = (eˣ − e⁻ˣ) / 2.",
            rpnUsage: "X → sinh(X)",
            algUsage: "sinh(x)",
            example: "RPN: 1 → sinh ≈ 1.175201"
        ),
        "sinh⁻¹": FunctionHelpDetail(
            label: "sinh⁻¹",
            title: "Inverse Hyperbolic Sine",
            summary: "Computes asinh(x) = ln(x + √(x² + 1)).",
            rpnUsage: "X → asinh(X)",
            algUsage: "asinh(x)",
            example: "RPN: 1.1752 → 2nd → sinh ≈ 1"
        ),
        "cosh": FunctionHelpDetail(
            label: "cosh",
            title: "Hyperbolic Cosine",
            summary: "Computes cosh(x) = (eˣ + e⁻ˣ) / 2.",
            rpnUsage: "X → cosh(X)",
            algUsage: "cosh(x)",
            example: "RPN: 0 → cosh = 1"
        ),
        "cosh⁻¹": FunctionHelpDetail(
            label: "cosh⁻¹",
            title: "Inverse Hyperbolic Cosine",
            summary: "Computes acosh(x) for x ≥ 1.",
            rpnUsage: "X → acosh(X)",
            algUsage: "acosh(x)",
            example: "RPN: 1 → 2nd → cosh = 0"
        ),
        "tanh": FunctionHelpDetail(
            label: "tanh",
            title: "Hyperbolic Tangent",
            summary: "Computes tanh(x) = sinh(x) / cosh(x).",
            rpnUsage: "X → tanh(X)",
            algUsage: "tanh(x)",
            example: "RPN: 1 → tanh ≈ 0.761594"
        ),
        "tanh⁻¹": FunctionHelpDetail(
            label: "tanh⁻¹",
            title: "Inverse Hyperbolic Tangent",
            summary: "Computes atanh(x) for |x| < 1.",
            rpnUsage: "X → atanh(X)",
            algUsage: "atanh(x)",
            example: "RPN: 0.5 → 2nd → tanh ≈ 0.549306"
        ),

        // MARK: - Number Theory & Engineering Row
        "GCD": FunctionHelpDetail(
            label: "GCD",
            title: "Greatest Common Divisor (GCM / GCF)",
            summary: "Computes the largest positive integer that divides both integers evenly using exact BigInt arithmetic.",
            rpnUsage: "Y, X → gcd(Y, X)",
            algUsage: "gcd(a, b)",
            example: "RPN: 48 → ENTER → 18 → GCD = 6"
        ),
        "LCM": FunctionHelpDetail(
            label: "LCM",
            title: "Least Common Multiple (LCD)",
            summary: "Computes the smallest positive integer divisible by both integers—also gives the Lowest Common Denominator (LCD) of two fractions.",
            rpnUsage: "Y, X → lcm(Y, X)",
            algUsage: "lcm(a, b)",
            example: "RPN: 12 → ENTER → 18 → 2nd → GCD = 36"
        ),
        "HYP": FunctionHelpDetail(
            label: "HYP",
            title: "Pythagorean Hypotenuse",
            summary: "Computes √(a² + b²) — the length of the hypotenuse of a right triangle with legs a and b.",
            rpnUsage: "Y, X → √(Y² + X²)",
            algUsage: "hypot(a, b)",
            example: "RPN: 3 → ENTER → 4 → HYP = 5"
        ),
        "Δ%": FunctionHelpDetail(
            label: "Δ%",
            title: "Percent Change",
            summary: "Computes the percentage change from base value Y to new value X: ((X − Y) / Y) × 100.",
            rpnUsage: "Y (old), X (new) → ((X − Y)/Y) × 100",
            algUsage: "chg(old, new)",
            example: "RPN: 80 → ENTER → 100 → 2nd → HYP = 25"
        ),
        "FIB": FunctionHelpDetail(
            label: "FIB",
            title: "Fibonacci Number",
            summary: "Computes the exact n-th Fibonacci number F(n) for 0 ≤ n ≤ 1000 using BigInt precision.",
            rpnUsage: "X → F(X)",
            algUsage: "fib(n)",
            example: "RPN: 10 → FIB = 55"
        ),
        "P≥x": FunctionHelpDetail(
            label: "P≥x",
            title: "Next Prime ≥ x",
            summary: "Finds the smallest prime number greater than or equal to x. If x is already prime, returns x.",
            rpnUsage: "X → smallest prime ≥ X",
            algUsage: "nextp(x)",
            example: "RPN: 100 → 2nd → FIB = 101"
        ),
        "FLR": FunctionHelpDetail(
            label: "FLR",
            title: "Floor (⌊x⌋)",
            summary: "Rounds x downward to the greatest integer ≤ x.",
            rpnUsage: "X → floor(X)",
            algUsage: "floor(x)",
            example: "RPN: −2.3 → FLR = −3"
        ),
        "CEIL": FunctionHelpDetail(
            label: "CEIL",
            title: "Ceiling (⌈x⌉)",
            summary: "Rounds x upward to the smallest integer ≥ x.",
            rpnUsage: "X → ceil(X)",
            algUsage: "ceil(x)",
            example: "RPN: 2.3 → 2nd → FLR (CEIL) = 3"
        ),
        "FP": FunctionHelpDetail(
            label: "FP",
            title: "Fractional Part",
            summary: "Extracts the fractional portion of x after the decimal point (classic HP FP function).",
            rpnUsage: "X → fractional part of X",
            algUsage: "fp(x)",
            example: "RPN: 3.14159 → FP = 0.14159"
        ),
        "IP": FunctionHelpDetail(
            label: "IP",
            title: "Integer Part",
            summary: "Truncates x toward zero, returning only the integer portion (classic HP IP function).",
            rpnUsage: "X → integer part of X",
            algUsage: "ip(x)",
            example: "RPN: −3.89 → 2nd → FP = −3"
        ),
        "RND": FunctionHelpDetail(
            label: "RND",
            title: "Round to Nearest Integer",
            summary: "Rounds x to the nearest whole integer.",
            rpnUsage: "X → round(X)",
            algUsage: "rnd(x)",
            example: "RPN: 3.6 → RND = 4"
        ),
        "RAN": FunctionHelpDetail(
            label: "RAN",
            title: "Random Number",
            summary: "Pushes a uniform pseudo-random decimal in [0, 1) onto the stack or into the expression.",
            rpnUsage: "Pushes random number in [0, 1) to X",
            algUsage: "Inserts random number in [0, 1)",
            example: "2nd → RND ≈ 0.42718…"
        ),

        // MARK: - Stack, Memory & Mode Row
        "ENTER": FunctionHelpDetail(
            label: "ENTER",
            title: "Enter / Push Stack",
            summary: "Commits the number you are typing onto the RPN stack and duplicates X into Y so you can type the next operand.",
            rpnUsage: "Commits entry and lifts stack (X → Y → Z → T)",
            algUsage: "Not shown in Algebraic mode (replaced by =).",
            example: "3 → ENTER → 4 → + = 7"
        ),
        "LASTx": FunctionHelpDetail(
            label: "LASTx",
            title: "Recall Last X",
            summary: "Pushes the value that was in the X register immediately before the previous calculation—great for recovering from mistakes or reusing a divisor.",
            rpnUsage: "Pushes previous X register onto stack",
            algUsage: "Use ANS in Algebraic mode.",
            example: "10 → ENTER → 3 → ÷ → 2nd → ENTER recalls 3"
        ),
        "x↔y": FunctionHelpDetail(
            label: "x↔y",
            title: "Swap X and Y",
            summary: "Exchanges the bottom two RPN stack registers (X and Y). Useful when operands were entered in reverse order for subtraction or division.",
            rpnUsage: "Y, X → X, Y",
            algUsage: "RPN mode only.",
            example: "2 → ENTER → 10 → x↔y → ÷ = 5"
        ),
        "R↑": FunctionHelpDetail(
            label: "R↑",
            title: "Roll Stack Up",
            summary: "Rotates the RPN stack upward: T moves to X, and X → Y → Z → T.",
            rpnUsage: "T, Z, Y, X → Z, Y, X, T",
            algUsage: "RPN mode only.",
            example: "2nd → x↔y rotates stack up"
        ),
        "R↓": FunctionHelpDetail(
            label: "R↓",
            title: "Roll Stack Down",
            summary: "Rotates the RPN stack downward so you can inspect or bring upper registers into X without losing any values.",
            rpnUsage: "T, Z, Y, X → X, T, Z, Y",
            algUsage: "RPN mode only.",
            example: "Tap R↓ repeatedly to cycle through X, Y, Z, T"
        ),
        "DROP": FunctionHelpDetail(
            label: "DROP",
            title: "Drop X Register",
            summary: "Removes the X register and drops Y into X (Z into Y, etc.).",
            rpnUsage: "Drops X; shifts stack down",
            algUsage: "RPN mode only.",
            example: "2nd → R↓ discards X"
        ),
        "π": FunctionHelpDetail(
            label: "π",
            title: "Pi Constant",
            summary: "Inserts exact symbolic π (≈ 3.14159265358979…).",
            rpnUsage: "Pushes π onto stack",
            algUsage: "Inserts π",
            example: "π → 2 → ÷ stays exact π/2"
        ),
        "e": FunctionHelpDetail(
            label: "e",
            title: "Euler's Number",
            summary: "Inserts Euler's constant e (≈ 2.71828182845905…).",
            rpnUsage: "Pushes e onto stack",
            algUsage: "Inserts e",
            example: "2nd → π → ln = 1"
        ),
        "STO": FunctionHelpDetail(
            label: "STO",
            title: "Store to Memory (M)",
            summary: "Saves the current value into memory register M. Tap the chip icon in the top bar to manage all named variables.",
            rpnUsage: "Stores X into variable M",
            algUsage: "Stores current value into variable M",
            example: "42 → STO saves 42 in M"
        ),
        "RCL": FunctionHelpDetail(
            label: "RCL",
            title: "Recall Memory (M)",
            summary: "Recalls the value stored in memory register M onto the stack or into the expression.",
            rpnUsage: "Pushes M onto stack",
            algUsage: "Inserts M",
            example: "2nd → STO recalls M"
        ),
        "S↔D": FunctionHelpDetail(
            label: "S↔D",
            title: "Symbolic ↔ Decimal Toggle",
            summary: "Toggles the display between exact symbolic/fraction form (e.g., 1/3, √2, π/2) and floating-point decimal form.",
            rpnUsage: "Switches EXACT / DEC display",
            algUsage: "Switches EXACT / DEC display",
            example: "1 → ENTER → 3 → ÷ → S↔D toggles 1/3 ↔ 0.333333…"
        ),
        "mod": FunctionHelpDetail(
            label: "mod",
            title: "Modulo (Remainder)",
            summary: "Computes the remainder of Y divided by X.",
            rpnUsage: "Y, X → Y mod X",
            algUsage: "a mod b",
            example: "RPN: 17 → ENTER → 5 → 2nd → 6 (mod) = 2"
        ),
        "(": FunctionHelpDetail(
            label: "(",
            title: "Open Parenthesis",
            summary: "Groups sub-expressions in Algebraic mode to override operator precedence.",
            rpnUsage: "Not needed in RPN mode.",
            algUsage: "(a + b) × c",
            example: "(2 + 3) × 4 = 20"
        ),
        ")": FunctionHelpDetail(
            label: ")",
            title: "Close Parenthesis",
            summary: "Closes a parenthesized group or function call in Algebraic mode.",
            rpnUsage: "Not needed in RPN mode.",
            algUsage: "sin(30)",
            example: "gcd(48, 18) = 6"
        ),
        ",": FunctionHelpDetail(
            label: ",",
            title: "Argument Separator",
            summary: "Separates arguments in two-argument Algebraic functions such as gcd(a, b), lcm(a, b), and hypot(a, b).",
            rpnUsage: "Algebraic mode only.",
            algUsage: "fn(arg1, arg2)",
            example: "gcd(48, 18) = 6"
        ),
        "ANS": FunctionHelpDetail(
            label: "ANS",
            title: "Previous Answer",
            summary: "Inserts the most recently evaluated Algebraic result.",
            rpnUsage: "Use LASTx in RPN mode.",
            algUsage: "ANS + 10",
            example: "After 5×5 = 25, ANS + 5 = 30"
        ),

        // MARK: - Numeric Pad & Shifted Functions
        "7": digitDetail("7"),
        "8": digitDetail("8"),
        "9": digitDetail("9"),
        "4": digitDetail("4"),
        "5": digitDetail("5"),
        "6": digitDetail("6"),
        "1": digitDetail("1"),
        "2": digitDetail("2"),
        "3": digitDetail("3"),
        "0": digitDetail("0"),
        ".": FunctionHelpDetail(
            label: ".",
            title: "Decimal Point",
            summary: "Inserts a decimal point into the number being entered.",
            rpnUsage: "Appends '.' to current entry",
            algUsage: "Appends '.' to current number",
            example: "3 → . → 1 → 4 = 3.14"
        ),
        "±": FunctionHelpDetail(
            label: "±",
            title: "Change Sign (CHS)",
            summary: "Negates the current number (or toggles the exponent sign when entering scientific notation after EE).",
            rpnUsage: "X → −X",
            algUsage: "Toggles sign at cursor",
            example: "5 → ± = −5"
        ),
        "|x|": FunctionHelpDetail(
            label: "|x|",
            title: "Absolute Value / Magnitude",
            summary: "Returns the non-negative magnitude of a real number, complex number (modulus), or matrix norm.",
            rpnUsage: "X → |X|",
            algUsage: "abs(x)",
            example: "RPN: −7 → 2nd → ± = 7"
        ),
        "x³": FunctionHelpDetail(
            label: "x³",
            title: "Cube",
            summary: "Raises x to the third power (x³).",
            rpnUsage: "X → X³",
            algUsage: "x³",
            example: "RPN: 4 → 2nd → 7 = 64"
        ),
        "∛x": FunctionHelpDetail(
            label: "∛x",
            title: "Cube Root",
            summary: "Computes the real cube root ∛x (works for negative numbers too).",
            rpnUsage: "X → ∛X",
            algUsage: "∛(x)",
            example: "RPN: −27 → 2nd → 8 = −3"
        ),
        "log₂": FunctionHelpDetail(
            label: "log₂",
            title: "Binary Logarithm (Base 2)",
            summary: "Computes log₂(x) — essential for computer science and information theory.",
            rpnUsage: "X → log₂(X)",
            algUsage: "log2(x)",
            example: "RPN: 1024 → 2nd → 9 = 10"
        ),
        "2ˣ": FunctionHelpDetail(
            label: "2ˣ",
            title: "Power of 2",
            summary: "Computes 2 raised to the power x.",
            rpnUsage: "X → 2ˣ",
            algUsage: "2^x",
            example: "RPN: 16 → 2nd → ÷ = 65536"
        ),
        "nPr": FunctionHelpDetail(
            label: "nPr",
            title: "Permutations",
            summary: "Computes exact ordered permutations P(n, k) = n! / (n − k)!.",
            rpnUsage: "Y (n), X (k) → nPr",
            algUsage: "n nPr k",
            example: "RPN: 5 → ENTER → 2 → 2nd → 4 = 20"
        ),
        "nCr": FunctionHelpDetail(
            label: "nCr",
            title: "Combinations",
            summary: "Computes exact binomial coefficient C(n, k) = n! / (k!(n − k)!).",
            rpnUsage: "Y (n), X (k) → nCr",
            algUsage: "n nCr k",
            example: "RPN: 5 → ENTER → 2 → 2nd → 5 = 10"
        ),
        "φ": FunctionHelpDetail(
            label: "φ",
            title: "Golden Ratio",
            summary: "Inserts the golden ratio φ = (1 + √5) / 2 ≈ 1.61803398874989…",
            rpnUsage: "Pushes φ onto stack",
            algUsage: "Inserts φ",
            example: "2nd → S↔D (φ) ≈ 1.618034"
        ),
        "i": FunctionHelpDetail(
            label: "i",
            title: "Imaginary Unit",
            summary: "Inserts the imaginary unit i = √(−1) for complex arithmetic.",
            rpnUsage: "Pushes i onto stack",
            algUsage: "Inserts i",
            example: "3 + 4×i → |x| = 5"
        ),
        "M+": FunctionHelpDetail(
            label: "M+",
            title: "Memory Add",
            summary: "Adds the current value to memory register M (M ← M + X).",
            rpnUsage: "Adds X to M",
            algUsage: "Adds current value to M",
            example: "10 → 2nd → 1 adds 10 to M"
        ),
        "M−": FunctionHelpDetail(
            label: "M−",
            title: "Memory Subtract",
            summary: "Subtracts the current value from memory register M (M ← M − X).",
            rpnUsage: "Subtracts X from M",
            algUsage: "Subtracts current value from M",
            example: "4 → 2nd → 2 subtracts 4 from M"
        ),
        "MC": FunctionHelpDetail(
            label: "MC",
            title: "Memory Clear",
            summary: "Clears memory register M.",
            rpnUsage: "Clears variable M",
            algUsage: "Clears variable M",
            example: "2nd → CLx clears M"
        ),
        "R↔P": FunctionHelpDetail(
            label: "R↔P",
            title: "Rectangular ↔ Polar Form",
            summary: "Toggles a complex number between rectangular (a + bi) and polar (r ∠ θ) display.",
            rpnUsage: "Converts X between a+bi and r∠θ",
            algUsage: "Converts ANS between a+bi and r∠θ",
            example: "3 + 4i → 2nd → 3 = 5 ∠ 53.13°"
        ),
        "HEX": FunctionHelpDetail(
            label: "HEX",
            title: "Convert to Hexadecimal",
            summary: "Converts the current integer value to Base-16 (Hexadecimal) representation.",
            rpnUsage: "Converts X to HEX",
            algUsage: "Converts current value to HEX",
            example: "255 → 2nd → − = 0xFF"
        ),

        // MARK: - Arithmetic & Utilities
        "÷": FunctionHelpDetail(
            label: "÷",
            title: "Division",
            summary: "Divides Y by X. Preserves exact fractions when EXACT mode is enabled.",
            rpnUsage: "Y, X → Y ÷ X",
            algUsage: "a ÷ b",
            example: "RPN: 15 → ENTER → 4 → ÷ = 15/4"
        ),
        "×": FunctionHelpDetail(
            label: "×",
            title: "Multiplication",
            summary: "Multiplies two real numbers, complex numbers, matrices, or quantities.",
            rpnUsage: "Y, X → Y × X",
            algUsage: "a × b",
            example: "RPN: 6 → ENTER → 7 → × = 42"
        ),
        "−": FunctionHelpDetail(
            label: "−",
            title: "Subtraction",
            summary: "Subtracts X from Y.",
            rpnUsage: "Y, X → Y − X",
            algUsage: "a − b",
            example: "RPN: 10 → ENTER → 3 → − = 7"
        ),
        "+": FunctionHelpDetail(
            label: "+",
            title: "Addition",
            summary: "Adds two real numbers, complex numbers, matrices, or compatible physical quantities.",
            rpnUsage: "Y, X → Y + X",
            algUsage: "a + b",
            example: "RPN: 8 → ENTER → 5 → + = 13"
        ),
        "⌫": FunctionHelpDetail(
            label: "⌫",
            title: "Backspace",
            summary: "Deletes the last typed digit or token before the cursor.",
            rpnUsage: "Deletes last digit while typing; clears X if committed",
            algUsage: "Deletes token left of cursor",
            example: "123 → ⌫ → 12"
        ),
        "AC": FunctionHelpDetail(
            label: "AC",
            title: "All Clear (Clear Stack)",
            summary: "Resets the entire RPN stack (X, Y, Z, T) to zero, or clears the entire Algebraic expression.",
            rpnUsage: "Clears all stack registers",
            algUsage: "Clears current expression",
            example: "2nd → ⌫ clears everything"
        ),
        "CLx": FunctionHelpDetail(
            label: "CLx",
            title: "Clear X Register",
            summary: "Resets only the X register to 0 while keeping Y, Z, and T intact.",
            rpnUsage: "Sets X = 0 (stack does not drop)",
            algUsage: "Shown as C in Algebraic mode.",
            example: "Tap CLx to re-enter X without disturbing Y"
        ),
        "C": FunctionHelpDetail(
            label: "C",
            title: "Clear Entry",
            summary: "Clears the current Algebraic expression line.",
            rpnUsage: "Shown as CLx in RPN mode.",
            algUsage: "Clears current expression",
            example: "Tap C to start a new expression"
        ),
        "EE": FunctionHelpDetail(
            label: "EE",
            title: "Enter Exponent (×10ⁿ)",
            summary: "Starts scientific notation exponent entry (e.g., 6.022e23). Use ± after EE for negative exponents.",
            rpnUsage: "Appends exponent 'e' to current entry",
            algUsage: "Appends exponent 'e' to current number",
            example: "1.5 → EE → 6 = 1,500,000"
        ),
        "%": FunctionHelpDetail(
            label: "%",
            title: "Percentage",
            summary: "Converts x to x/100 (or computes percentage in RPN/Algebraic expressions).",
            rpnUsage: "X → X / 100",
            algUsage: "x%",
            example: "RPN: 15 → 2nd → EE = 0.15"
        ),
        "=": FunctionHelpDetail(
            label: "=",
            title: "Evaluate Expression",
            summary: "Evaluates the current Algebraic expression and stores the result in ANS and History.",
            rpnUsage: "Use ENTER in RPN mode.",
            algUsage: "Evaluates expression",
            example: "sin(30) + 5! → = 120.5"
        ),

        // MARK: - CPLX Soft-Row Keys
        "conj": FunctionHelpDetail(
            label: "conj",
            title: "Complex Conjugate",
            summary: "Returns the complex conjugate a − bi of a complex number a + bi (leaves real numbers unchanged).",
            rpnUsage: "X → conj(X)",
            algUsage: "conj(z)",
            example: "3 + 4i → conj = 3 − 4i"
        ),
        "Re": FunctionHelpDetail(
            label: "Re",
            title: "Real Part",
            summary: "Extracts the real component a from a complex number a + bi.",
            rpnUsage: "X → Re(X)",
            algUsage: "re(z)",
            example: "3 + 4i → Re = 3"
        ),
        "Im": FunctionHelpDetail(
            label: "Im",
            title: "Imaginary Part",
            summary: "Extracts the imaginary coefficient b from a complex number a + bi.",
            rpnUsage: "X → Im(X)",
            algUsage: "im(z)",
            example: "3 + 4i → Im = 4"
        ),
        "arg": FunctionHelpDetail(
            label: "arg",
            title: "Complex Argument (Phase Angle)",
            summary: "Computes the phase angle θ of a complex number in the active angle unit (DEG, RAD, or GRAD).",
            rpnUsage: "X → arg(X)",
            algUsage: "arg(z)",
            example: "1 + i → arg = 45° (in DEG)"
        ),

        // MARK: - BASE Soft-Row Keys
        "DEC": FunctionHelpDetail(
            label: "DEC",
            title: "Decimal (Base 10)",
            summary: "Converts the current integer value to Base-10 (Decimal) representation.",
            rpnUsage: "Converts X to DEC",
            algUsage: "Converts current value to DEC",
            example: "0xFF → DEC = 255"
        ),
        "OCT": FunctionHelpDetail(
            label: "OCT",
            title: "Octal (Base 8)",
            summary: "Converts the current integer value to Base-8 (Octal) representation.",
            rpnUsage: "Converts X to OCT",
            algUsage: "Converts current value to OCT",
            example: "64 → OCT = 0o100"
        ),
        "BIN": FunctionHelpDetail(
            label: "BIN",
            title: "Binary (Base 2)",
            summary: "Converts the current integer value to Base-2 (Binary) representation.",
            rpnUsage: "Converts X to BIN",
            algUsage: "Converts current value to BIN",
            example: "10 → BIN = 0b1010"
        ),
        "8b": FunctionHelpDetail(
            label: "8b",
            title: "Word Size (8-bit)",
            summary: "Cycles programmer integer word width across 64-bit, 32-bit, 16-bit, and 8-bit wrapping.",
            rpnUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            algUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            example: "In 8b SGN: 0xFF = −1"
        ),
        "16b": FunctionHelpDetail(
            label: "16b",
            title: "Word Size (16-bit)",
            summary: "Cycles programmer integer word width across 64-bit, 32-bit, 16-bit, and 8-bit wrapping.",
            rpnUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            algUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            example: "In 16b UNS: 0xFFFF = 65535"
        ),
        "32b": FunctionHelpDetail(
            label: "32b",
            title: "Word Size (32-bit)",
            summary: "Cycles programmer integer word width across 64-bit, 32-bit, 16-bit, and 8-bit wrapping.",
            rpnUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            algUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            example: "In 32b: wraps at 2³²"
        ),
        "64b": FunctionHelpDetail(
            label: "64b",
            title: "Word Size (64-bit)",
            summary: "Cycles programmer integer word width across 64-bit, 32-bit, 16-bit, and 8-bit wrapping.",
            rpnUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            algUsage: "Tap to cycle 64b → 32b → 16b → 8b",
            example: "Default 64-bit integer width"
        ),
        "SGN": FunctionHelpDetail(
            label: "SGN",
            title: "Signed Two's Complement",
            summary: "Interprets Base-N integers as signed two's-complement values. Tap to toggle Unsigned (UNS).",
            rpnUsage: "Tap to toggle SGN ↔ UNS",
            algUsage: "Tap to toggle SGN ↔ UNS",
            example: "8b SGN: 0xFF = −1"
        ),
        "UNS": FunctionHelpDetail(
            label: "UNS",
            title: "Unsigned Integer",
            summary: "Interprets Base-N integers as unsigned non-negative values. Tap to toggle Signed (SGN).",
            rpnUsage: "Tap to toggle UNS ↔ SGN",
            algUsage: "Tap to toggle UNS ↔ SGN",
            example: "8b UNS: 0xFF = 255"
        ),
        "AND": FunctionHelpDetail(
            label: "AND",
            title: "Bitwise AND",
            summary: "Performs a bitwise AND on two integers (each bit is 1 only if both corresponding bits are 1).",
            rpnUsage: "Y, X → Y AND X",
            algUsage: "a AND b",
            example: "12 → ENTER → 10 → AND = 8"
        ),
        "OR": FunctionHelpDetail(
            label: "OR",
            title: "Bitwise OR",
            summary: "Performs a bitwise OR on two integers (each bit is 1 if either corresponding bit is 1).",
            rpnUsage: "Y, X → Y OR X",
            algUsage: "a OR b",
            example: "12 → ENTER → 10 → OR = 14"
        ),
        "XOR": FunctionHelpDetail(
            label: "XOR",
            title: "Bitwise Exclusive OR",
            summary: "Performs a bitwise XOR on two integers (each bit is 1 if the corresponding bits differ).",
            rpnUsage: "Y, X → Y XOR X",
            algUsage: "a XOR b",
            example: "12 → ENTER → 10 → XOR = 6"
        ),
        "NOT": FunctionHelpDetail(
            label: "NOT",
            title: "Bitwise NOT (Complement)",
            summary: "Inverts all bits of an integer (two's complement bitwise negation).",
            rpnUsage: "X → NOT(X)",
            algUsage: "NOT(x)",
            example: "0 → NOT = −1"
        ),
        "<<": FunctionHelpDetail(
            label: "<<",
            title: "Bitwise Left Shift",
            summary: "Shifts the bits of Y left by X positions (equivalent to multiplying by 2^X for integers).",
            rpnUsage: "Y, X → Y << X",
            algUsage: "RPN bitwise shift",
            example: "1 → ENTER → 8 → << = 256"
        ),
        ">>": FunctionHelpDetail(
            label: ">>",
            title: "Bitwise Right Shift",
            summary: "Shifts the bits of Y right by X positions (arithmetic right shift).",
            rpnUsage: "Y, X → Y >> X",
            algUsage: "RPN bitwise shift",
            example: "256 → ENTER → 4 → >> = 16"
        ),

        // MARK: - Soft-Menu Palette Tabs
        "SCI": FunctionHelpDetail(
            label: "SCI",
            title: "Scientific Mode (Default)",
            summary: "Returns to the standard scientific keypad without extra inline soft-menu rows.",
            rpnUsage: "Shows main scientific & RPN keypad",
            algUsage: "Shows main scientific & Algebraic keypad",
            example: "Tap SCI to collapse CPLX or BASE rows"
        ),
        "CPLX": FunctionHelpDetail(
            label: "CPLX",
            title: "Complex Numbers Strip",
            summary: "Reveals an inline soft-key row directly above the keypad with i, conj, Re, Im, arg, and R↔P (rectangular/polar conversion).",
            rpnUsage: "Enter 3, ENTER, 4, i, ×, + for 3+4i",
            algUsage: "Type 3 + 4×i then evaluate",
            example: "Tap CPLX, then tap ? again to inspect any CPLX key"
        ),
        "MAT": FunctionHelpDetail(
            label: "MAT",
            title: "Matrix & Linear Algebra Workspace",
            summary: "Opens the full Matrix editor for 1×1 to 4×4 matrices: determinant, inverse, RREF, transpose, A+B, A−B, A×B, and solving A·x = b.",
            rpnUsage: "Push any matrix or scalar result back to the RPN stack",
            algUsage: "Push any result back to ANS",
            example: "Tap MAT (or 2nd → 0) to open Matrix Workspace"
        ),
        "UNIT": FunctionHelpDetail(
            label: "UNIT",
            title: "Units & Physical Constants",
            summary: "Opens the unit converter (Length, Mass, Time, Temp, Energy, Power, Pressure, Speed, Data, etc.) and CODATA physical constants (c, h, G, k_B, N_A).",
            rpnUsage: "Attach units to X or push constants onto the stack",
            algUsage: "Convert values or insert physical constants",
            example: "Tap UNIT (or 2nd → .) to browse units & constants"
        ),
        "BASE": FunctionHelpDetail(
            label: "BASE",
            title: "Programmer / Base-N Strip",
            summary: "Reveals an inline scrollable programmer row with HEX, DEC, OCT, BIN base conversion plus AND, OR, XOR, NOT, <<, and >> bitwise operators.",
            rpnUsage: "Convert X between bases and apply bitwise ops on Y, X",
            algUsage: "Convert values and evaluate bitwise expressions",
            example: "Tap BASE to reveal the inline programmer bar"
        ),
        "STAT": FunctionHelpDetail(
            label: "STAT",
            title: "Statistics & Probability Workspace",
            summary: "Opens the Statistics workspace for descriptive stats (mean, median, σ, variance), Linear/Log/Exp/Power regression with R², and Normal, Binomial, & Poisson distributions.",
            rpnUsage: "Push computed statistics back to the stack",
            algUsage: "Push computed statistics back to ANS",
            example: "Tap STAT (or 2nd → +) to open Statistics"
        ),
        "GRAPH": FunctionHelpDetail(
            label: "GRAPH",
            title: "2D Graphing & Numerical Solver",
            summary: "Plot multiple functions y = f(x) with pan/zoom/trace, or switch to the Numerical Solver for root-finding (Brent/Bisection), numerical derivatives f'(x), and definite integrals ∫f(x)dx.",
            rpnUsage: "Push solver roots, derivatives, or integrals to X",
            algUsage: "Plot expressions and solve numerically",
            example: "Tap GRAPH to plot sin(x) or find roots of x² − 2"
        ),
        "FIN": FunctionHelpDetail(
            label: "FIN",
            title: "Financial (TVM) & Polynomial Solver",
            summary: "12C-style Time Value of Money solver (N, I/Y, PV, PMT, FV with BGN/END compounding) plus a Quadratic & Cubic polynomial root finder supporting both real and complex roots.",
            rpnUsage: "Push any solved TVM value or polynomial root straight to X",
            algUsage: "Push any solved value or root to ANS",
            example: "Tap FIN to solve mortgage payments or cubic roots"
        ),
        "PROG": FunctionHelpDetail(
            label: "PROG",
            title: "Programs & Custom Formulas",
            summary: "Define reusable multi-parameter formulas (like hyp(a, b)) or run classic HP-style RPN keystroke programs directly on your stack.",
            rpnUsage: "Run keystroke programs directly against the live RPN stack",
            algUsage: "Call custom formulas by name inside expressions",
            example: "Tap PROG to run built-in Circle Area or C→F programs"
        ),
        "AI": FunctionHelpDetail(
            label: "AI",
            title: "Coral AI Assistant & RPN Coach",
            summary: "Ask math, unit conversion, loan/finance, or RPN questions in plain English. Runs on-device (100% private); every number is computed by CoralCore's exact math engine.",
            rpnUsage: "Shows exact RPN keystroke steps and lets you Push results to X",
            algUsage: "Evaluates natural-language math and pushes verified results to ANS",
            example: "Tap AI and ask \"Convert 100 km to mi\" or \"GCD of 48 and 18\""
        ),

        // MARK: - Display Annunciators & Mode Controls
        "RPN": FunctionHelpDetail(
            label: "RPN",
            title: "Reverse Polish Notation Mode",
            summary: "Classic HP stack-based entry: enter operands first, then tap the operator. Eliminates parentheses and lets you chain complex calculations naturally.",
            rpnUsage: "Tap RPN/ALG in the top bar to switch input modes",
            algUsage: "Current stack X transfers cleanly to ANS when switching",
            example: "3 → ENTER → 4 → + = 7"
        ),
        "ALG": FunctionHelpDetail(
            label: "ALG",
            title: "Algebraic Expression Mode",
            summary: "Standard textbook expression entry with parentheses, cursor navigation, live evaluated preview, and exact symbolic fractions.",
            rpnUsage: "Tap RPN/ALG in the top bar to switch input modes",
            algUsage: "Type full expressions like 3×π÷2 + 4÷5 then tap =",
            example: "sin(30) + 5! → = 120.5"
        ),
        "DEG": angleModeDetail("DEG", description: "Degrees (360° per full circle). Tap this LCD badge to cycle between DEG, RAD, and GRAD."),
        "RAD": angleModeDetail("RAD", description: "Radians (2π rad per full circle). Tap this LCD badge to cycle between DEG, RAD, and GRAD."),
        "GRAD": angleModeDetail("GRAD", description: "Gradians (400g per full circle, 100g per right angle). Tap this LCD badge to cycle between DEG, RAD, and GRAD."),
        "FMT_NORM": formatModeDetail("NORM", title: "Normal Display Format", summary: "Displays numbers in standard decimal notation, automatically switching to scientific notation only for very large or very small values. Tap to cycle NORM → FIX → SCI → ENG."),
        "FMT_FIX": formatModeDetail("FIX", title: "Fixed Decimal Places (FIX)", summary: "Rounds every displayed value to a fixed number of decimal places (configurable in Settings). Tap to cycle NORM → FIX → SCI → ENG."),
        "FMT_SCI": formatModeDetail("SCI", title: "Scientific Notation (SCI)", summary: "Displays every number in normalized scientific notation (a × 10ⁿ) with configurable significant digits in Settings. Tap to cycle NORM → FIX → SCI → ENG."),
        "FMT_ENG": formatModeDetail("ENG", title: "Engineering Notation & SI Prefixes (ENG)", summary: "Displays numbers with exponents that are multiples of 3, using SI prefixes (f, p, n, µ, m, k, M, G, T, P) when enabled in Settings. Tap to cycle NORM → FIX → SCI → ENG."),
        "UNDO": FunctionHelpDetail(
            label: "UNDO",
            title: "Undo Last Operation",
            summary: "Restores the stack and expression to how they were before the last operation. Up to 30 steps are kept.",
            rpnUsage: "Tap the ↩ button on the LCD, or press ⌘Z on a hardware keyboard",
            algUsage: "Tap ↩, swipe right on the LCD, or press ⌘Z",
            example: "3 ENTER 4 × → 12, then UNDO → 3 and 4 back on the stack"
        ),
        "EXACT": FunctionHelpDetail(
            label: "EXACT",
            title: "Exact Symbolic Mode",
            summary: "Displays fractions, π multiples, radicals, and linear combinations in exact textbook form (e.g., (15π + 8)/10 or √2/2) whenever possible. Tap to toggle EXACT ↔ DEC.",
            rpnUsage: "Also toggled via the S↔D key",
            algUsage: "Also toggled via the S↔D key",
            example: "3×π÷2 + 4÷5 = (15π + 8)/10"
        ),
        "DEC_MODE": FunctionHelpDetail(
            label: "FLT",
            title: "Floating-Point Decimal Mode",
            summary: "Displays all results as floating-point decimals according to the active NORM / FIX / SCI / ENG format. Tap to toggle back to EXACT symbolic fractions.",
            rpnUsage: "Also toggled via the S↔D key",
            algUsage: "Also toggled via the S↔D key",
            example: "(15π + 8)/10 → 5.51238898038"
        ),
    ]

    private static func angleModeDetail(_ unit: String, description: String) -> FunctionHelpDetail {
        FunctionHelpDetail(
            label: unit,
            title: "Angle Unit (\(unit))",
            summary: description,
            rpnUsage: "Affects sin, cos, tan, inverse trig, and complex arg",
            algUsage: "Affects sin, cos, tan, inverse trig, and complex arg",
            example: "Tap \(unit) on the LCD to cycle DEG → RAD → GRAD"
        )
    }

    private static func formatModeDetail(_ label: String, title: String, summary: String) -> FunctionHelpDetail {
        FunctionHelpDetail(
            label: label,
            title: title,
            summary: summary,
            rpnUsage: "Formats all stack registers (X, Y, Z, T / L1…Ln)",
            algUsage: "Formats expression results and live preview",
            example: "Tap \(label) on the LCD to cycle formats; adjust places in Settings"
        )
    }

    private static func digitDetail(_ d: String) -> FunctionHelpDetail {
        FunctionHelpDetail(
            label: d,
            title: "Digit \(d)",
            summary: "Enters the numeral \(d). Use 2nd + \(d) or press and hold \(d) to trigger the amber function printed above it.",
            rpnUsage: "Appends '\(d)' to the X entry buffer",
            algUsage: "Inserts '\(d)' at the cursor",
            example: "Tap \(d) to type; press and hold for its amber function."
        )
    }
}

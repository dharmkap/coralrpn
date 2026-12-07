import Testing
import Foundation
@testable import CoralMath

// MARK: - Exact Symbolic Arithmetic & Linear Combinations

@Suite("ExactReal Linear Combination & Symbolic Tests")
struct ExactLinearCombinationTests {

    @Test("Exact π + rational linear combinations (e.g. 3π/2 + 4/5)")
    func piAndRationalCombinations() {
        let threePiOver2 = ExactReal.piMultiple(Rational(3, 2))
        let fourFifths = ExactReal.rational(Rational(4, 5))
        let sum = threePiOver2 + fourFifths
        #expect(sum.exactDescription == "(15π + 8)/10")
        #expect(sum.hasExactSymbolicForm)

        // Verify numerical value matches high-precision decimal
        let expectedDec = BigDecimal("1.5")! * BigDecimal.pi + BigDecimal("0.8")!
        #expect((sum.decimalValue - expectedDec).magnitude < BigDecimal("1e-34")!)

        // Subtraction
        let diff = threePiOver2 - fourFifths
        #expect(diff.exactDescription == "(15π − 8)/10")

        // Negation
        let neg = -sum
        #expect(neg.exactDescription == "(−15π − 8)/10")

        // Rational scaling & division
        let doubled = sum * ExactReal.rational(Rational(2))
        #expect(doubled.exactDescription == "(15π + 8)/5")
        let halved = (doubled / ExactReal.rational(Rational(2)))!
        #expect(halved.exactDescription == "(15π + 8)/10")

        // Cancellation back to simpler symbolic cases
        let backToRational = sum - threePiOver2
        #expect(backToRational == .rational(Rational(4, 5)))
        let backToPi = sum - fourFifths
        #expect(backToPi == .piMultiple(Rational(3, 2)))
    }

    @Test("Exact radical + rational and radical + π linear combinations")
    func radicalLinearCombinations() {
        let half = ExactReal.rational(Rational(1, 2))
        let sqrt2Over2 = ExactReal.radical(coeff: Rational(1, 2), radicand: BigInt(2))
        let sum = half + sqrt2Over2
        #expect(sum.exactDescription == "(√2 + 1)/2")

        // Cancelling radical leaves pure rational
        let back = sum - sqrt2Over2
        #expect(back == half)

        // π + √2
        let piPlusSqrt2 = ExactReal.pi + ExactReal.radical(coeff: .one, radicand: BigInt(2))
        #expect(piPlusSqrt2.exactDescription == "π + √2")

        // Exact vs Decimal display toggle
        let exactFmt = CalcFormatter(displayFormat: .normal, preferExact: true)
        let decFmt = CalcFormatter(displayFormat: .fix(4), preferExact: false)
        #expect(exactFmt.format(.real(sum)) == "(√2 + 1)/2")
        #expect(decFmt.format(.real(sum)) == "1.2071")
    }
}

// MARK: - Number Theory & Engineering Operations

@Suite("Number Theory & Engineering Operations")
struct NumberTheoryAndEngineeringTests {

    @Test("GCD and LCM (including negatives, zero, and domain errors)")
    func gcdAndLcm() {
        #expect(MathOperations.gcd(CalcValue(48), CalcValue(18)) == CalcValue(6))
        #expect(MathOperations.gcd(CalcValue(-48), CalcValue(18)) == CalcValue(6))
        #expect(MathOperations.gcd(CalcValue(0), CalcValue(5)) == CalcValue(5))
        #expect(MathOperations.gcd(CalcValue(17), CalcValue(13)) == CalcValue(1))
        #expect(MathOperations.gcd(CalcValue(BigDecimal("3.5")!), CalcValue(2)).isError)

        #expect(MathOperations.lcm(CalcValue(12), CalcValue(18)) == CalcValue(36))
        #expect(MathOperations.lcm(CalcValue(-12), CalcValue(18)) == CalcValue(36))
        #expect(MathOperations.lcm(CalcValue(0), CalcValue(5)) == .zero)
        #expect(MathOperations.lcm(CalcValue(BigDecimal("1.5")!), CalcValue(2)).isError)
    }

    @Test("Hypotenuse (HYP) exact and Pythagorean triples")
    func hypotenuse() {
        #expect(MathOperations.hypot(CalcValue(3), CalcValue(4)) == CalcValue(5))
        #expect(MathOperations.hypot(CalcValue(5), CalcValue(12)) == CalcValue(13))
        #expect(MathOperations.hypot(CalcValue(1), CalcValue(1)) == .real(.radical(coeff: .one, radicand: BigInt(2))))
    }

    @Test("Percent change (Δ%) and division by zero")
    func percentChange() {
        #expect(MathOperations.percentChange(CalcValue(80), CalcValue(100)) == CalcValue(25))
        #expect(MathOperations.percentChange(CalcValue(100), CalcValue(80)) == CalcValue(-20))
        #expect(MathOperations.percentChange(.zero, CalcValue(10)).isError)
    }

    @Test("Fibonacci sequence up to large exact BigInt and bounds checks")
    func fibonacci() {
        #expect(MathOperations.fibonacci(CalcValue(0)) == .zero)
        #expect(MathOperations.fibonacci(CalcValue(1)) == .one)
        #expect(MathOperations.fibonacci(CalcValue(10)) == CalcValue(55))
        #expect(MathOperations.fibonacci(CalcValue(50)) == .real(.rational(Rational(BigInt("12586269025")!, .one))))
        #expect(MathOperations.fibonacci(CalcValue(100)) == .real(.rational(Rational(BigInt("354224848179261915075")!, .one))))
        #expect(MathOperations.fibonacci(CalcValue(-1)).isError)
        #expect(MathOperations.fibonacci(CalcValue(1001)).isError)
    }

    @Test("Next prime (P≥x)")
    func nextPrime() {
        #expect(MathOperations.nextPrime(CalcValue(-5)) == CalcValue(2))
        #expect(MathOperations.nextPrime(CalcValue(1)) == CalcValue(2))
        #expect(MathOperations.nextPrime(CalcValue(2)) == CalcValue(2))
        #expect(MathOperations.nextPrime(CalcValue(10)) == CalcValue(11))
        #expect(MathOperations.nextPrime(CalcValue(100)) == CalcValue(101))
        #expect(MathOperations.nextPrime(CalcValue(BigDecimal("100.1")!)) == CalcValue(101))
    }

    @Test("Floor, Ceil, IntPart, FracPart, Round, and Random")
    func roundingAndParts() {
        let pos = CalcValue(BigDecimal("3.75")!)
        let neg = CalcValue(BigDecimal("-3.75")!)

        #expect(MathOperations.floor(pos) == CalcValue(3))
        #expect(MathOperations.floor(neg) == CalcValue(-4))
        #expect(MathOperations.ceil(pos) == CalcValue(4))
        #expect(MathOperations.ceil(neg) == CalcValue(-3))

        #expect(MathOperations.intPart(pos) == CalcValue(3))
        #expect(MathOperations.intPart(neg) == CalcValue(-3))
        #expect(MathOperations.fracPart(pos) == CalcValue(BigDecimal("0.75")!))
        #expect(MathOperations.fracPart(neg) == CalcValue(BigDecimal("-0.75")!))

        #expect(MathOperations.round(CalcValue(BigDecimal("3.4")!)) == CalcValue(3))
        #expect(MathOperations.round(CalcValue(BigDecimal("3.5")!)) == CalcValue(4))
        #expect(MathOperations.round(CalcValue(BigDecimal("-3.5")!)) == CalcValue(-4))

        for _ in 0..<50 {
            let r = MathOperations.randomUnit().decimalValue!.doubleValue
            #expect(r >= 0.0 && r < 1.0)
        }
    }
}

// MARK: - Scientific Functions & Domain Errors

@Suite("Scientific MathOperations Full Coverage")
struct ScientificOperationsTests {

    @Test("Trigonometric & inverse trig in DEG, RAD, and GRAD")
    func trigModes() {
        // DEG
        #expect(MathOperations.sin(CalcValue(30), angleMode: .deg) == .real(.rational(Rational(1, 2))))
        #expect(MathOperations.cos(CalcValue(60), angleMode: .deg) == .real(.rational(Rational(1, 2))))
        #expect(MathOperations.tan(CalcValue(45), angleMode: .deg) == .one)

        // Inverse trig
        let asinHalf = MathOperations.asin(CalcValue(BigDecimal("0.5")!), angleMode: .deg)
        #expect((asinHalf.decimalValue! - BigDecimal(30)).magnitude < BigDecimal("1e-28")!)
        let acosHalf = MathOperations.acos(CalcValue(BigDecimal("0.5")!), angleMode: .deg)
        #expect((acosHalf.decimalValue! - BigDecimal(60)).magnitude < BigDecimal("1e-28")!)
        let atan1 = MathOperations.atan(.one, angleMode: .deg)
        #expect((atan1.decimalValue! - BigDecimal(45)).magnitude < BigDecimal("1e-28")!)

        // GRAD: 100 grad == 90 deg, 50 grad == 45 deg
        let sin100g = MathOperations.sin(CalcValue(100), angleMode: .grad)
        #expect((sin100g.decimalValue! - .one).magnitude < BigDecimal("1e-28")!)
        let tan50g = MathOperations.tan(CalcValue(50), angleMode: .grad)
        #expect((tan50g.decimalValue! - .one).magnitude < BigDecimal("1e-28")!)

        // Domain errors
        #expect(MathOperations.asin(CalcValue(2), angleMode: .deg).isError)
        #expect(MathOperations.acos(CalcValue(-2), angleMode: .rad).isError)
        #expect(MathOperations.tan(CalcValue(90), angleMode: .deg).isError)

        // Negative angles across all 4 quadrants in RAD (regression test for mod4 quadrant reduction)
        for angle in [-1.0, -2.0, -3.0, -4.0, -5.0, -6.0, -10.0] {
            let s = BigDecimal(angle).sinRadians().doubleValue
            let c = BigDecimal(angle).cosRadians().doubleValue
            #expect(abs(s - Foundation.sin(angle)) < 1e-12)
            #expect(abs(c - Foundation.cos(angle)) < 1e-12)
        }
    }

    @Test("Hyperbolic functions and identities")
    func hyperbolics() {
        let x = CalcValue(BigDecimal("1.5")!)
        let sh = MathOperations.sinh(x).decimalValue!
        let ch = MathOperations.cosh(x).decimalValue!
        let th = MathOperations.tanh(x).decimalValue!

        // cosh²(x) - sinh²(x) == 1
        #expect(((ch * ch - sh * sh) - .one).magnitude < BigDecimal("1e-30")!)
        // tanh(x) == sinh(x) / cosh(x)
        #expect((th - (sh / ch)).magnitude < BigDecimal("1e-30")!)

        // Round-trip inverse hyperbolics
        #expect((MathOperations.asinh(.real(ExactReal(sh))).decimalValue! - BigDecimal("1.5")!).magnitude < BigDecimal("1e-28")!)
        #expect((MathOperations.acosh(.real(ExactReal(ch))).decimalValue! - BigDecimal("1.5")!).magnitude < BigDecimal("1e-28")!)
        #expect((MathOperations.atanh(.real(ExactReal(th))).decimalValue! - BigDecimal("1.5")!).magnitude < BigDecimal("1e-28")!)

        // Domain errors
        #expect(MathOperations.acosh(CalcValue(BigDecimal("0.5")!)).isError)
        #expect(MathOperations.atanh(.one).isError)
    }

    @Test("Logarithms, exponentials, roots, combinatorics, and factorial")
    func logsRootsCombinatorics() {
        #expect((MathOperations.ln(.e).decimalValue! - .one).magnitude < BigDecimal("1e-30")!)
        #expect((MathOperations.exp(.zero).decimalValue! - .one).magnitude < BigDecimal("1e-30")!)
        #expect((MathOperations.log10(CalcValue(1000)).decimalValue! - BigDecimal(3)).magnitude < BigDecimal("1e-30")!)
        #expect(MathOperations.pow10(CalcValue(3)) == CalcValue(1000))
        #expect((MathOperations.log2(CalcValue(1024)).decimalValue! - BigDecimal(10)).magnitude < BigDecimal("1e-30")!)
        #expect(MathOperations.pow2(CalcValue(10)) == CalcValue(1024))

        // Domain errors and complex promotion for logs
        #expect(MathOperations.ln(.zero).isError)
        #expect(MathOperations.log10(.zero).isError)
        if case .complex(let lnNeg) = MathOperations.ln(CalcValue(-5)) {
            #expect((lnNeg.re - BigDecimal(5).ln()!).magnitude < BigDecimal("1e-28")!)
            #expect((lnNeg.im - BigDecimal.pi).magnitude < BigDecimal("1e-28")!)
        } else {
            Issue.record("Expected ln(-5) to promote to complex ln(5) + iπ")
        }

        // Powers & roots
        #expect(MathOperations.square(CalcValue(7)) == CalcValue(49))
        #expect(MathOperations.cube(CalcValue(-3)) == CalcValue(-27))
        #expect((MathOperations.cbrt(CalcValue(-27)).decimalValue! - BigDecimal(-3)).magnitude < BigDecimal("1e-28")!)
        #expect((MathOperations.nthRoot(CalcValue(-32), n: CalcValue(5)).decimalValue! - BigDecimal(-2)).magnitude < BigDecimal("1e-28")!)

        // sqrt(-1) promotes to complex i
        if case .complex(let z) = MathOperations.sqrt(CalcValue(-1)) {
            #expect(z.re.magnitude < BigDecimal("1e-30")!)
            #expect((z.im - .one).magnitude < BigDecimal("1e-30")!)
        } else {
            Issue.record("Expected sqrt(-1) to return complex i")
        }

        // Factorial, nCr, nPr, mod, reciprocal, percent
        #expect(MathOperations.factorial(.zero) == .one)
        #expect(MathOperations.factorial(CalcValue(6)) == CalcValue(720))
        #expect(MathOperations.factorial(CalcValue(-1)).isError)
        #expect(MathOperations.combinations(CalcValue(10), CalcValue(3)) == CalcValue(120))
        #expect(MathOperations.permutations(CalcValue(10), CalcValue(3)) == CalcValue(720))
        #expect(MathOperations.combinations(CalcValue(3), CalcValue(5)).isError)
        #expect(MathOperations.modulo(CalcValue(17), CalcValue(5)) == CalcValue(2))
        #expect(MathOperations.modulo(CalcValue(17), .zero).isError)
        #expect(MathOperations.reciprocal(CalcValue(4)) == .real(.rational(Rational(1, 4))))
        #expect(MathOperations.reciprocal(.zero).isError)
        #expect(MathOperations.percent(CalcValue(25)) == .real(.rational(Rational(1, 4))))
    }
}

// MARK: - Formatting & SI Prefixes

@Suite("CalcFormatter SI Prefixes, Complex & Grouping Tests")
struct CalcFormatterExtendedTests {

    @Test("All SI prefixes in ENG mode (f through P)")
    func allSIPrefixes() {
        let fmt = CalcFormatter(displayFormat: .eng(2), preferExact: false, useSIPrefixes: true)
        let cases: [(String, String)] = [
            ("2.5e-15", "2.50 f"),
            ("4.7e-12", "4.70 p"),
            ("1.2e-9", "1.20 n"),
            ("3.3e-6", "3.30 µ"),
            ("5.6e-3", "5.60 m"),
            ("42", "42.00"),
            ("4.7e3", "4.70 k"),
            ("2.4e6", "2.40 M"),
            ("3.2e9", "3.20 G"),
            ("1.5e12", "1.50 T"),
            ("8.1e15", "8.10 P")
        ]
        for (input, expected) in cases {
            let val = CalcValue(BigDecimal(input)!)
            #expect(fmt.format(val) == expected)
        }
    }

    @Test("ENG mode without SI prefixes uses ×10ⁿ")
    func engWithoutSIPrefixes() {
        let fmt = CalcFormatter(displayFormat: .eng(2), preferExact: false, useSIPrefixes: false)
        #expect(fmt.format(CalcValue(BigDecimal("4700")!)) == "4.70×10³")
        #expect(fmt.format(CalcValue(BigDecimal("0.0033")!)) == "3.30×10⁻³")
    }

    @Test("Thousands separator toggle and complex rectangular/polar formatting")
    func groupingAndComplexFormatting() {
        let val = CalcValue(1_234_567)
        #expect(CalcFormatter(displayFormat: .normal, useThousandsSeparator: true).format(val) == "1,234,567")
        #expect(CalcFormatter(displayFormat: .normal, useThousandsSeparator: false).format(val) == "1234567")

        let zPos = CalcValue.complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(4)))
        let zNeg = CalcValue.complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(-4)))
        let pureI = CalcValue.complex(ComplexNumber(re: .zero, im: .one))
        let fmt = CalcFormatter(displayFormat: .normal, angleMode: .deg)
        #expect(fmt.format(zPos) == "3 + 4i")
        #expect(fmt.format(zNeg) == "3 − 4i")
        #expect(fmt.format(pureI) == "i")

        let polar = MathOperations.toggleComplexForm(zPos)
        let polarStr = fmt.format(polar)
        #expect(polarStr.hasPrefix("5∠"))
        #expect(polarStr.hasSuffix("°"))
    }
}

// MARK: - Extended Complex, Base-N, Units, Matrices & Statistics

@Suite("Extended Complex, Base-N, Units, Matrices & Statistics")
struct ExtendedDomainsTests {

    @Test("Complex operations: Re, Im, arg, conj, divide, multiply")
    func complexOperations() {
        let z1 = CalcValue.complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(4)))
        let z2 = CalcValue.complex(ComplexNumber(re: BigDecimal(1), im: BigDecimal(-2)))
        #expect(MathOperations.realPart(z1) == CalcValue(3))
        #expect(MathOperations.imagPart(z1) == CalcValue(4))
        #expect(MathOperations.abs(z1) == CalcValue(5))
        #expect(MathOperations.conjugate(z1) == .complex(ComplexNumber(re: BigDecimal(3), im: BigDecimal(-4))))

        // (3+4i)(1-2i) = 11 - 2i
        let prod = MathOperations.multiply(z1, z2)
        #expect(prod == .complex(ComplexNumber(re: BigDecimal(11), im: BigDecimal(-2))))

        // (11 - 2i) / (1 - 2i) = 3 + 4i
        let quot = MathOperations.divide(prod, z2)
        if case .complex(let q) = quot {
            #expect((q.re - BigDecimal(3)).magnitude < BigDecimal("1e-30")!)
            #expect((q.im - BigDecimal(4)).magnitude < BigDecimal("1e-30")!)
        } else {
            Issue.record("Expected complex quotient")
        }

        // arg(i) = 90 deg
        let iVal = CalcValue.complex(ComplexNumber(re: .zero, im: .one))
        let argDeg = MathOperations.argument(iVal, angleMode: .deg)
        #expect((argDeg.decimalValue! - BigDecimal(90)).magnitude < BigDecimal("1e-28")!)
    }

    @Test("Base-N signed/unsigned, NOT, right shift, and base conversions")
    func baseNExtended() {
        let hexVal = BaseNInteger("0xFF", base: .hex, wordSize: .bits8, isSigned: true)!
        #expect(hexVal.signedValue == -1)
        #expect(hexVal.formatted(in: .dec) == "-1")

        let uVal = BaseNInteger("0xF0", base: .hex, wordSize: .bits8, isSigned: false)!
        #expect(uVal.bitwiseNot().formatted(in: .hex) == "0xF")
        #expect(uVal.shiftRight(4).unsignedValue == 15)
        #expect(uVal.formatted(in: .oct) == "0o360")

        // Division by zero returns nil
        let zero = BaseNInteger(rawBits: 0, wordSize: .bits8, isSigned: false, base: .dec)
        #expect((uVal / zero) == nil)
    }

    @Test("Units across categories, incompatible unit error, and CODATA constants")
    func unitsAndConstants() {
        let km = UnitCatalog.unit(symbol: "km")!
        let mi = UnitCatalog.unit(symbol: "mi")!
        let kg = UnitCatalog.unit(symbol: "kg")!
        let lb = UnitCatalog.unit(symbol: "lb")!
        let c = UnitCatalog.unit(symbol: "°C")!
        let k = UnitCatalog.unit(symbol: "K")!

        // 100 km -> mi (~62.13711922)
        let miles = UnitQuantity(value: BigDecimal(100), unit: km).converted(to: mi)!
        #expect(abs(miles.value.doubleValue - 62.13711922) < 1e-5)

        // 1 kg -> lb (~2.20462262)
        let lbs = UnitQuantity(value: .one, unit: kg).converted(to: lb)!
        #expect(abs(lbs.value.doubleValue - 2.20462262) < 1e-5)

        // 0 °C -> 273.15 K
        let freezingK = UnitQuantity(value: .zero, unit: c).converted(to: k)!
        #expect((freezingK.value - BigDecimal("273.15")!).magnitude < BigDecimal("1e-25")!)

        // Incompatible addition returns nil (and MathOperations returns error)
        let len = CalcValue.quantity(UnitQuantity(value: .one, unit: km))
        let mass = CalcValue.quantity(UnitQuantity(value: .one, unit: kg))
        #expect(MathOperations.add(len, mass).isError)

        // CODATA physical constants exist
        #expect(UnitCatalog.physicalConstants.count >= 10)
        #expect(UnitCatalog.physicalConstants.contains { $0.symbol == "c" })
        #expect(UnitCatalog.physicalConstants.contains { $0.symbol == "h" })
        #expect(UnitCatalog.physicalConstants.contains { $0.symbol == "N_A" })
    }

    @Test("Matrix transpose, RREF, 3×3 determinant, singular inverse, and mismatch errors")
    func matrixExtended() {
        let m3 = MatrixValue(elements: [
            [BigDecimal(1), BigDecimal(2), BigDecimal(3)],
            [BigDecimal(0), BigDecimal(1), BigDecimal(4)],
            [BigDecimal(5), BigDecimal(6), BigDecimal(0)]
        ])!
        #expect(m3.determinant() == BigDecimal(1))

        let tr = m3.transposed()
        #expect(tr[0, 2] == BigDecimal(5))
        #expect(tr[2, 0] == BigDecimal(3))
        #expect(m3.trace() == BigDecimal(2))

        let rref = m3.rref()
        #expect((rref[0, 0] - .one).magnitude < BigDecimal("1e-28")!)
        #expect((rref[1, 1] - .one).magnitude < BigDecimal("1e-28")!)
        #expect((rref[2, 2] - .one).magnitude < BigDecimal("1e-28")!)

        // Singular matrix has determinant 0 and nil inverse
        let singular = MatrixValue(elements: [
            [BigDecimal(1), BigDecimal(2)],
            [BigDecimal(2), BigDecimal(4)]
        ])!
        #expect(singular.determinant() == .zero)
        #expect(singular.inverse() == nil)

        // Dimension mismatch returns error in MathOperations
        let m2 = MatrixValue.identity(2)
        #expect(MathOperations.add(.matrix(m3), .matrix(m2)).isError)
        #expect(MathOperations.multiply(.matrix(m3), .matrix(m2)).isError)
    }

    @Test("All regression kinds and probability distributions (Poisson, Student-t, Chi-Square)")
    func regressionsAndDistributions() {
        // Quadratic: y = 1 + 2x + 3x²
        let qxs = [0.0, 1.0, 2.0, 3.0, 4.0]
        let qys = qxs.map { 1.0 + 2.0 * $0 + 3.0 * $0 * $0 }
        let quad = StatisticsEngine.regression(.quadratic, xs: qxs, ys: qys)!
        #expect(abs(quad.coefficients[0] - 1.0) < 1e-8)
        #expect(abs(quad.coefficients[1] - 2.0) < 1e-8)
        #expect(abs(quad.coefficients[2] - 3.0) < 1e-8)
        #expect(abs(quad.rSquared - 1.0) < 1e-8)
        #expect(abs(quad.predict(5.0) - 86.0) < 1e-6)

        // Exponential: y = 2 * e^(0.5x)
        let exs = [0.0, 1.0, 2.0, 3.0]
        let eys = exs.map { 2.0 * exp(0.5 * $0) }
        let expReg = StatisticsEngine.regression(.exponential, xs: exs, ys: eys)!
        #expect(abs(expReg.coefficients[0] - 2.0) < 1e-6)
        #expect(abs(expReg.coefficients[1] - 0.5) < 1e-6)

        // Logarithmic: y = 3 + 2 ln(x)
        let lxs = [1.0, 2.0, 4.0, 8.0]
        let lys = lxs.map { 3.0 + 2.0 * log($0) }
        let logReg = StatisticsEngine.regression(.logarithmic, xs: lxs, ys: lys)!
        #expect(abs(logReg.coefficients[0] - 3.0) < 1e-6)
        #expect(abs(logReg.coefficients[1] - 2.0) < 1e-6)

        // Power: y = 5 * x^2
        let pxs = [1.0, 2.0, 3.0, 4.0]
        let pys = pxs.map { 5.0 * pow($0, 2.0) }
        let powReg = StatisticsEngine.regression(.power, xs: pxs, ys: pys)!
        #expect(abs(powReg.coefficients[0] - 5.0) < 1e-6)
        #expect(abs(powReg.coefficients[1] - 2.0) < 1e-6)

        // Distributions
        let pois = StatisticsEngine.poissonPMF(k: 3, lambda: 2.0)
        #expect(abs(pois - (pow(2.0, 3.0) * exp(-2.0) / 6.0)) < 1e-8)
        let poisCDF = StatisticsEngine.poissonCDF(k: 3, lambda: 2.0)
        #expect(poisCDF > pois && poisCDF < 1.0)

        let binomCDF = StatisticsEngine.binomialCDF(k: 5, n: 10, p: 0.5)
        #expect(abs(binomCDF - 0.623046875) < 1e-6)

        let tPDF = StatisticsEngine.studentTPDF(t: 0.0, df: 10.0)
        #expect(tPDF > 0.38 && tPDF < 0.40)

        let chi2 = StatisticsEngine.chiSquarePDF(x: 2.0, df: 2.0)
        #expect(abs(chi2 - (0.5 * exp(-1.0))) < 1e-8)
    }

    @Test("nextPrime guards huge inputs without trapping and starts negative inputs at 2")
    func nextPrimeOverflowGuard() {
        let huge = CalcValue(BigDecimal("1e30")!)
        if case .error = MathOperations.nextPrime(huge) {
            // expected domain error, not a fatal Int overflow trap
        } else {
            Issue.record("Expected error for nextPrime(1e30)")
        }

        let negHuge = CalcValue(BigDecimal("-1e30")!)
        #expect(MathOperations.nextPrime(negHuge) == CalcValue(2))
        #expect(MathOperations.nextPrime(CalcValue(10)) == CalcValue(11))

        // Extreme exponents must return immediately instead of materializing huge powers of 10.
        if case .error = MathOperations.nextPrime(CalcValue(BigDecimal("1e5000")!)) {
        } else {
            Issue.record("Expected error for nextPrime(1e5000)")
        }
        #expect(MathOperations.nextPrime(CalcValue(BigDecimal("1e-5000")!)) == CalcValue(2))
    }
}

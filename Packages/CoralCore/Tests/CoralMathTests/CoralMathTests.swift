import Testing
@testable import CoralMath

@Suite("BigInt Tests")
struct BigIntTests {
    @Test("Basic arithmetic and large multiplication")
    func basicArithmetic() {
        let a = BigInt("123456789012345678901234567890")!
        let b = BigInt("987654321098765432109876543210")!
        #expect((a + b).description == "1111111110111111111011111111100")
        #expect((b - a).description == "864197532086419753208641975320")
        #expect((a - b).description == "-864197532086419753208641975320")
        #expect((BigInt(123456789) * BigInt(987654321)).description == "121932631112635269")
    }

    @Test("Multi-limb division and remainder (Knuth D)")
    func multiLimbDivision() {
        let a = BigInt("1234567890123456789012345678901234567890")!
        let b = BigInt("98765432109876543210")!
        let (q, r) = a.quotientAndRemainder(dividingBy: b)
        #expect(q * b + r == a)
        #expect(r >= .zero && r < b)
    }

    @Test("GCD and integer square root")
    func gcdAndSqrt() {
        #expect(BigInt.gcd(BigInt(48), BigInt(18)) == BigInt(6))
        #expect(BigInt.gcd(BigInt(-1071), BigInt(462)) == BigInt(21))
        #expect(BigInt(144).integerSquareRoot() == BigInt(12))
        #expect(BigInt(150).integerSquareRoot() == BigInt(12))
        let big = BigInt.pow10(40)
        #expect(big.integerSquareRoot() == BigInt.pow10(20))
    }
}

@Suite("BigDecimal Tests")
struct BigDecimalTests {
    @Test("Exact decimal arithmetic eliminates binary float artifacts")
    func exactDecimalArithmetic() {
        let a = BigDecimal("0.1")!
        let b = BigDecimal("0.2")!
        let c = BigDecimal("0.3")!
        #expect(a + b == c)
        #expect((BigDecimal("1.005")! - BigDecimal("0.005")!) == BigDecimal.one)
    }

    @Test("High-precision division and sqrt")
    func divisionAndSqrt() {
        let oneThird = BigDecimal.one / BigDecimal(3)
        #expect(oneThird.description.hasPrefix("0.333333333333333"))
        let sqrt2 = BigDecimal(2).squareRoot()!
        let diff = (sqrt2 * sqrt2 - BigDecimal(2)).magnitude
        #expect(diff < BigDecimal("1e-35")!)
    }

    @Test("Transcendental functions accuracy")
    func transcendentals() {
        // exp(1) == e
        let eCalc = BigDecimal.one.exp()
        #expect((eCalc - BigDecimal.e).magnitude < BigDecimal("1e-34")!)

        // ln(e) == 1
        let lnE = BigDecimal.e.ln()!
        #expect((lnE - BigDecimal.one).magnitude < BigDecimal("1e-34")!)

        // sin(pi/6) == 0.5
        let sin30 = (BigDecimal.pi / BigDecimal(6)).sinRadians()
        #expect((sin30 - BigDecimal.half).magnitude < BigDecimal("1e-34")!)

        // cos(pi/3) == 0.5
        let cos60 = (BigDecimal.pi / BigDecimal(3)).cosRadians()
        #expect((cos60 - BigDecimal.half).magnitude < BigDecimal("1e-34")!)

        // atan(1) == pi/4
        let atan1 = BigDecimal.one.atanRadians()
        #expect((atan1 - BigDecimal.quarterPi).magnitude < BigDecimal("1e-34")!)

        // Gamma(5) == 24 and Gamma(0.5) == sqrt(pi)
        let g5 = BigDecimal(5).gamma()!
        #expect(g5 == BigDecimal(24))
        let gHalf = BigDecimal.half.gamma()!
        let sqrtPi = BigDecimal.pi.squareRoot()!
        #expect((gHalf - sqrtPi).magnitude < BigDecimal("1e-25")!)
    }
}

@Suite("ExactReal & MathOperations Tests")
struct ExactRealTests {
    @Test("Exact fraction arithmetic and S↔D")
    func exactFractions() {
        let oneThird = MathOperations.divide(CalcValue(1), CalcValue(3))
        let oneSixth = MathOperations.divide(CalcValue(1), CalcValue(6))
        let sum = MathOperations.add(oneThird, oneSixth)
        #expect(sum == .real(.rational(Rational(1, 2))))

        let exactFmt = CalcFormatter(displayFormat: .normal, preferExact: true)
        let decFmt = CalcFormatter(displayFormat: .normal, preferExact: false)
        #expect(exactFmt.format(sum) == "1/2")
        #expect(decFmt.format(sum) == "0.5")
    }

    @Test("Exact radicals and special trig angles")
    func exactRadicalsAndTrig() {
        let sqrt8 = MathOperations.sqrt(CalcValue(8))
        #expect(sqrt8 == .real(.radical(coeff: Rational(2), radicand: BigInt(2))))
        #expect(CalcFormatter().format(sqrt8) == "2√2")

        let sin30 = MathOperations.sin(CalcValue(30), angleMode: .deg)
        #expect(CalcFormatter().format(sin30) == "1/2")

        let cos45 = MathOperations.cos(CalcValue(45), angleMode: .deg)
        #expect(CalcFormatter().format(cos45) == "√2/2")

        let tan60 = MathOperations.tan(CalcValue(60), angleMode: .deg)
        #expect(CalcFormatter().format(tan60) == "√3")

        let tan90 = MathOperations.tan(CalcValue(90), angleMode: .deg)
        #expect(tan90.isError)

        // Radian pi/6
        let piOver6 = MathOperations.divide(.pi, CalcValue(6))
        let sinPi6 = MathOperations.sin(piOver6, angleMode: .rad)
        #expect(CalcFormatter().format(sinPi6) == "1/2")
    }

    @Test("Display formats: NORM, FIX, SCI, ENG")
    func displayFormats() {
        let val = CalcValue(BigDecimal("12345.6789")!)
        #expect(CalcFormatter(displayFormat: .normal, preferExact: false).format(val) == "12,345.6789")
        #expect(CalcFormatter(displayFormat: .fix(2), preferExact: false).format(val) == "12,345.68")
        #expect(CalcFormatter(displayFormat: .sci(3), preferExact: false).format(val) == "1.235×10⁴")
        #expect(CalcFormatter(displayFormat: .eng(2), preferExact: false, useSIPrefixes: true).format(val) == "12.35 k")
        #expect(CalcFormatter(displayFormat: .eng(2), preferExact: false, useSIPrefixes: false).format(val) == "12.35×10³")
    }
}

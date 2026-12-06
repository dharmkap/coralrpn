import Testing
@testable import CoralMath

@Suite("Phase 3: Complex, Base-N & Units Tests")
struct Phase3MathTests {
    @Test("Complex arithmetic, polar form, and Euler's identity e^(iπ) + 1 = 0")
    func complexEulerAndArithmetic() {
        let a = ComplexNumber(re: BigDecimal(3), im: BigDecimal(4))
        #expect(a.magnitude == BigDecimal(5))
        #expect(a.conjugate == ComplexNumber(re: BigDecimal(3), im: BigDecimal(-4)))

        // Euler's identity: e^(i*pi) + 1 == 0
        let iPi = ComplexNumber(re: .zero, im: .pi)
        let eIPi = iPi.exp()
        #expect((eIPi.re + BigDecimal.one).magnitude < BigDecimal("1e-34")!)
        #expect(eIPi.im.magnitude < BigDecimal("1e-34")!)

        // sqrt(-4) promotes to 2i
        let sq = MathOperations.sqrt(CalcValue(-4))
        if case .complex(let z) = sq {
            #expect(z.re.magnitude < BigDecimal("1e-30")!)
            #expect((z.im - BigDecimal(2)).magnitude < BigDecimal("1e-30")!)
        } else {
            Issue.record("Expected complex result for sqrt(-4)")
        }
    }

    @Test("Base-N programmer integer arithmetic, signed/unsigned, and bitwise ops")
    func baseNProgrammer() {
        let ff = BaseNInteger("0xFF", base: .hex, wordSize: .bits8, isSigned: false)!
        #expect(ff.unsignedValue == 255)
        let wrapped = ff + BaseNInteger(rawBits: 1, wordSize: .bits8, isSigned: false, base: .hex)
        #expect(wrapped.unsignedValue == 0)

        let a = BaseNInteger("0b1010", base: .bin, wordSize: .bits8, isSigned: false)!
        let b = BaseNInteger("0b1100", base: .bin, wordSize: .bits8, isSigned: false)!
        #expect(a.bitwiseAnd(b).formatted(in: .bin) == "0b1000")
        #expect(a.bitwiseOr(b).formatted(in: .bin) == "0b1110")
        #expect(a.bitwiseXor(b).formatted(in: .bin) == "0b110")
        #expect(a.shiftLeft(1).unsignedValue == 20)
    }

    @Test("Unit conversions, temperature offsets, and dimensional simplification")
    func unitsAndDimensionalAnalysis() {
        let m = UnitCatalog.unit(symbol: "m")!
        let cm = UnitCatalog.unit(symbol: "cm")!
        let n = UnitCatalog.unit(symbol: "N")!
        let c = UnitCatalog.unit(symbol: "°C")!
        let f = UnitCatalog.unit(symbol: "°F")!

        // 1 m + 50 cm = 1.5 m
        let q1 = UnitQuantity(value: .one, unit: m)
        let q2 = UnitQuantity(value: BigDecimal(50), unit: cm)
        let sum = (q1 + q2)!
        #expect(sum.unitSymbol == "m")
        #expect(sum.value == BigDecimal("1.5")!)

        // 10 N * 5 m = 50 J
        let force = UnitQuantity(value: BigDecimal(10), unit: n)
        let dist = UnitQuantity(value: BigDecimal(5), unit: m)
        let work = force * dist
        #expect(work.unitSymbol == "J")
        #expect(work.value == BigDecimal(50))

        // 100 °C == 212 °F
        let boiling = UnitQuantity(value: BigDecimal(100), unit: c).converted(to: f)!
        #expect((boiling.value - BigDecimal(212)).magnitude < BigDecimal("1e-30")!)
    }
}

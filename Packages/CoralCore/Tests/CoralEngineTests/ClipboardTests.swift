import Testing
import CoralMath
@testable import CoralEngine

@Suite("Paste onto the display")
struct ClipboardTests {
    @Test("numbers, separators, base prefixes, expressions, junk")
    func paste() {
        var e = CalculatorEngine()
        #expect(e.valueFromPaste(" 1,024.5\n").map(e.format) == "2049/2")  // exact, like a typed 1024.5
        #expect(e.valueFromPaste(" 1,024.5\n")?.decimalValue == BigDecimal("1024.5"))
        #expect(e.valueFromPaste("−3 × 4").map(e.format) == "-12")
        #expect(e.valueFromPaste("0xFF").map(e.format) == e.format(.integer(BaseNInteger("FF", base: .hex)!)))
        #expect(e.valueFromPaste("2/3").map(e.format) == "2/3")
        #expect(e.valueFromPaste("hello") == nil)
        #expect(e.valueFromPaste("   ") == nil)
        e.perform(.convertBase(.hex))
        #expect(e.valueFromPaste("1A") != nil)
    }
}

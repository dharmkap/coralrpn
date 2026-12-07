import Foundation
import Testing
import CoralMath
@testable import CoralEngine

@Suite("Backup format (shared with Android)")
struct CoralBackupCoreTests {
    let formula = UserFormula(name: "hyp", parameters: ["a", "b"], body: "sqrt(a^2 + b^2)")
    let program = KeystrokeProgram(name: "push", steps: [.action(.pushValue(CalcValue(BigDecimal("0.5")!))), .rtn])

    @Test("Round-trips; merging the same file twice adds nothing")
    func roundTrip() throws {
        let decoded = try CoralBackup.decode(CoralBackup(formulas: [formula], programs: [program]).encoded())
        #expect(decoded.formulas == [formula] && decoded.programs == [program])
        var fs: [UserFormula] = [], ps: [KeystrokeProgram] = []
        #expect(decoded.merged(into: &fs, &ps) == (2, 0))
        #expect(decoded.merged(into: &fs, &ps) == (0, 2))
    }

    @Test("Rejects oversized, newer, out-of-range and non-backup files")
    func rejects() throws {
        let text = String(decoding: try CoralBackup(formulas: [], programs: [program]).encoded(), as: UTF8.self)
        let huge = text.replacingOccurrences(of: "\"exponent\" : -1", with: "\"exponent\" : -99999999")
        #expect(huge != text)
        #expect(throws: CoralBackup.ImportError.numberOutOfRange) { try CoralBackup.decode(Data(huge.utf8)) }
        let newerSteps = text.replacingOccurrences(of: "\"stepsVersion\" : 1", with: "\"stepsVersion\" : 2")
        #expect(throws: CoralBackup.ImportError.newerVersion(2)) { try CoralBackup.decode(Data(newerSteps.utf8)) }
        #expect(throws: CoralBackup.ImportError.newerVersion(2)) { try CoralBackup.decode(Data(#"{"version": 2, "formulas": [], "programs": [], "x": 1}"#.utf8)) }
        #expect(throws: CoralBackup.ImportError.tooLarge) { try CoralBackup.decode(Data(count: CoralBackup.maxImportBytes + 1)) }
        #expect(throws: CoralBackup.ImportError.unreadable) { try CoralBackup.decode(Data(#"{"hello": 1}"#.utf8)) }
    }

    @Test("Dates are seconds since 2001-01-01, the format Android must read")
    func dateFormat() throws {
        let f = UserFormula(name: "d", parameters: ["x"], body: "x", updatedAt: Date(timeIntervalSinceReferenceDate: 1000))
        let json = String(decoding: try CoralBackup(formulas: [f], programs: []).encoded(), as: UTF8.self)
        #expect(json.contains("\"updatedAt\" : 1000"))
    }
}

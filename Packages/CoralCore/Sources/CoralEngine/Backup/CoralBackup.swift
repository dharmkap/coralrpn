// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif
import CoralMath

/// Formulas and keystroke programs as a shareable JSON file. Both apps read and write this format;
/// each platform adds its own share and import UI.
public struct CoralBackup: Codable, Equatable, Sendable {
    public static let currentVersion = 1
    /// Import files are user-supplied: anything bigger than this is not a Coral backup.
    public static let maxImportBytes = 1_000_000
    /// 256 × 32-bit limbs ≈ 2,466 digits: far above exact results like F₁₀₀₀ (209 digits).
    public static let maxImportLimbs = 256

    public var version: Int = currentVersion
    public var formulas: [UserFormula]
    public var programs: [KeystrokeProgram]

    public init(version: Int = CoralBackup.currentVersion, formulas: [UserFormula], programs: [KeystrokeProgram]) {
        self.version = version
        self.formulas = formulas
        self.programs = programs
    }

    public enum ImportError: LocalizedError, Equatable, Sendable {
        case tooLarge, unreadable, newerVersion(Int), numberOutOfRange
        public var errorDescription: String? {
            switch self {
            case .tooLarge: return "That file is too large to be a Coral backup."
            case .unreadable: return "That file isn't a Coral formulas & programs backup."
            case .newerVersion(let v): return "This backup was made by a newer version of Coral (format \(v)). Update Coral to import it."
            case .numberOutOfRange: return "This backup contains a number too large for Coral to use safely."
            }
        }
    }

    public func encoded() throws -> Data {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(self)
    }

    public static func decode(_ data: Data) throws -> CoralBackup {
        guard data.count <= maxImportBytes else { throw ImportError.tooLarge }
        guard let json = try? JSONDecoder().decode(JSONNode.self, from: data) else { throw ImportError.unreadable }
        // Programs can embed pushed values that skip text-entry limits: a decoded BigDecimal exponent
        // (arithmetic on 1e99999999 materializes 10^exponent) or a huge BigInt in a rational both hang.
        guard numbersInRange(json) else { throw ImportError.numberOutOfRange }
        // Checked before decoding: a newer program may use keys this version can't decode at all.
        let programs = json["programs"]?.array ?? []
        if let v = programs.compactMap({ $0["stepsVersion"]?.int }).max(), v > KeystrokeProgram.currentStepsVersion {
            throw ImportError.newerVersion(v)
        }
        guard let backup = try? JSONDecoder().decode(CoralBackup.self, from: data) else {
            if let v = json["version"]?.int, v > currentVersion { throw ImportError.newerVersion(v) }
            throw ImportError.unreadable
        }
        guard backup.version <= currentVersion else { throw ImportError.newerVersion(backup.version) }
        return backup
    }

    private static func numbersInRange(_ node: JSONNode) -> Bool {
        switch node {
        case .object(let dict):
            if case .number(let e) = dict["exponent"], abs(e) > Double(BigDecimal.maxEntryExponent) { return false }
            if let limbs = dict["limbs"]?.array, limbs.count > maxImportLimbs { return false }
            return dict.values.allSatisfy(numbersInRange)
        case .array(let arr): return arr.allSatisfy(numbersInRange)
        default: return true
        }
    }

    /// Appends items whose id isn't already present; re-importing the same file adds nothing.
    public func merged(into formulas: inout [UserFormula], _ programs: inout [KeystrokeProgram]) -> (added: Int, skipped: Int) {
        let fIDs = Set(formulas.map(\.id)), pIDs = Set(programs.map(\.id))
        let newF = self.formulas.filter { !fIDs.contains($0.id) }
        let newP = self.programs.filter { !pIDs.contains($0.id) }
        formulas += newF
        programs += newP
        let added = newF.count + newP.count
        return (added, self.formulas.count + self.programs.count - added)
    }
}

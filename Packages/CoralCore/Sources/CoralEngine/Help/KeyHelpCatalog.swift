// FoundationEssentials on Android: full Foundation links ICU's 34 MB of Unicode data, which Coral never uses.
// Elsewhere this file needs full Foundation for Bundle.module (the key help JSON).
#if os(Android)
import FoundationEssentials
#else
import Foundation
#endif
#if canImport(Android)
import Android
#elseif canImport(Glibc)
import Glibc
#endif

public struct FunctionHelpDetail: Hashable, Identifiable, Codable, Sendable {
    public var id: String { "\(label)-\(title)" }
    public let label: String
    public let title: String
    public let summary: String
    public let rpnUsage: String
    public let algUsage: String
    public let example: String

    public init(label: String, title: String, summary: String, rpnUsage: String, algUsage: String, example: String) {
        self.label = label
        self.title = title
        self.summary = summary
        self.rpnUsage = rpnUsage
        self.algUsage = algUsage
        self.example = example
    }
}

public struct KeyHelpEntry: Identifiable, Hashable, Sendable {
    public var id: String { "\(primary.label)|\(secondary?.label ?? "")" }
    public let primary: FunctionHelpDetail
    public let secondary: FunctionHelpDetail?
}

public enum KeyHelpCatalog {
    public static func entry(primary: String, secondary: String?) -> KeyHelpEntry {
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

    /// Every key's help text, from key-help.json: the same file the Android app reads.
    static let entries: [String: FunctionHelpDetail] = {
        #if os(Android)
        return [:]  // Android reads key-help.json from its assets; the bridge is built without the resource.
        #else
        guard let url = Bundle.module.url(forResource: "key-help", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: FunctionHelpDetail].self, from: data) else {
            assertionFailure("key-help.json missing or unreadable")
            return [:]
        }
        return decoded
        #endif
    }()
}

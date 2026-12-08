import Testing
@testable import CoralEngine

@Suite("Key help catalog (key-help.json, shared with Android)")
struct KeyHelpCatalogCoreTests {
    @Test("Loads every key from the bundled JSON")
    func loads() {
        #expect(KeyHelpCatalog.entries.count == 129)
        for (key, d) in KeyHelpCatalog.entries {
            #expect(!d.title.isEmpty && !d.summary.isEmpty, "\(key)")
        }
        #expect(KeyHelpCatalog.entry(primary: "sin", secondary: "sin⁻¹").primary.title == "Sine")
    }

    @Test("Unknown keys get generic help instead of nothing")
    func fallback() {
        #expect(KeyHelpCatalog.entry(primary: "ZZZ", secondary: nil).primary.summary == "Executes the ZZZ operation.")
    }
}

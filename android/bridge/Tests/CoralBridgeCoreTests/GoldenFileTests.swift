import CoralGolden
import Foundation
import Testing

@Test("shared/golden/vectors.json matches the engine (regenerate with swift run coral-golden)")
func goldenFileIsCurrent() throws {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("../../shared/golden/vectors.json").standardizedFileURL
    let committed = try String(contentsOf: url, encoding: .utf8)
    #expect(committed == GoldenVectors.fileContents())
}

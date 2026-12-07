import CoreTransferable
import UniformTypeIdentifiers
import CoralEngine

// The backup format and its import rules live in CoralEngine (shared with Android); sharing is Apple-only.
extension CoralBackup: @retroactive Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { try $0.encoded() }
            .suggestedFileName("Coral Formulas & Programs.json")
    }
}

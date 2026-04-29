import Foundation

struct DisplaySegment: Equatable, Sendable {
    let index: Int
    let text: String
}

struct PreparedDocument: Sendable {
    let sourceURL: URL
    let kind: SupportedDocumentKind
    let rawText: String
    let normalizedText: String
    let segments: [DisplaySegment]
}

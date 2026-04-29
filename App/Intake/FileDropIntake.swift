import Foundation

struct FileDropIntake {
    let extractor: TextExtractor
    let segmenter: TextSegmenter

    init(
        extractor: TextExtractor = TextExtractor(),
        segmenter: TextSegmenter = TextSegmenter()
    ) {
        self.extractor = extractor
        self.segmenter = segmenter
    }

    func canAccept(_ urls: [URL]) -> Bool {
        guard urls.count == 1, let url = urls.first else {
            return false
        }

        return (try? SupportedDocumentKind(url: url)) != nil
    }

    func loadDocument(from url: URL) throws -> PreparedDocument {
        let extraction = try extractor.extractText(from: url)
        let normalizedText = segmenter.normalize(extraction.rawText)
        let segments = segmenter.segment(normalizedText)

        return PreparedDocument(
            sourceURL: url,
            kind: extraction.kind,
            rawText: extraction.rawText,
            normalizedText: normalizedText,
            segments: segments
        )
    }
}

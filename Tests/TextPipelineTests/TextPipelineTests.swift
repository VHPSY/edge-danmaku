import CoreGraphics
import Foundation
import Testing
@testable import EdgeDanmakuApp

struct TextPipelineTests {
    private var samplesRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Samples", isDirectory: true)
    }

    @Test
    func textExtractorReadsTextFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.txt")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .text)
        #expect(extraction.rawText.contains("屏幕边缘"))
    }

    @Test
    func textExtractorReadsPDFFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.pdf")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .pdf)
        #expect(extraction.rawText.contains("边缘"))
    }

    @Test
    func segmenterPrefersSentenceBoundaries() {
        let segmenter = TextSegmenter(preferredSegmentLength: 20, absoluteSegmentLength: 26)
        let segments = segmenter.segment("第一句比较短。第二句也比较短！第三句稍微长一点，但是仍然应该被稳定切开。")

        #expect(segments.count >= 3)
        #expect(segments[0].text == "第一句比较短。")
        #expect(segments[1].text == "第二句也比较短！")
    }

    @Test
    func fileDropIntakeBuildsPreparedDocument() throws {
        let url = samplesRoot.appendingPathComponent("sample.txt")
        let document = try FileDropIntake().loadDocument(from: url)

        #expect(document.kind == .text)
        #expect(!document.normalizedText.isEmpty)
        #expect(document.segments.count >= 3)
    }

    @Test
    func textExtractorReadsMarkdownFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.markdown")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .text)
        #expect(extraction.rawText.contains("边缘弹幕阅读器"))
    }

    @Test
    func textExtractorReadsRTFFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.rtf")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .rtf)
        #expect(extraction.rawText.contains("边缘弹幕"))
    }

    @Test
    func fileDropIntakeBuildsPreparedDocumentFromMarkdown() throws {
        let url = samplesRoot.appendingPathComponent("sample.markdown")
        let document = try FileDropIntake().loadDocument(from: url)

        #expect(document.kind == .text)
        #expect(!document.normalizedText.isEmpty)
        #expect(document.segments.count >= 2)
    }

    @Test
    func fileDropIntakeBuildsPreparedDocumentFromRTF() throws {
        let url = samplesRoot.appendingPathComponent("sample.rtf")
        let document = try FileDropIntake().loadDocument(from: url)

        #expect(document.kind == .rtf)
        #expect(!document.normalizedText.isEmpty)
        #expect(document.segments.count >= 1)
    }

    @Test
    func unsupportedFilesAreRejected() {
        let url = URL(fileURLWithPath: "/tmp/demo.png")

        #expect(throws: IntakeError.unsupportedFileType("png")) {
            _ = try SupportedDocumentKind(url: url)
        }
    }

    @Test
    func rtfDocumentKindIsRecognized() throws {
        let url = URL(fileURLWithPath: "/tmp/demo.rtf")
        let kind = try SupportedDocumentKind(url: url)
        #expect(kind == .rtf)
    }

    @Test
    func markdownDocumentKindFallsBackToText() throws {
        let url = URL(fileURLWithPath: "/tmp/demo.markdown")
        let kind = try SupportedDocumentKind(url: url)
        #expect(kind == .text)
    }

    @Test
    func textExtractorReadsHTMLFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.html")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .html)
        #expect(extraction.rawText.contains("边缘弹幕阅读器"))
    }

    @Test
    func textExtractorReadsHTMFixture() throws {
        let url = samplesRoot.appendingPathComponent("sample.htm")
        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .html)
        #expect(extraction.rawText.contains("边缘弹幕阅读器"))
    }

    @Test
    func fileDropIntakeBuildsPreparedDocumentFromHTML() throws {
        let url = samplesRoot.appendingPathComponent("sample.html")
        let document = try FileDropIntake().loadDocument(from: url)

        #expect(document.kind == .html)
        #expect(!document.normalizedText.isEmpty)
        #expect(document.segments.count >= 1)
    }

    @Test
    func htmlDocumentKindIsRecognized() throws {
        let htmlURL = URL(fileURLWithPath: "/tmp/demo.html")
        let htmURL = URL(fileURLWithPath: "/tmp/demo.htm")

        #expect(try SupportedDocumentKind(url: htmlURL) == .html)
        #expect(try SupportedDocumentKind(url: htmURL) == .html)
    }

    // MARK: - Encoding and edge-case fixtures

    private func tempFixture(_ data: Data, name: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("j2-\(name)")
        try data.write(to: url)
        return url
    }

    @Test
    func textExtractorStripsUTF8BOM() throws {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data("边缘弹幕阅读器测试。\n第二行内容。".utf8))
        let url = try tempFixture(data, name: "utf8bom.txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .text)
        #expect(extraction.rawText.contains("边缘弹幕阅读器测试"))
        #expect(!extraction.rawText.hasPrefix("\u{FEFF}"))
    }

    @Test
    func textExtractorRejectsEmptyFile() throws {
        let url = try tempFixture(Data(), name: "empty.txt")
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(throws: IntakeError.extractedTextWasEmpty) {
            _ = try TextExtractor().extractText(from: url)
        }
    }

    @Test
    func textExtractorRejectsWhitespaceOnlyFile() throws {
        let url = try tempFixture(Data("   \n\t\n  \n".utf8), name: "whitespace.txt")
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(throws: IntakeError.extractedTextWasEmpty) {
            _ = try TextExtractor().extractText(from: url)
        }
    }

    @Test
    func textExtractorFallsBackToGB18030() throws {
        let data = Data([
            0xB1, 0xDF, 0xD4, 0xB5, 0xB5, 0xAF, 0xC4, 0xBB,
            0xD4, 0xC4, 0xB6, 0xC1, 0xC6, 0xF7, 0xB2, 0xE2,
            0xCA, 0xD4, 0xA1, 0xA3,
        ])
        let url = try tempFixture(data, name: "gb18030.txt")
        defer { try? FileManager.default.removeItem(at: url) }

        let extraction = try TextExtractor().extractText(from: url)

        #expect(extraction.kind == .text)
        #expect(extraction.rawText.contains("边缘弹幕阅读器测试"))
    }

    @Test
    func htmlExtractorThrowsUnreadableHTMLForMissingFile() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-j2-test.html")

        #expect(throws: IntakeError.unreadableHTML) {
            _ = try TextExtractor().extractText(from: url)
        }
    }

    @Test
    func pdfExtractorThrowsUnreadablePDFForMissingFile() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-j2-test.pdf")

        #expect(throws: IntakeError.unreadablePDF) {
            _ = try TextExtractor().extractText(from: url)
        }
    }

    @Test
    func unreadableHTMLErrorDescriptionIsAccurate() {
        let error = IntakeError.unreadableHTML
        #expect(error.errorDescription?.contains("HTML") == true)
    }

    // MARK: - CJK punctuation preservation

    @Test
    func normalizerPreservesCJKPunctuation() {
        let segmenter = TextSegmenter(preferredSegmentLength: 20, absoluteSegmentLength: 26)
        let input = "  第一句，带有逗号；第二句！还有问号？  "
        let normalized = segmenter.normalize(input)

        #expect(normalized.contains("，"))
        #expect(normalized.contains("；"))
        #expect(normalized.contains("！"))
        #expect(normalized.contains("？"))
    }

    @Test
    func segmenterPreservesCJKPunctuation() {
        let segmenter = TextSegmenter(preferredSegmentLength: 20, absoluteSegmentLength: 26)
        let segments = segmenter.segment("短句。带逗号，和分号；以及感叹！还有问号？")

        let allText = segments.map(\.text).joined()
        #expect(allText.contains("。"))
        #expect(allText.contains("，"))
        #expect(allText.contains("；"))
        #expect(allText.contains("！"))
        #expect(allText.contains("？"))
    }

    // MARK: - Supported-format truthfulness

    @Test
    func supportedDocumentKindDisplayNamesAreAccurate() throws {
        #expect(SupportedDocumentKind.text.displayName == "Text (TXT, Markdown)")
        #expect(SupportedDocumentKind.pdf.displayName == "PDF")
        #expect(SupportedDocumentKind.rtf.displayName == "Rich Text (RTF)")
        #expect(SupportedDocumentKind.html.displayName == "HTML")
    }

    @Test
    func supportedFormatsDescriptionListsAllFormats() {
        let description = SupportedDocumentKind.supportedFormatsDescription
        #expect(description.contains("TXT"))
        #expect(description.contains("Markdown"))
        #expect(description.contains("PDF"))
        #expect(description.contains("RTF"))
        #expect(description.contains("HTML"))
        #expect(description.contains("HTM"))
    }

    @Test
    func supportedFormatsSentenceListIsUiFriendlyAndComplete() {
        let description = SupportedDocumentKind.supportedFormatsSentenceList
        #expect(description == "TXT, Markdown, PDF, RTF, HTML, or HTM")
    }

    @Test
    func unsupportedFileTypeErrorListsSupportedFormats() {
        let error = IntakeError.unsupportedFileType("png")
        #expect(error.errorDescription?.contains("TXT") == true)
        #expect(error.errorDescription?.contains("Markdown") == true)
        #expect(error.errorDescription?.contains("PDF") == true)
        #expect(error.errorDescription?.contains("RTF") == true)
        #expect(error.errorDescription?.contains("HTML") == true)
    }

    @Test
    func unreadableRTFErrorDescriptionIsAccurate() {
        let error = IntakeError.unreadableRTF
        #expect(error.errorDescription?.contains("RTF") == true)
    }

    @Test
    func rtfExtractorThrowsUnreadableRTFForMissingFile() {
        let url = URL(fileURLWithPath: "/tmp/nonexistent-j2-test.rtf")

        #expect(throws: IntakeError.unreadableRTF) {
            _ = try TextExtractor().extractText(from: url)
        }
    }

    @Test
    func allSupportedDocumentKindsAreCoveredByDisplayName() {
        let allCases: [SupportedDocumentKind] = [.text, .pdf, .rtf, .html]
        for kind in allCases {
            #expect(!kind.displayName.isEmpty)
        }
    }

    @Test
    func errorDescriptionsAreSpecificAndNonEmpty() {
        #expect(!IntakeError.unsupportedFileType("xyz").errorDescription!.isEmpty)
        #expect(!IntakeError.unreadableTextFile.errorDescription!.isEmpty)
        #expect(!IntakeError.unreadablePDF.errorDescription!.isEmpty)
        #expect(!IntakeError.unreadableRTF.errorDescription!.isEmpty)
        #expect(!IntakeError.unreadableHTML.errorDescription!.isEmpty)
        #expect(!IntakeError.extractedTextWasEmpty.errorDescription!.isEmpty)
    }

}

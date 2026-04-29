import Foundation
import PDFKit
import UniformTypeIdentifiers

enum SupportedDocumentKind: String, Sendable {
    case text
    case pdf
    case rtf
    case html

    init(url: URL) throws {
        let lowercasedExtension = url.pathExtension.lowercased()

        if let type = UTType(filenameExtension: lowercasedExtension) {
            if type.conforms(to: .pdf) {
                self = .pdf
                return
            }

            if type.conforms(to: .rtf) {
                self = .rtf
                return
            }

            if type.conforms(to: .html) {
                self = .html
                return
            }

            if type.conforms(to: .plainText) || type.conforms(to: .text) {
                self = .text
                return
            }
        }

        switch lowercasedExtension {
        case "txt", "md", "markdown":
            self = .text
        case "pdf":
            self = .pdf
        case "rtf":
            self = .rtf
        case "html", "htm":
            self = .html
        default:
            throw IntakeError.unsupportedFileType(url.pathExtension)
        }
    }

    var displayName: String {
        switch self {
        case .text:
            return "Text (TXT, Markdown)"
        case .pdf:
            return "PDF"
        case .rtf:
            return "Rich Text (RTF)"
        case .html:
            return "HTML"
        }
    }

    static var supportedFormatsList: String {
        "TXT, Markdown, PDF, RTF, HTML, HTM"
    }

    static var supportedFormatsSentenceList: String {
        "TXT, Markdown, PDF, RTF, HTML, or HTM"
    }

    static var supportedFormatsDescription: String {
        "Supported: \(supportedFormatsList)"
    }
}

enum IntakeError: LocalizedError, Equatable {
    case unsupportedFileType(String)
    case unreadableTextFile
    case unreadablePDF
    case unreadableRTF
    case unreadableHTML
    case extractedTextWasEmpty

    var errorDescription: String? {
        switch self {
        case let .unsupportedFileType(extensionName):
            return "Unsupported file type: \(extensionName). \(SupportedDocumentKind.supportedFormatsDescription)"
        case .unreadableTextFile:
            return "The text file could not be read. Supported plain-text formats: TXT, Markdown."
        case .unreadablePDF:
            return "The PDF could not be opened or had no readable text layer."
        case .unreadableRTF:
            return "The RTF file could not be read."
        case .unreadableHTML:
            return "The HTML file could not be parsed."
        case .extractedTextWasEmpty:
            return "No readable text was found in the file."
        }
    }
}

struct TextExtractor {
    func extractText(from url: URL) throws -> (kind: SupportedDocumentKind, rawText: String) {
        let kind = try SupportedDocumentKind(url: url)
        let text: String

        switch kind {
        case .text:
            text = try extractTextFile(from: url)
        case .pdf:
            text = try extractPDF(from: url)
        case .rtf:
            text = try extractRTF(from: url)
        case .html:
            text = try extractHTML(from: url)
        }

        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw IntakeError.extractedTextWasEmpty
        }

        return (kind, trimmed)
    }

    private func extractTextFile(from url: URL) throws -> String {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw IntakeError.unreadableTextFile
        }

        guard !data.isEmpty else {
            throw IntakeError.extractedTextWasEmpty
        }

        let payload = Self.stripUTF8BOM(data)

        if let text = String(data: payload, encoding: .utf8) {
            return text
        }

        let fallbacks: [String.Encoding] = [
            String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(0x0632)), // GB18030
            String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(0x0A03)), // Big5
            .shiftJIS,
            .japaneseEUC,
            .isoLatin1,
            .ascii,
        ]
        for encoding in fallbacks {
            if let text = String(data: data, encoding: encoding) {
                return text
            }
        }

        do {
            return try String(contentsOf: url)
        } catch {
            throw IntakeError.unreadableTextFile
        }
    }

    private static func stripUTF8BOM(_ data: Data) -> Data {
        guard data.count >= 3,
              data[0] == 0xEF,
              data[1] == 0xBB,
              data[2] == 0xBF else {
            return data
        }
        return data.subdata(in: 3..<data.count)
    }

    private func extractPDF(from url: URL) throws -> String {
        guard let document = PDFDocument(url: url), let text = document.string else {
            throw IntakeError.unreadablePDF
        }
        return text
    }

    private func extractRTF(from url: URL) throws -> String {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw IntakeError.unreadableRTF
        }
        do {
            let data = try Data(contentsOf: url)
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: NSAttributedString.DocumentType.rtf
            ]
            let attributed = try NSAttributedString(data: data, options: options, documentAttributes: nil)
            return attributed.string
        } catch {
            throw IntakeError.unreadableRTF
        }
    }

    private func extractHTML(from url: URL) throws -> String {
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw IntakeError.unreadableHTML
        }
        do {
            let data = try Data(contentsOf: url)
            let options: [NSAttributedString.DocumentReadingOptionKey: Any] = [
                .documentType: NSAttributedString.DocumentType.html,
                .characterEncoding: String.Encoding.utf8.rawValue
            ]
            let attributed = try NSAttributedString(data: data, options: options, documentAttributes: nil)
            return attributed.string
        } catch {
            throw IntakeError.unreadableHTML
        }
    }
}

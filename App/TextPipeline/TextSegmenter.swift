import Foundation

struct TextSegmenter {
    let preferredSegmentLength: Int
    let absoluteSegmentLength: Int

    init(preferredSegmentLength: Int = 34, absoluteSegmentLength: Int = 48) {
        self.preferredSegmentLength = preferredSegmentLength
        self.absoluteSegmentLength = absoluteSegmentLength
    }

    func normalize(_ text: String) -> String {
        let unifiedNewlines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let trimmedLines = unifiedNewlines
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

        let joined = trimmedLines.joined(separator: "\n")
        let collapsedParagraphs = joined.replacingOccurrences(
            of: #"\n{3,}"#,
            with: "\n\n",
            options: .regularExpression
        )

        return collapsedParagraphs.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func segment(_ text: String) -> [DisplaySegment] {
        let normalized = normalize(text)
        guard !normalized.isEmpty else {
            return []
        }

        let paragraphs = normalized
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var output: [DisplaySegment] = []
        var index = 0

        for paragraph in paragraphs {
            for sentence in splitIntoSentenceCandidates(paragraph) {
                for fragment in splitLongSentence(sentence) {
                    let trimmed = fragment.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { continue }
                    output.append(DisplaySegment(index: index, text: trimmed))
                    index += 1
                }
            }
        }

        return output
    }

    private func splitIntoSentenceCandidates(_ paragraph: String) -> [String] {
        let terminators: Set<Character> = ["。", "！", "？", "!", "?", "；", ";"]
        var current = ""
        var sentences: [String] = []

        for character in paragraph {
            current.append(character)
            if terminators.contains(character) {
                sentences.append(current)
                current = ""
            }
        }

        if !current.isEmpty {
            sentences.append(current)
        }

        return sentences.isEmpty ? [paragraph] : sentences
    }

    private func splitLongSentence(_ sentence: String) -> [String] {
        let trimmed = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > preferredSegmentLength else {
            return [trimmed]
        }

        let delimiters: Set<Character> = ["，", "、", ",", "：", ":", "（", "）", "(", ")"]
        var current = ""
        var pieces: [String] = []

        for character in trimmed {
            current.append(character)
            let shouldSplit = delimiters.contains(character) && current.count >= preferredSegmentLength / 2

            if shouldSplit {
                pieces.append(current)
                current = ""
            } else if current.count >= absoluteSegmentLength {
                pieces.append(current)
                current = ""
            }
        }

        if !current.isEmpty {
            pieces.append(current)
        }

        return pieces.flatMap(hardWrapIfNeeded(_:))
    }

    private func hardWrapIfNeeded(_ piece: String) -> [String] {
        guard piece.count > absoluteSegmentLength else {
            return [piece]
        }

        var wrapped: [String] = []
        var current = ""

        for character in piece {
            current.append(character)
            if current.count >= absoluteSegmentLength {
                wrapped.append(current)
                current = ""
            }
        }

        if !current.isEmpty {
            wrapped.append(current)
        }

        return wrapped
    }
}

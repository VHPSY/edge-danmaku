import Testing
import Foundation
@testable import EdgeDanmakuApp

@MainActor
@Suite(.serialized)
struct LastDocumentMemoryTests {
    private func tempFile(with content: String, extension ext: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + "." + ext)
        try? content.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    @Test
    func rememberAndRecallRoundTrip() throws {
        let url = tempFile(with: "Hello world", extension: "txt")
        defer { try? FileManager.default.removeItem(at: url) }

        LastDocumentMemory.remember(url: url, segmentCount: 5)
        let record = LastDocumentMemory.recall()
        #expect(record != nil)
        #expect(record?.path == url.path)
        #expect(record?.name == url.lastPathComponent)
        #expect(record?.segmentCount == 5)
    }

    @Test
    func recallClearsStalePath() throws {
        let url = tempFile(with: "Hello world", extension: "txt")
        LastDocumentMemory.remember(url: url, segmentCount: 3)
        try FileManager.default.removeItem(at: url)

        let record = LastDocumentMemory.recall()
        #expect(record == nil)
        #expect(!LastDocumentMemory.canRecall)
    }

    @Test
    func recallClearsUnsupportedFormat() throws {
        let url = tempFile(with: "binary", extension: "exe")
        LastDocumentMemory.remember(url: url, segmentCount: 1)
        defer { try? FileManager.default.removeItem(at: url) }

        let record = LastDocumentMemory.recall()
        #expect(record == nil)
    }

    @Test
    func clearRemovesMemory() throws {
        let url = tempFile(with: "Hello", extension: "txt")
        defer { try? FileManager.default.removeItem(at: url) }

        LastDocumentMemory.remember(url: url, segmentCount: 1)
        LastDocumentMemory.clear()
        #expect(LastDocumentMemory.recall() == nil)
    }

    @Test
    func canRecallIsFalseWhenEmpty() {
        LastDocumentMemory.clear()
        #expect(!LastDocumentMemory.canRecall)
    }

    // MARK: - Recent documents ordering and deduplication

    @Test
    func recallAllReturnsDocumentsInOrder() throws {
        LastDocumentMemory.clear()
        let urlA = tempFile(with: "A", extension: "txt")
        let urlB = tempFile(with: "B", extension: "txt")
        let urlC = tempFile(with: "C", extension: "txt")
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
            try? FileManager.default.removeItem(at: urlC)
        }

        LastDocumentMemory.remember(url: urlA, segmentCount: 1)
        LastDocumentMemory.remember(url: urlB, segmentCount: 2)
        LastDocumentMemory.remember(url: urlC, segmentCount: 3)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 3)
        #expect(all[0].path == urlC.path)
        #expect(all[1].path == urlB.path)
        #expect(all[2].path == urlA.path)
    }

    @Test
    func rememberMovesReopenedFileToFront() throws {
        LastDocumentMemory.clear()
        let urlA = tempFile(with: "A", extension: "txt")
        let urlB = tempFile(with: "B", extension: "txt")
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
        }

        LastDocumentMemory.remember(url: urlA, segmentCount: 1)
        LastDocumentMemory.remember(url: urlB, segmentCount: 2)
        LastDocumentMemory.remember(url: urlA, segmentCount: 1)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 2)
        #expect(all[0].path == urlA.path)
        #expect(all[1].path == urlB.path)
    }

    @Test
    func rememberDeduplicatesByNormalizedPath() throws {
        LastDocumentMemory.clear()
        let url = tempFile(with: "dup", extension: "txt")
        defer { try? FileManager.default.removeItem(at: url) }

        LastDocumentMemory.remember(url: url, segmentCount: 1)
        LastDocumentMemory.remember(url: url, segmentCount: 2)
        LastDocumentMemory.remember(url: url, segmentCount: 3)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 1)
        #expect(all[0].segmentCount == 3)
    }

    @Test
    func capacityIsBoundedToFive() throws {
        LastDocumentMemory.clear()
        var urls: [URL] = []
        defer { urls.forEach { try? FileManager.default.removeItem(at: $0) } }

        for i in 1...7 {
            let url = tempFile(with: "\(i)", extension: "txt")
            urls.append(url)
            LastDocumentMemory.remember(url: url, segmentCount: i)
        }

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 5)
        #expect(all[0].segmentCount == 7)
        #expect(all[4].segmentCount == 3)
    }

    @Test
    func recallAllRemovesStalePaths() throws {
        LastDocumentMemory.clear()
        let urlA = tempFile(with: "A", extension: "txt")
        let urlB = tempFile(with: "B", extension: "txt")
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
        }

        LastDocumentMemory.remember(url: urlA, segmentCount: 1)
        LastDocumentMemory.remember(url: urlB, segmentCount: 2)
        try FileManager.default.removeItem(at: urlA)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 1)
        #expect(all[0].path == urlB.path)
    }

    @Test
    func recallReturnsFirstValidSkippingStale() throws {
        LastDocumentMemory.clear()
        let urlA = tempFile(with: "A", extension: "txt")
        let urlB = tempFile(with: "B", extension: "txt")
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
        }

        LastDocumentMemory.remember(url: urlA, segmentCount: 1)
        LastDocumentMemory.remember(url: urlB, segmentCount: 2)
        try FileManager.default.removeItem(at: urlB)

        let record = LastDocumentMemory.recall()
        #expect(record?.path == urlA.path)
        #expect(LastDocumentMemory.recallAll().count == 1)
    }

    @Test
    func removeAtPathDeletesSpecificEntry() throws {
        LastDocumentMemory.clear()
        let urlA = tempFile(with: "A", extension: "txt")
        let urlB = tempFile(with: "B", extension: "txt")
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
        }

        LastDocumentMemory.remember(url: urlA, segmentCount: 1)
        LastDocumentMemory.remember(url: urlB, segmentCount: 2)
        LastDocumentMemory.remove(atPath: urlA.path)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 1)
        #expect(all[0].path == urlB.path)
    }
}

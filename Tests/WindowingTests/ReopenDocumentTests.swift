import Testing
import Cocoa
@testable import EdgeDanmakuApp

@MainActor
@Suite(.serialized)
struct ReopenDocumentTests {
    @Test
    func reopenReturnsFalseWhenNoMemory() {
        LastDocumentMemory.clear()
        let controller = EdgePanelController()
        #expect(!controller.reopenLastDocument())
    }

    @Test
    func openDocumentStoresMemory() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "Segment one. Segment two. Segment three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        LastDocumentMemory.clear()
        let controller = EdgePanelController()
        try controller.openDocument(at: url)

        let record = LastDocumentMemory.recall()
        #expect(record != nil)
        #expect(record?.path == url.path)
        #expect((record?.segmentCount ?? 0) > 0)
    }

    @Test
    func edgePanelWindowPlayForwardsWithoutCrash() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "One. Two. Three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let intake = FileDropIntake()
        let document = try intake.loadDocument(from: url)

        window.play(document: document)

        // If we reach here without a crash, the forward path works.
        #expect(Bool(true))
    }

    @Test
    func reopenHonestFailureForMovedFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "One. Two. Three.".write(to: url, atomically: true, encoding: .utf8)
        LastDocumentMemory.remember(url: url, segmentCount: 3)
        try FileManager.default.removeItem(at: url)

        let controller = EdgePanelController()
        #expect(!controller.reopenLastDocument())
        #expect(LastDocumentMemory.recall() == nil)
    }

    // MARK: - Recent document surface

    @Test
    func openRecentDocumentMovesEntryToFront() throws {
        let urlA = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        let urlB = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "A content.".write(to: urlA, atomically: true, encoding: .utf8)
        try "B content.".write(to: urlB, atomically: true, encoding: .utf8)
        defer {
            try? FileManager.default.removeItem(at: urlA)
            try? FileManager.default.removeItem(at: urlB)
        }

        LastDocumentMemory.clear()
        let controller = EdgePanelController()
        try controller.openDocument(at: urlA)
        try controller.openDocument(at: urlB)

        // Reopen A; it should move to front
        let success = controller.openRecentDocument(at: urlA)
        #expect(success)

        let all = LastDocumentMemory.recallAll()
        #expect(all.count == 2)
        #expect(all[0].path == urlA.path)
        #expect(all[1].path == urlB.path)
    }

    @Test
    func openRecentDocumentRemovesStaleEntryOnFailure() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "One. Two. Three.".write(to: url, atomically: true, encoding: .utf8)
        LastDocumentMemory.remember(url: url, segmentCount: 3)
        try FileManager.default.removeItem(at: url)

        let controller = EdgePanelController()
        let success = controller.openRecentDocument(at: url)
        #expect(!success)
        #expect(LastDocumentMemory.recallAll().isEmpty)
    }

    @Test
    func openRecentDocumentReturnsTrueForValidFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "Segment one. Segment two.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        LastDocumentMemory.clear()
        let controller = EdgePanelController()
        let success = controller.openRecentDocument(at: url)
        #expect(success)
        #expect(LastDocumentMemory.recall()?.path == url.path)
    }
}

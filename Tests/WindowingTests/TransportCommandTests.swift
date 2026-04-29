import Testing
import Cocoa
@testable import EdgeDanmakuApp

@MainActor
@Suite(.serialized)
struct TransportCommandTests {

    @Test
    func edgePanelWindowCanReplayIsFalseByDefault() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        #expect(!window.canReplay)
    }

    @Test
    func edgePanelWindowCanSkipIsFalseByDefault() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        #expect(!window.canSkip)
    }

    @Test
    func edgePanelWindowSkipBackwardDoesNotCrashWithoutDocument() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        window.skipBackward()
        #expect(Bool(true))
    }

    @Test
    func edgePanelWindowSkipForwardDoesNotCrashWithoutDocument() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        window.skipForward()
        #expect(Bool(true))
    }

    @Test
    func edgePanelControllerCanReplayIsFalseBeforeStart() {
        let controller = EdgePanelController()
        #expect(!controller.canReplay)
    }

    @Test
    func edgePanelControllerCanSkipIsFalseBeforeStart() {
        let controller = EdgePanelController()
        #expect(!controller.canSkip)
    }

    @Test
    func edgePanelControllerSkipBackwardDoesNotCrashBeforeStart() {
        let controller = EdgePanelController()
        controller.skipBackward()
        #expect(Bool(true))
    }

    @Test
    func edgePanelControllerSkipForwardDoesNotCrashBeforeStart() {
        let controller = EdgePanelController()
        controller.skipForward()
        #expect(Bool(true))
    }

    @Test
    func edgePanelControllerCanReplayIsTrueAfterOpeningDocument() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "Segment one. Segment two. Segment three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let controller = EdgePanelController()
        controller.start()
        try controller.openDocument(at: url)

        #expect(controller.canReplay)
    }

    @Test
    func edgePanelControllerCanSkipIsTrueAfterOpeningDocument() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "Segment one. Segment two. Segment three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let controller = EdgePanelController()
        controller.start()
        try controller.openDocument(at: url)

        #expect(controller.canSkip)
    }
}

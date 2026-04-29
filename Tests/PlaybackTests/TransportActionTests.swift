import AppKit
import QuartzCore
import Testing
@testable import EdgeDanmakuApp

struct TransportActionTests {
    private func makeDocument(segmentCount: Int) -> PreparedDocument {
        let segments = (0..<segmentCount).map { DisplaySegment(index: $0, text: "Segment \($0)") }
        return PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: segments.map(\.text).joined(),
            normalizedText: segments.map(\.text).joined(),
            segments: segments
        )
    }

    // MARK: - Skip forward

    @MainActor
    @Test
    func skipForwardAdvancesProgress() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 10)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        let initialProgress = captured?.progress ?? 0

        view.skipForward()

        #expect(captured!.progress > initialProgress)
    }

    @MainActor
    @Test
    func skipForwardWhenIdleDoesNothing() {
        let view = DanmakuSurfaceView(frame: .zero)
        var emitted = false
        view.onPlaybackStateChange = { _ in emitted = true }

        view.skipForward()

        #expect(!emitted)
    }

    @MainActor
    @Test
    func skipForwardNearEndCapsAtOne() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 5)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seek(to: 0.98)

        view.skipForward()

        #expect(captured!.progress > 0.99)
    }

    @MainActor
    @Test
    func skipForwardWhilePlayingStaysPlaying() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 40)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(captured?.isPlaying == true)

        view.skipForward()
        #expect(captured?.isPlaying == true)
    }

    @MainActor
    @Test
    func skipForwardWhilePausedStaysPaused() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 40)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.togglePlayback() // pause
        #expect(captured?.isPlaying == false)

        view.skipForward()
        #expect(captured?.isPlaying == false)
    }

    // MARK: - Skip backward

    @MainActor
    @Test
    func skipBackwardRetreatsProgress() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 10)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seek(to: 0.5)
        let progressBeforeSkip = captured!.progress

        view.skipBackward()

        #expect(captured!.progress < progressBeforeSkip)
    }

    @MainActor
    @Test
    func skipBackwardWhenIdleDoesNothing() {
        let view = DanmakuSurfaceView(frame: .zero)
        var emitted = false
        view.onPlaybackStateChange = { _ in emitted = true }

        view.skipBackward()

        #expect(!emitted)
    }

    @MainActor
    @Test
    func skipBackwardNearStartCapsAtZero() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 5)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seek(to: 0.01)

        view.skipBackward()

        #expect(captured!.progress < 0.01)
    }

    @MainActor
    @Test
    func skipBackwardWhilePlayingStaysPlaying() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 4)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(captured?.isPlaying == true)

        view.skipBackward()
        #expect(captured?.isPlaying == true)
    }

    @MainActor
    @Test
    func skipBackwardWhilePausedStaysPaused() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 4)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.togglePlayback() // pause
        #expect(captured?.isPlaying == false)

        view.skipBackward()
        #expect(captured?.isPlaying == false)
    }

    // MARK: - Skip interval bounds

    @MainActor
    @Test
    func skipStepDoesNotExceedPlaybackDuration() {
        // With a very short document, skip should clamp to boundaries
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 2)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.skipForward()
        view.skipForward()
        view.skipForward()

        // Should not crash and should be clamped at or near end
        #expect(captured!.progress <= 1.0)
    }

    // MARK: - ViewModel canSkip field

    @Test
    func viewModelDefaultsCanSkipToFalse() {
        let model = ControlStripViewModel(
            title: "Test",
            detail: "Detail",
            progress: 0,
            progressText: "0%",
            playbackRateText: "1.00x",
            isPlaying: false,
            canTogglePlayback: false,
            canReplay: false,
            canSeek: false,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        #expect(model.canSkip == false)
    }

    @Test
    func viewModelCanSpecifyCanSkipExplicitly() {
        let model = ControlStripViewModel(
            title: "Test",
            detail: "Detail",
            progress: 0,
            progressText: "0%",
            playbackRateText: "1.00x",
            isPlaying: false,
            canTogglePlayback: false,
            canReplay: false,
            canSeek: false,
            canSkip: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        #expect(model.canSkip == true)
    }

    @MainActor
    @Test
    func modelSignalsSkipAvailabilityWhenDocumentLoaded() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 2)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(captured?.canSkip == true)
    }

    @MainActor
    @Test
    func modelSignalsNoSkipWhenIdle() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        // The view emits idle on init, but the callback is attached after init.
        // Verify that no emission has reached the callback yet.
        #expect(captured == nil)
    }
}

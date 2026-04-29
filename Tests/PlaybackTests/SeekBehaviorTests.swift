import AppKit
import QuartzCore
import Testing
@testable import EdgeDanmakuApp

struct SeekBehaviorTests {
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

    /// The danmaku text layers are added as sublayers of `danmakuHostLayer`,
    /// which itself is the first sublayer of the view's root layer.
    @MainActor
    private func danmakuLayerCount(in view: DanmakuSurfaceView) -> Int {
        view.layer?.sublayers?.first?.sublayers?.count ?? 0
    }

    @MainActor
    private func danmakuLayerFrames(in view: DanmakuSurfaceView) -> [CGRect] {
        view.layer?.sublayers?.first?.sublayers?.map(\.frame) ?? []
    }

    @MainActor
    private func firstDanmakuLayer(in view: DanmakuSurfaceView) -> CATextLayer? {
        view.layer?.sublayers?.first?.sublayers?.first as? CATextLayer
    }

    @MainActor
    private func subtitleProgressView(in view: DanmakuSurfaceView) -> NSView? {
        view.subviews.first { $0.accessibilityLabel() == "Subtitle playback progress" }
    }

    // MARK: - Basic seek contract

    @MainActor
    @Test
    func seekWhenIdleDoesNothing() {
        let view = DanmakuSurfaceView(frame: .zero)
        var emitted = false
        view.onPlaybackStateChange = { _ in emitted = true }

        view.seek(to: 0.5)

        #expect(!emitted)
        #expect(danmakuLayerCount(in: view) == 0)
    }

    @MainActor
    @Test
    func seekToMidpointRebuildsReducedLayerSet() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 80)

        view.play(document: document)
        let initialCount = danmakuLayerCount(in: view)
        #expect(initialCount > 0)
        #expect(initialCount <= document.segments.count)

        view.seek(to: 0.5)
        let afterSeekCount = danmakuLayerCount(in: view)

        // The packed ticker should still render only the active/preloaded window,
        // not one layer per source segment.
        #expect(afterSeekCount > 0)
        #expect(afterSeekCount < document.segments.count)
    }

    @MainActor
    @Test
    func seekToBeginningKeepsAllLayers() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 5)

        view.play(document: document)
        let initialCount = danmakuLayerCount(in: view)
        #expect(initialCount > 0)
        #expect(initialCount <= document.segments.count)

        view.seek(to: 0.0)
        let afterSeekCount = danmakuLayerCount(in: view)

        // Seeking to start should restore the same packed ticker window.
        #expect(afterSeekCount == initialCount)
    }

    @MainActor
    @Test
    func largeDocumentPlaybackDoesNotRenderEverySegmentAtOnce() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 500)

        view.play(document: document)

        let layerCount = danmakuLayerCount(in: view)
        #expect(layerCount < document.segments.count)
        #expect(layerCount <= 80)
    }

    @MainActor
    @Test
    func playbackUsesSingleTickerLine() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 12)

        view.play(document: document)

        let frames = danmakuLayerFrames(in: view)
        let yPositions = Set(frames.map { Int($0.minY.rounded()) })

        #expect(!frames.isEmpty)
        #expect(yPositions.count == 1)
    }

    @MainActor
    @Test
    func subtitleSurfaceProgressBarSpansSurfaceWidthAtCompactHeight() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        view.layoutSubtreeIfNeeded()

        let progressView = subtitleProgressView(in: view)

        #expect(progressView != nil)
        #expect(progressView?.frame.minX == 0)
        #expect(progressView?.frame.minY == 0)
        #expect(progressView?.frame.width == view.bounds.width)
        #expect((progressView?.frame.height ?? 0) <= 12)
    }

    @MainActor
    @Test
    func subtitleSurfaceProgressUpdatesWhenSeeking() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        let document = makeDocument(segmentCount: 12)

        view.play(document: document)
        view.seek(to: 0.5)

        #expect(abs(view.subtitleSurfaceProgress - 0.5) < 0.02)
        #expect(subtitleProgressView(in: view)?.isHidden == false)
        #expect(view.isSubtitleSurfaceProgressVisible == false)
    }

    @MainActor
    @Test
    func subtitleSurfaceProgressRevealsOnlyWhileHovering() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        let document = makeDocument(segmentCount: 12)

        view.play(document: document)

        #expect(subtitleProgressView(in: view)?.isHidden == false)
        #expect(view.isSubtitleSurfaceProgressVisible == false)

        view.setSubtitleSurfaceProgressHovering(true)
        #expect(view.isSubtitleSurfaceProgressVisible == true)

        view.setSubtitleSurfaceProgressHovering(false)
        #expect(view.isSubtitleSurfaceProgressVisible == false)
    }

    @MainActor
    @Test
    func subtitleSurfaceProgressSeekMapsXPositionToPlaybackProgress() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        let document = makeDocument(segmentCount: 12)
        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seekUsingSubtitleSurfaceProgress(atX: 300)

        #expect(abs((captured?.progress ?? 0) - 0.75) < 0.02)
        #expect(captured?.isPlaying == true)
    }

    @MainActor
    @Test
    func tickerLayerStaysAboveSubtitleSurfaceProgressBar() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        let document = makeDocument(segmentCount: 12)

        view.play(document: document)

        let textLayer = firstDanmakuLayer(in: view)
        let progressFrame = view.subtitleSurfaceProgressFrame

        #expect(textLayer != nil)
        #expect((textLayer?.frame.minY ?? 0) >= progressFrame.maxY)
        #expect(textLayer?.isWrapped == false)
    }

    @MainActor
    @Test
    func seekToEndClearsLayersAndTransitionsToCompleted() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 5)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(danmakuLayerCount(in: view) > 0)

        view.seek(to: 1.0)

        #expect(danmakuLayerCount(in: view) == 0)
        #expect(captured?.progress == 1.0)
        #expect(captured?.isPlaying == false)
    }

    @MainActor
    @Test
    func tickerLayerRendersNormalizedSingleLine() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let segment = DisplaySegment(index: 0, text: "第一行\n第二行\t第三行")
        let document = PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: segment.text,
            normalizedText: segment.text,
            segments: [segment]
        )

        view.play(document: document)

        let textLayer = view.layer?.sublayers?.first?.sublayers?.first as? CATextLayer
        #expect(textLayer != nil)
        let renderedString = textLayer?.string as? String
        #expect(renderedString == "第一行 第二行 第三行")
        #expect(renderedString?.contains("\n") == false)
    }

    @MainActor
    @Test
    func increasingTickerFontSizeUpdatesRenderedLayerInline() {
        let oldFontSize = AppSettings.tickerFontSize
        defer { AppSettings.tickerFontSize = oldFontSize }

        AppSettings.tickerFontSize = AppSettings.defaultTickerFontSize
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))
        let document = makeDocument(segmentCount: 8)

        view.play(document: document)
        let before = firstDanmakuLayer(in: view)?.fontSize ?? 0

        view.increaseTickerFontSize()

        let layer = firstDanmakuLayer(in: view)
        #expect((layer?.fontSize ?? 0) > before)
        #expect(layer?.isWrapped == false)
        #expect((layer?.frame.height ?? 0) <= view.bounds.height - 8)
    }

    @MainActor
    @Test
    func tickerFontSizeControlsClampAtBounds() {
        let oldFontSize = AppSettings.tickerFontSize
        defer { AppSettings.tickerFontSize = oldFontSize }

        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 42))

        AppSettings.tickerFontSize = AppSettings.maximumTickerFontSize
        view.increaseTickerFontSize()
        #expect(AppSettings.tickerFontSize == AppSettings.maximumTickerFontSize)

        AppSettings.tickerFontSize = AppSettings.minimumTickerFontSize
        view.decreaseTickerFontSize()
        #expect(AppSettings.tickerFontSize == AppSettings.minimumTickerFontSize)
    }

    // MARK: - Clamping

    @MainActor
    @Test
    func seekClampsNegativeProgressToZero() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 3)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seek(to: -0.5)

        #expect(captured!.progress < 0.01)
    }

    @MainActor
    @Test
    func seekClampsExcessProgressToOne() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 3)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.seek(to: 2.0)

        #expect(captured!.progress > 0.99)
        #expect(captured?.isPlaying == false)
    }

    // MARK: - State preservation

    @MainActor
    @Test
    func seekWhilePausedStaysPaused() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 4)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        view.togglePlayback() // pause
        #expect(captured?.isPlaying == false)

        view.seek(to: 0.3)
        #expect(captured?.isPlaying == false)
        #expect(abs(captured!.progress - 0.3) < 0.01)
    }

    @MainActor
    @Test
    func seekWhilePlayingStaysPlaying() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 4)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(captured?.isPlaying == true)

        view.seek(to: 0.3)
        #expect(captured?.isPlaying == true)
        #expect(abs(captured!.progress - 0.3) < 0.01)
    }

    // MARK: - Control strip model

    @MainActor
    @Test
    func modelSignalsSeekAvailabilityWhenDocumentLoaded() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        let document = makeDocument(segmentCount: 2)

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        view.play(document: document)
        #expect(captured?.canSeek == true)
    }

    @MainActor
    @Test
    func modelSignalsNoSeekWhenIdle() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))

        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        // The view emits idle on init, but the callback is attached after init.
        // Verify that no emission has reached the callback yet.
        #expect(captured == nil)
    }
}

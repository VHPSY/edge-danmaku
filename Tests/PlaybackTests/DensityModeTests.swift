import CoreGraphics
import Foundation
import Testing
@testable import EdgeDanmakuApp

struct DensityModeTests {

    // MARK: - Scheduler parameter differences

    @Test
    func calmConfigurationHasSlowerSpeedThanStandard() {
        let calm = LaneSchedulerConfiguration.forDensity(.calm, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(calm.pointsPerSecond < standard.pointsPerSecond)
    }

    @Test
    func denseConfigurationHasFasterSpeedThanStandard() {
        let dense = LaneSchedulerConfiguration.forDensity(.dense, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(dense.pointsPerSecond > standard.pointsPerSecond)
    }

    @Test
    func calmConfigurationHasWiderSpacingThanStandard() {
        let calm = LaneSchedulerConfiguration.forDensity(.calm, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(calm.horizontalSpacing > standard.horizontalSpacing)
    }

    @Test
    func denseConfigurationHasTighterSpacingThanStandard() {
        let dense = LaneSchedulerConfiguration.forDensity(.dense, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(dense.horizontalSpacing <= standard.horizontalSpacing)
    }

    @Test
    func calmConfigurationHasLongerMinDurationThanStandard() {
        let calm = LaneSchedulerConfiguration.forDensity(.calm, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(calm.minDuration > standard.minDuration)
    }

    @Test
    func denseConfigurationHasShorterMinDurationThanStandard() {
        let dense = LaneSchedulerConfiguration.forDensity(.dense, panelWidth: 400, laneCount: 2)
        let standard = LaneSchedulerConfiguration.forDensity(.standard, panelWidth: 400, laneCount: 2)
        #expect(dense.minDuration < standard.minDuration)
    }

    // MARK: - Scheduling behavior differences

    @Test
    func calmSchedulingProducesLongerDurationsThanDense() {
        let segments = [
            DisplaySegment(index: 0, text: "A moderately long sentence for duration testing."),
            DisplaySegment(index: 1, text: "Another one here.")
        ]

        let calm = LaneScheduler().schedule(
            segments: segments,
            configuration: .forDensity(.calm, panelWidth: 400, laneCount: 2)
        )
        let dense = LaneScheduler().schedule(
            segments: segments,
            configuration: .forDensity(.dense, panelWidth: 400, laneCount: 2)
        )

        let calmTotal = calm.reduce(0.0) { max($0, $1.startTime + $1.duration) }
        let denseTotal = dense.reduce(0.0) { max($0, $1.startTime + $1.duration) }
        #expect(calmTotal > denseTotal)
    }

    @Test
    func densityModesProduceDifferentTotalDurations() {
        let segments = (0..<10).map { DisplaySegment(index: $0, text: "Segment \($0)") }

        let calm = LaneScheduler().schedule(
            segments: segments,
            configuration: .forDensity(.calm, panelWidth: 300, laneCount: 3)
        )
        let standard = LaneScheduler().schedule(
            segments: segments,
            configuration: .forDensity(.standard, panelWidth: 300, laneCount: 3)
        )
        let dense = LaneScheduler().schedule(
            segments: segments,
            configuration: .forDensity(.dense, panelWidth: 300, laneCount: 3)
        )

        let calmTotal = calm.reduce(0.0) { max($0, $1.startTime + $1.duration) }
        let standardTotal = standard.reduce(0.0) { max($0, $1.startTime + $1.duration) }
        let denseTotal = dense.reduce(0.0) { max($0, $1.startTime + $1.duration) }

        #expect(calmTotal > standardTotal)
        #expect(standardTotal > denseTotal)
    }

    @Test
    func densityCyclingCoversAllModes() {
        let modes: [PlaybackDensity] = [.calm, .standard, .dense]
        var visited: Set<PlaybackDensity> = []
        var current: PlaybackDensity = .calm
        for _ in 0..<5 {
            visited.insert(current)
            current = current.next
        }
        #expect(visited == Set(modes))
    }

    @Test
    func densityCyclingReturnsToStartAfterThreeSteps() {
        let start: PlaybackDensity = .standard
        let afterOne = start.next
        let afterTwo = afterOne.next
        let afterThree = afterTwo.next
        #expect(afterThree == start)
    }

    // MARK: - Surface view density switching

    @MainActor
    @Test
    func surfaceViewDensityChangeUpdatesModel() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        let document = PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: "Hello world",
            normalizedText: "Hello world",
            segments: [DisplaySegment(index: 0, text: "Hello world")]
        )

        view.play(document: document)
        #expect(captured?.density == .standard)

        view.setDensity(.calm)
        #expect(captured?.density == .calm)

        view.setDensity(.dense)
        #expect(captured?.density == .dense)
    }

    @MainActor
    @Test
    func surfaceViewCycleDensityAdvancesModel() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        let document = PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: "Hello world",
            normalizedText: "Hello world",
            segments: [DisplaySegment(index: 0, text: "Hello world")]
        )

        view.play(document: document)
        #expect(captured?.density == .standard)

        view.cycleDensity()
        #expect(captured?.density == .dense)

        view.cycleDensity()
        #expect(captured?.density == .calm)
    }

    @MainActor
    @Test
    func surfaceViewDensityChangeWhileIdleDoesNotCrash() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        view.setDensity(.calm)
        view.setDensity(.dense)
        // No crash means pass
        #expect(Bool(true))
    }

    @MainActor
    @Test
    func surfaceViewDensityChangePreservesProgress() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        let document = PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: "Segment one. Segment two.",
            normalizedText: "Segment one. Segment two.",
            segments: [
                DisplaySegment(index: 0, text: "Segment one."),
                DisplaySegment(index: 1, text: "Segment two.")
            ]
        )

        view.play(document: document)
        view.seek(to: 0.3)
        #expect(captured?.progress ?? 0 > 0.25)

        view.setDensity(.dense)
        // Progress should be preserved after density change
        #expect(abs(captured!.progress - 0.3) < 0.05)
    }

    @MainActor
    @Test
    func surfaceViewDensityChangePreservesPauseState() {
        let view = DanmakuSurfaceView(frame: CGRect(x: 0, y: 0, width: 400, height: 100))
        var captured: ControlStripViewModel?
        view.onPlaybackStateChange = { captured = $0 }

        let document = PreparedDocument(
            sourceURL: URL(fileURLWithPath: "/tmp/test.txt"),
            kind: .text,
            rawText: "Hello world",
            normalizedText: "Hello world",
            segments: [DisplaySegment(index: 0, text: "Hello world")]
        )

        view.play(document: document)
        view.togglePlayback() // pause
        #expect(captured?.isPlaying == false)

        view.setDensity(.calm)
        #expect(captured?.isPlaying == false)
    }

    // MARK: - ViewModel density fields

    @Test
    func viewModelDefaultsToStandardDensity() {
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
        #expect(model.density == .standard)
        #expect(model.canCycleDensity == false)
    }

    @Test
    func viewModelCanSpecifyDensityExplicitly() {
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
            density: .dense,
            canCycleDensity: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        #expect(model.density == .dense)
        #expect(model.canCycleDensity == true)
    }
}

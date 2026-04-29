import Testing
import AppKit
@testable import EdgeDanmakuApp

@MainActor
struct ControlStripViewModelTests {

    // MARK: - Idle state correctness

    @Test
    func idleViewModelHasExpectedDefaults() {
        let idle = ControlStripViewModel.idle
        #expect(idle.title == "Ready for import")
        #expect(idle.detail == "Drop \(SupportedDocumentKind.supportedFormatsSentenceList)")
        #expect(idle.progress == 0)
        #expect(idle.progressText == "0%")
        #expect(idle.isPlaying == false)
        #expect(idle.canTogglePlayback == false)
        #expect(idle.canReplay == false)
        #expect(idle.canSeek == false)
        #expect(idle.canSkip == false)
        #expect(idle.density == .standard)
        #expect(idle.canCycleDensity == false)
        #expect(idle.tickerFontSize == AppSettings.tickerFontSize)
        #expect(idle.canDecreaseTickerFontSize == AppSettings.canDecreaseTickerFontSize)
        #expect(idle.canIncreaseTickerFontSize == AppSettings.canIncreaseTickerFontSize)
        #expect(idle.intakeTitle == "Drop document")
        #expect(idle.intakeDetail == "to import and play")
    }

    // MARK: - Field preservation

    @Test
    func viewModelPreservesAllExplicitFields() {
        let model = ControlStripViewModel(
            title: "Test Title",
            detail: "Test Detail",
            progress: 0.42,
            progressText: "42%",
            playbackRateText: "1.25x",
            isPlaying: true,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            canSkip: true,
            density: .dense,
            canCycleDensity: true,
            tickerFontSize: 16,
            canDecreaseTickerFontSize: true,
            canIncreaseTickerFontSize: false,
            intakeTitle: "Import",
            intakeDetail: "Drop here"
        )
        #expect(model.title == "Test Title")
        #expect(model.detail == "Test Detail")
        #expect(model.progress == 0.42)
        #expect(model.progressText == "42%")
        #expect(model.playbackRateText == "1.25x")
        #expect(model.isPlaying == true)
        #expect(model.canTogglePlayback == true)
        #expect(model.canReplay == true)
        #expect(model.canSeek == true)
        #expect(model.canSkip == true)
        #expect(model.density == .dense)
        #expect(model.canCycleDensity == true)
        #expect(model.tickerFontSize == 16)
        #expect(model.canDecreaseTickerFontSize == true)
        #expect(model.canIncreaseTickerFontSize == false)
        #expect(model.intakeTitle == "Import")
        #expect(model.intakeDetail == "Drop here")
    }

    // MARK: - Always-available app controls

    @Test
    func controlStripExposesDiscoverableQuitButton() {
        let view = ControlStripView(frame: CGRect(x: 0, y: 0, width: 420, height: 100))
        view.layoutSubtreeIfNeeded()

        let quitButton = findButton(accessibilityLabel: "Quit Edge Danmaku", in: view)

        #expect(quitButton != nil)
        #expect(quitButton?.isEnabled == true)
        #expect(quitButton?.action != nil)
    }

    @Test
    func controlStripExposesInlineTickerFontButtonsAtRibbonHeight() {
        let view = ControlStripView(frame: CGRect(x: 0, y: 0, width: 260, height: 42))
        view.apply(ControlStripViewModel(
            title: "T",
            detail: "D",
            progress: 0.5,
            progressText: "50%",
            playbackRateText: "1.00x",
            isPlaying: true,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            canSkip: true,
            density: .standard,
            canCycleDensity: true,
            tickerFontSize: 12,
            canDecreaseTickerFontSize: true,
            canIncreaseTickerFontSize: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        ))
        view.layoutSubtreeIfNeeded()

        let replayButton = findButton(accessibilityLabel: "Replay", in: view)
        let decreaseButton = findButton(accessibilityLabel: "Decrease ticker font size", in: view)
        let increaseButton = findButton(accessibilityLabel: "Increase ticker font size", in: view)
        let densityButton = findButton(accessibilityLabel: "Cycle playback density", in: view)

        #expect(decreaseButton != nil)
        #expect(increaseButton != nil)
        #expect(decreaseButton?.isHidden == false)
        #expect(increaseButton?.isHidden == false)
        #expect(abs((decreaseButton?.frame.midY ?? 0) - (replayButton?.frame.midY ?? 999)) < 0.5)
        #expect(abs((increaseButton?.frame.midY ?? 0) - (densityButton?.frame.midY ?? 999)) < 0.5)
        #expect((replayButton?.frame.maxX ?? 0) <= (decreaseButton?.frame.minX ?? -1))
        #expect((decreaseButton?.frame.maxX ?? 0) <= (increaseButton?.frame.minX ?? -1))
        #expect((increaseButton?.frame.maxX ?? 0) <= (densityButton?.frame.minX ?? -1))
    }

    // MARK: - Playback density model contract

    @Test
    func allDensityModesHaveNonEmptySymbolName() {
        for density in PlaybackDensity.allCases {
            #expect(!density.symbolName.isEmpty, "Density \(density) must have a symbol name")
        }
    }

    @Test
    func allDensityModesHaveNonEmptyLabel() {
        for density in PlaybackDensity.allCases {
            #expect(!density.label.isEmpty, "Density \(density) must have a label")
        }
    }

    @Test
    func densitySymbolNamesAreDistinct() {
        let symbols = PlaybackDensity.allCases.map(\.symbolName)
        #expect(Set(symbols).count == symbols.count)
    }

    @Test
    func densityLabelsAreDistinct() {
        let labels = PlaybackDensity.allCases.map(\.label)
        #expect(Set(labels).count == labels.count)
    }

    // MARK: - ViewModel density integration

    @Test
    func viewModelDensityDefaultsToStandardWhenOmitted() {
        let model = ControlStripViewModel(
            title: "T",
            detail: "D",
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
    func viewModelCanOverrideDensityAndCycleFlag() {
        let model = ControlStripViewModel(
            title: "T",
            detail: "D",
            progress: 0,
            progressText: "0%",
            playbackRateText: "1.00x",
            isPlaying: false,
            canTogglePlayback: false,
            canReplay: false,
            canSeek: false,
            density: .calm,
            canCycleDensity: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        #expect(model.density == .calm)
        #expect(model.canCycleDensity == true)
    }

    private func findButton(accessibilityLabel: String, in view: NSView) -> NSButton? {
        for subview in view.subviews {
            if let button = subview as? NSButton,
               button.accessibilityLabel() == accessibilityLabel {
                return button
            }

            if let match = findButton(accessibilityLabel: accessibilityLabel, in: subview) {
                return match
            }
        }

        return nil
    }
}

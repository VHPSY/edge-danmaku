import Testing
import Cocoa
@testable import EdgeDanmakuApp

// MARK: - RibbonVisualState identity

struct RibbonVisualStateIdentityTests {
    @Test
    func allCasesCountMatchesDefinedStates() {
        #expect(RibbonVisualState.allCases.count == 5)
    }

    @Test
    func idleEqualsIdle() {
        #expect(RibbonVisualState.idle == RibbonVisualState.idle)
    }

    @Test
    func playingNotEqualToPaused() {
        #expect(RibbonVisualState.playing != RibbonVisualState.paused)
    }
}

// MARK: - Token table completeness

struct RibbonStateTokensCompletenessTests {
    @Test(arguments: RibbonVisualState.allCases)
    func borderTokensExistForEveryState(_ state: RibbonVisualState) {
        let tokens = RibbonStateTokens.border(for: state)
        #expect(tokens.flowDuration > 0)
        #expect(tokens.staticOpacity >= 0)
    }

    @Test(arguments: RibbonVisualState.allCases)
    func panelTokensExistForEveryState(_ state: RibbonVisualState) {
        let tokens = RibbonStateTokens.panel(for: state)
        #expect(tokens.strokeWidth >= 0)
        #expect(tokens.shadowOpacity >= 0)
    }

    @Test
    func playingBorderFlowsFasterThanIdle() {
        let idle = RibbonStateTokens.border(for: .idle)
        let playing = RibbonStateTokens.border(for: .playing)
        #expect(playing.flowDuration < idle.flowDuration)
        #expect(playing.isFlowing == true)
    }

    @Test
    func completedBorderFlowsSlowerThanIdle() {
        let idle = RibbonStateTokens.border(for: .idle)
        let completed = RibbonStateTokens.border(for: .completed)
        #expect(completed.flowDuration > idle.flowDuration)
        #expect(completed.isFlowing == true)
    }

    @Test
    func pausedBorderIsFrozen() {
        let paused = RibbonStateTokens.border(for: .paused)
        #expect(paused.isFlowing == false)
    }

    @Test
    func dropTargetedBorderIsFrozenAndBright() {
        let drop = RibbonStateTokens.border(for: .dropTargeted)
        #expect(drop.isFlowing == false)
        #expect(drop.staticOpacity > RibbonStateTokens.border(for: .idle).staticOpacity)
    }

    @Test
    func playingPanelStrokeUsesAccent() {
        let playing = RibbonStateTokens.panel(for: .playing)
        let idle = RibbonStateTokens.panel(for: .idle)
        #expect(playing.strokeColor != idle.strokeColor)
    }

    @Test
    func completedPanelShadowIsDimmed() {
        let completed = RibbonStateTokens.panel(for: .completed)
        let idle = RibbonStateTokens.panel(for: .idle)
        #expect(completed.shadowOpacity < idle.shadowOpacity)
    }
}

// MARK: - State derivation from ControlStripViewModel

@MainActor
struct RibbonVisualStateDerivationTests {
    @Test
    func idleWhenNoDocumentAndNotPlaying() {
        let model = ControlStripViewModel(
            title: "Ready",
            detail: "Idle",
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
        let state = deriveVisualState(from: model)
        #expect(state == .idle)
    }

    @Test
    func playingWhenIsPlayingTrue() {
        let model = ControlStripViewModel(
            title: "Doc",
            detail: "Playing",
            progress: 0.5,
            progressText: "50%",
            playbackRateText: "1.00x",
            isPlaying: true,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        let state = deriveVisualState(from: model)
        #expect(state == .playing)
    }

    @Test
    func pausedWhenCanToggleAndNotPlaying() {
        let model = ControlStripViewModel(
            title: "Doc",
            detail: "Paused",
            progress: 0.3,
            progressText: "30%",
            playbackRateText: "1.00x",
            isPlaying: false,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        let state = deriveVisualState(from: model)
        #expect(state == .paused)
    }

    @Test
    func completedWhenCanReplayButCannotToggle() {
        let model = ControlStripViewModel(
            title: "Doc",
            detail: "Replay ready",
            progress: 1,
            progressText: "100%",
            playbackRateText: "1.00x",
            isPlaying: false,
            canTogglePlayback: false,
            canReplay: true,
            canSeek: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        let state = deriveVisualState(from: model)
        #expect(state == .completed)
    }

    @Test
    func playingWinsOverCanReplay() {
        let model = ControlStripViewModel(
            title: "Doc",
            detail: "Playing",
            progress: 0.9,
            progressText: "90%",
            playbackRateText: "1.00x",
            isPlaying: true,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        let state = deriveVisualState(from: model)
        #expect(state == .playing)
    }

    @Test
    func dropTargetedWinsOverPlaybackState() {
        let model = ControlStripViewModel(
            title: "Doc",
            detail: "Playing",
            progress: 0.9,
            progressText: "90%",
            playbackRateText: "1.00x",
            isPlaying: true,
            canTogglePlayback: true,
            canReplay: true,
            canSeek: true,
            intakeTitle: "Drop",
            intakeDetail: "to play"
        )
        let state = deriveRibbonVisualState(from: model, isDropTargeted: true)
        #expect(state == .dropTargeted)
    }

    @MainActor
    private func deriveVisualState(from snapshot: ControlStripViewModel) -> RibbonVisualState {
        deriveRibbonVisualState(from: snapshot, isDropTargeted: false)
    }
}

// MARK: - FlowingBorderView state response

@MainActor
struct FlowingBorderViewStateResponseTests {
    @Test
    func flowDurationUpdatesLayer() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        view.flowDuration = 3.5
        #expect(view.flowDuration == 3.5)
    }

    @Test
    func staticOpacityUpdatesLayer() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        view.staticOpacity = 0.5
        #expect(view.staticOpacity == 0.5)
    }

    @Test
    func disablingFlowRespectsStaticOpacity() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        view.staticOpacity = 0.4
        view.isFlowingEnabled = false
        #expect(view.isFlowingEnabled == false)
        #expect(view.staticOpacity == 0.4)
    }
}

// MARK: - EdgePanelRootView state application

@MainActor
struct EdgePanelRootViewStateApplicationTests {
    @Test
    func rootViewInitializesWithoutCrash() {
        let view = EdgePanelRootView(frame: CGRect(x: 0, y: 0, width: 800, height: 100))
        #expect(view.frame.width == 800)
        #expect(view.frame.height == 100)
    }

    @Test
    func rootViewAppliesIdleVisualStateOnInit() {
        let view = EdgePanelRootView(frame: CGRect(x: 0, y: 0, width: 800, height: 100))
        view.layout()
        // The view should have configured its subviews without crashing.
        #expect(view.subviews.count > 0)
    }
}

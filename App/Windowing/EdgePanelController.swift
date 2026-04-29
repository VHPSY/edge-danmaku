import Cocoa

// MARK: - Ribbon geometry

struct RibbonMetrics {
    static let defaultHeight: CGFloat = 50
    static let compactHeight: CGFloat = 44
    static let avoidanceSafetyInset: CGFloat = 2
    static let edgeThreshold: CGFloat = 10
    static let controlStripWidth: CGFloat = 220
}

struct RibbonPolicy {
    static func targetHeight(
        focusedWindowFrame: CGRect?,
        visibleFrame: CGRect,
        preferredHeight: CGFloat? = nil
    ) -> CGFloat {
        let baseHeight = preferredHeight ?? RibbonMetrics.defaultHeight
        guard preferredHeight == nil else {
            return baseHeight
        }
        guard let focusedWindowFrame else {
            return baseHeight
        }
        let touchesBottom = abs(focusedWindowFrame.minY - visibleFrame.minY) < RibbonMetrics.edgeThreshold
        return touchesBottom ? RibbonMetrics.compactHeight : baseHeight
    }

    static func frame(
        visibleFrame: CGRect,
        height: CGFloat
    ) -> CGRect {
        CGRect(
            x: visibleFrame.minX,
            y: visibleFrame.minY,
            width: visibleFrame.width,
            height: height
        )
    }

    static func avoidanceHeight(preferredHeight: CGFloat? = nil) -> CGFloat {
        let baseHeight = preferredHeight ?? RibbonMetrics.defaultHeight
        return baseHeight + RibbonMetrics.avoidanceSafetyInset
    }
}

// MARK: - Controller

@MainActor
final class EdgePanelController {
    private let observer: WindowObserver
    private var panelWindow: EdgePanelWindow?
    private var lastFocusedWindowFrame: CGRect?
    private var ribbonHeightObservation: NSObjectProtocol?
    private var lastCorrectionAttemptAt: CFAbsoluteTime = 0
    private let correctionCooldownSeconds: CFAbsoluteTime = 1.5
    private var pendingCorrectionRetry: DispatchWorkItem?

    init(observer: WindowObserver = WindowObserver()) {
        self.observer = observer
    }

    func start() {
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: nil,
            permissionState: observer.permissionState
        )
        guard let screen else {
            return
        }

        let panelWindow = EdgePanelWindow(frame: RibbonPolicy.frame(
            visibleFrame: screen.visibleFrame,
            height: RibbonPolicy.targetHeight(
                focusedWindowFrame: nil,
                visibleFrame: screen.visibleFrame,
                preferredHeight: AppSettings.preferredRibbonHeight.map { CGFloat($0) }
            )
        ))
        panelWindow.show()
        panelWindow.onDropFile = { [weak self] url in
            try? self?.openDocument(at: url)
        }
        self.panelWindow = panelWindow

        observer.onFocusedWindowFrameChange = { [weak self] frame in
            self?.lastFocusedWindowFrame = frame
            self?.updateLayout(focusedWindowFrame: frame)
            self?.attemptAutomaticCorrection(focusedFrame: frame)
        }
        observer.start()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        ribbonHeightObservation = NotificationCenter.default.addObserver(
            forName: .ribbonHeightPreferenceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateLayout(focusedWindowFrame: self?.lastFocusedWindowFrame)
            }
        }

        updateLayout(focusedWindowFrame: lastFocusedWindowFrame)
    }

    var isRibbonVisible: Bool {
        panelWindow?.isVisible ?? false
    }

    func toggleVisibility() {
        guard let panelWindow else { return }
        if panelWindow.isVisible {
            panelWindow.orderOut(nil)
        } else {
            panelWindow.orderFrontRegardless()
        }
    }

    func replay() {
        panelWindow?.replay()
    }

    func skipBackward() {
        panelWindow?.skipBackward()
    }

    func skipForward() {
        panelWindow?.skipForward()
    }

    var canReplay: Bool {
        panelWindow?.canReplay ?? false
    }

    var canSkip: Bool {
        panelWindow?.canSkip ?? false
    }

    func requestAccessibilityIfNeeded() {
        if observer.permissionState == .denied {
            observer.requestPermission()
        }
    }

    var accessibilityPermissionState: AccessibilityPermissionState {
        observer.permissionState
    }

    func openDocument(at url: URL) throws {
        let intake = FileDropIntake()
        let document = try intake.loadDocument(from: url)
        LastDocumentMemory.remember(url: url, segmentCount: document.segments.count)
        panelWindow?.play(document: document)
    }

    func reopenLastDocument() -> Bool {
        guard let record = LastDocumentMemory.recall() else {
            return false
        }
        let url = URL(fileURLWithPath: record.path)
        do {
            try openDocument(at: url)
            return true
        } catch {
            return false
        }
    }

    func openRecentDocument(at url: URL) -> Bool {
        do {
            try openDocument(at: url)
            return true
        } catch {
            LastDocumentMemory.remove(atPath: url.path)
            return false
        }
    }

    @objc private func handleScreenParametersChanged() {
        updateLayout(focusedWindowFrame: lastFocusedWindowFrame)
    }

    // MARK: - M2 Integration Contract

    @discardableResult
    func correctFocusedWindowIfNeeded() -> Bool {
        guard let resolved = resolveFocusedWindow() else { return false }
        guard let target = WindowAvoidancePolicy.correctionTarget(
            for: resolved.frame,
            visibleFrame: resolved.screen.visibleFrame,
            bottomBarHeight: resolvedAvoidanceHeight()
        ) else {
            return false
        }
        return apply(target: target, to: resolved.window)
    }

    @discardableResult
    func tileFocusedWindowLeftAvoidingRibbon() -> Bool {
        return tileFocusedWindow(side: .left)
    }

    @discardableResult
    func tileFocusedWindowRightAvoidingRibbon() -> Bool {
        return tileFocusedWindow(side: .right)
    }

    @discardableResult
    func maximizeFocusedWindowAvoidingRibbon() -> Bool {
        guard let resolved = resolveFocusedWindow() else { return false }
        let target = WindowAvoidancePolicy.maximizedRect(
            visibleFrame: resolved.screen.visibleFrame,
            bottomBarHeight: resolvedAvoidanceHeight()
        )
        return apply(target: target, to: resolved.window)
    }

    private func tileFocusedWindow(side: AvoidanceTileSide) -> Bool {
        guard let resolved = resolveFocusedWindow() else { return false }
        let target = WindowAvoidancePolicy.tileRect(
            side: side,
            visibleFrame: resolved.screen.visibleFrame,
            bottomBarHeight: resolvedAvoidanceHeight()
        )
        return apply(target: target, to: resolved.window)
    }

    private struct ResolvedFocusedWindow {
        let window: AXUIElement
        let frame: CGRect
        let screen: NSScreen
    }

    private func resolveFocusedWindow() -> ResolvedFocusedWindow? {
        guard observer.permissionState == .granted else { return nil }
        guard let window = AXWindowResizer.focusedWindow() else { return nil }
        guard AXWindowResizer.isWindowResizable(window) else { return nil }
        guard let frame = AXWindowResizer.readWindowFrame(window) else { return nil }
        guard let screen = ScreenSelectionPolicy.primaryScreen() else {
            return nil
        }
        guard ScreenSelectionPolicy.windowFrame(frame, belongsTo: screen) else {
            return nil
        }
        return ResolvedFocusedWindow(window: window, frame: frame, screen: screen)
    }

    private func apply(target: CGRect, to window: AXUIElement) -> Bool {
        let success = AXWindowResizer.setWindowFrame(window, to: target)
        if success {
            pendingCorrectionRetry?.cancel()
            pendingCorrectionRetry = nil
            lastCorrectionAttemptAt = CFAbsoluteTimeGetCurrent()
        }
        return success
    }

    private func attemptAutomaticCorrection(focusedFrame: CGRect?) {
        guard AppSettings.automaticWindowAvoidanceEnabled else { return }
        guard observer.permissionState == .granted else { return }

        let now = CFAbsoluteTimeGetCurrent()
        let remainingCooldown = correctionCooldownSeconds - (now - lastCorrectionAttemptAt)
        if remainingCooldown > 0 {
            scheduleAutomaticCorrectionRetry(after: remainingCooldown)
            return
        }

        if correctAllAvoidingWindows(now: now) {
            return
        }

        guard let focusedFrame else { return }
        guard let screen = ScreenSelectionPolicy.primaryScreen() else {
            return
        }
        guard ScreenSelectionPolicy.windowFrame(focusedFrame, belongsTo: screen) else {
            return
        }

        guard let target = WindowAvoidancePolicy.correctionTarget(
            for: focusedFrame,
            visibleFrame: screen.visibleFrame,
            bottomBarHeight: resolvedAvoidanceHeight()
        ) else {
            return
        }

        guard let window = AXWindowResizer.focusedWindow() else { return }
        guard AXWindowResizer.isWindowResizable(window) else { return }

        if AXWindowResizer.setWindowFrame(window, to: target) {
            pendingCorrectionRetry?.cancel()
            pendingCorrectionRetry = nil
            lastCorrectionAttemptAt = now
        }
    }

    @discardableResult
    private func correctAllAvoidingWindows(now: CFAbsoluteTime = CFAbsoluteTimeGetCurrent()) -> Bool {
        guard observer.permissionState == .granted else { return false }

        var correctedAny = false
        let candidates = AXWindowResizer.resizableStandardWindows()
        guard let screen = ScreenSelectionPolicy.primaryScreen() else {
            return false
        }

        for candidate in candidates {
            guard ScreenSelectionPolicy.windowFrame(candidate.frame, belongsTo: screen) else {
                continue
            }

            guard let target = WindowAvoidancePolicy.correctionTarget(
                for: candidate.frame,
                visibleFrame: screen.visibleFrame,
                bottomBarHeight: resolvedAvoidanceHeight()
            ) else {
                continue
            }

            guard !WindowAvoidancePolicy.framesEffectivelyEqual(candidate.frame, target) else {
                continue
            }

            if AXWindowResizer.setWindowFrame(candidate.window, to: target) {
                correctedAny = true
            }
        }

        if correctedAny {
            pendingCorrectionRetry?.cancel()
            pendingCorrectionRetry = nil
            lastCorrectionAttemptAt = now
        }

        return correctedAny
    }

    private func scheduleAutomaticCorrectionRetry(after delay: CFTimeInterval) {
        pendingCorrectionRetry?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pendingCorrectionRetry = nil
                _ = self.correctAllAvoidingWindows()
            }
        }
        pendingCorrectionRetry = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func resolvedAvoidanceHeight() -> CGFloat {
        RibbonPolicy.avoidanceHeight(
            preferredHeight: AppSettings.preferredRibbonHeight.map { CGFloat($0) }
        )
    }

    private func updateLayout(focusedWindowFrame: CGRect?) {
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: focusedWindowFrame,
            permissionState: observer.permissionState
        )
        guard let screen else {
            return
        }

        let preferredHeight = AppSettings.preferredRibbonHeight.map { CGFloat($0) }
        let focusedFrameOnRibbonScreen = ScreenSelectionPolicy.windowFrame(focusedWindowFrame, belongsTo: screen)
            ? focusedWindowFrame
            : nil
        let height: CGFloat = observer.permissionState == .granted
            ? RibbonPolicy.targetHeight(
                focusedWindowFrame: focusedFrameOnRibbonScreen,
                visibleFrame: screen.visibleFrame,
                preferredHeight: preferredHeight
            )
            : preferredHeight ?? RibbonMetrics.defaultHeight

        let frame = RibbonPolicy.frame(
            visibleFrame: screen.visibleFrame,
            height: height
        )
        panelWindow?.apply(frame: frame)
        panelWindow?.updatePermissionState(observer.permissionState)
    }
}

// MARK: - Window and Root View

@MainActor
final class EdgePanelWindow: NSWindow {
    private let rootView = EdgePanelRootView(frame: .zero)

    init(frame: CGRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        configureWindow()
        contentView = rootView
    }

    func show() {
        orderFrontRegardless()
    }

    func toggleVisibility() {
        if isVisible {
            orderOut(nil)
        } else {
            orderFrontRegardless()
        }
    }

    func replay() {
        rootView.replay()
    }

    func skipBackward() {
        rootView.skipBackward()
    }

    func skipForward() {
        rootView.skipForward()
    }

    var canReplay: Bool {
        rootView.canReplay
    }

    var canSkip: Bool {
        rootView.canSkip
    }

    func play(document: PreparedDocument) {
        rootView.play(document: document)
    }

    var onDropFile: ((URL) -> Void)? {
        didSet {
            rootView.onDropFile = onDropFile
        }
    }

    func apply(frame: CGRect) {
        setFrame(frame, display: true, animate: true)
        rootView.frame = CGRect(origin: .zero, size: frame.size)
    }

    func updatePermissionState(_ state: AccessibilityPermissionState) {
        rootView.updatePermissionState(state)
    }

    private func configureWindow() {
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
func deriveRibbonVisualState(
    from snapshot: ControlStripViewModel,
    isDropTargeted: Bool
) -> RibbonVisualState {
    if isDropTargeted { return .dropTargeted }
    if snapshot.isPlaying { return .playing }
    if snapshot.canReplay && !snapshot.canTogglePlayback { return .completed }
    if snapshot.canTogglePlayback && !snapshot.isPlaying { return .paused }
    return .idle
}

@MainActor
final class EdgePanelRootView: NSView {
    private let effectView = NSVisualEffectView(frame: .zero)
    private let surfaceView = DanmakuSurfaceView(frame: .zero)
    private let controlStripView = ControlStripView(frame: .zero)
    private let flowingBorderView = FlowingBorderView(frame: .zero)
    private var currentVisualState: RibbonVisualState = .idle
    private var isDropTargeted = false
    private var latestPlaybackSnapshot = ControlStripViewModel.idle

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updatePermissionState(_ state: AccessibilityPermissionState) {
        surfaceView.updatePermissionState(state)
    }

    func replay() {
        surfaceView.replay()
    }

    func skipBackward() {
        surfaceView.skipBackward()
    }

    func skipForward() {
        surfaceView.skipForward()
    }

    var canReplay: Bool {
        latestPlaybackSnapshot.canReplay
    }

    var canSkip: Bool {
        latestPlaybackSnapshot.canSkip
    }

    var onDropFile: ((URL) -> Void)?

    func play(document: PreparedDocument) {
        surfaceView.play(document: document)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let urls = droppedURLs(from: sender), urls.count == 1, let url = urls.first,
              (try? SupportedDocumentKind(url: url)) != nil else {
            return []
        }
        handleDropTargetStateChange(true)
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        handleDropTargetStateChange(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let urls = droppedURLs(from: sender), urls.count == 1, let url = urls.first else {
            return false
        }
        return (try? SupportedDocumentKind(url: url)) != nil
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        handleDropTargetStateChange(false)
        guard let url = droppedURLs(from: sender)?.first else {
            return false
        }
        onDropFile?(url)
        return true
    }

    private func droppedURLs(from draggingInfo: NSDraggingInfo) -> [URL]? {
        draggingInfo.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]
    }

    private func setup() {
        flowingBorderView.frame = bounds
        flowingBorderView.autoresizingMask = [.width, .height]
        flowingBorderView.cornerRadius = ThemeTokens.Radius.Ribbon.panel
        addSubview(flowingBorderView)

        effectView.frame = bounds
        effectView.autoresizingMask = [.width, .height]
        effectView.material = .hudWindow
        effectView.state = .active
        effectView.blendingMode = .withinWindow
        effectView.wantsLayer = true
        addSubview(effectView)

        configurePanelLayer()
        applyPanelVisuals(for: .idle)

        controlStripView.frame = controlStripFrame(for: bounds)
        controlStripView.autoresizingMask = [.maxXMargin, .height]
        controlStripView.onTogglePlayback = { [weak self] in
            self?.surfaceView.togglePlayback()
        }
        controlStripView.onReplay = { [weak self] in
            self?.surfaceView.replay()
        }
        controlStripView.onSeek = { [weak self] progress in
            self?.surfaceView.seek(to: progress)
        }
        controlStripView.onCycleDensity = { [weak self] in
            self?.surfaceView.cycleDensity()
        }
        controlStripView.onDecreaseTickerFontSize = { [weak self] in
            self?.surfaceView.decreaseTickerFontSize()
        }
        controlStripView.onIncreaseTickerFontSize = { [weak self] in
            self?.surfaceView.increaseTickerFontSize()
        }
        controlStripView.onSkipBackward = { [weak self] in
            self?.surfaceView.skipBackward()
        }
        controlStripView.onSkipForward = { [weak self] in
            self?.surfaceView.skipForward()
        }
        controlStripView.onQuit = {
            NSApp.terminate(nil)
        }

        surfaceView.frame = surfaceFrame(for: bounds)
        surfaceView.autoresizingMask = [.width, .height]
        surfaceView.onPlaybackStateChange = { [weak self] snapshot in
            self?.latestPlaybackSnapshot = snapshot
            self?.controlStripView.apply(snapshot)
            self?.applyVisualState(from: snapshot)
        }
        surfaceView.onDropTargetStateChange = { [weak self] isTargeted in
            self?.handleDropTargetStateChange(isTargeted)
        }

        surfaceView.unregisterDraggedTypes()
        registerForDraggedTypes([.fileURL])

        effectView.addSubview(surfaceView)
        effectView.addSubview(controlStripView)
    }

    private func applyVisualState(from snapshot: ControlStripViewModel) {
        let state = deriveRibbonVisualState(from: snapshot, isDropTargeted: isDropTargeted)
        guard state != currentVisualState else { return }
        currentVisualState = state
        apply(visualState: state)
    }

    private func handleDropTargetStateChange(_ isTargeted: Bool) {
        guard isDropTargeted != isTargeted else { return }
        isDropTargeted = isTargeted
        applyVisualState(from: latestPlaybackSnapshot)
    }

    private func apply(visualState: RibbonVisualState) {
        let borderTokens = RibbonStateTokens.border(for: visualState)
        let panelTokens = RibbonStateTokens.panel(for: visualState)

        flowingBorderView.isFlowingEnabled = borderTokens.isFlowing
        flowingBorderView.flowDuration = borderTokens.flowDuration
        flowingBorderView.staticOpacity = borderTokens.staticOpacity

        applyPanelVisuals(for: panelTokens)
    }

    private func configurePanelLayer() {
        ThemeTokens.applyGlass(
            to: effectView.layer,
            fill: ThemeTokens.Palette.panelFill,
            stroke: ThemeTokens.Palette.panelStroke,
            radius: ThemeTokens.Radius.Ribbon.panel
        )
        effectView.layer?.shadowColor = ThemeTokens.Palette.panelShadow.cgColor
        effectView.layer?.shadowRadius = 18
        effectView.layer?.shadowOffset = CGSize(width: 0, height: -2)
    }

    private func applyPanelVisuals(for tokens: RibbonStateTokens.Panel) {
        effectView.layer?.borderColor = tokens.strokeColor.cgColor
        effectView.layer?.borderWidth = tokens.strokeWidth
        effectView.layer?.shadowOpacity = tokens.shadowOpacity
    }

    private func applyPanelVisuals(for state: RibbonVisualState) {
        applyPanelVisuals(for: RibbonStateTokens.panel(for: state))
    }

    override func layout() {
        super.layout()
        surfaceView.frame = surfaceFrame(for: bounds)
        controlStripView.frame = controlStripFrame(for: bounds)
    }

    private func surfaceFrame(for bounds: CGRect) -> CGRect {
        let inset = ThemeTokens.Layout.Ribbon.outerInset
        let stripWidth = controlStripWidth(for: bounds)
        let spacing: CGFloat = 6
        let x = inset + stripWidth + spacing
        return CGRect(
            x: x,
            y: inset,
            width: max(bounds.width - x - inset, 0),
            height: bounds.height - inset * 2
        )
    }

    private func controlStripFrame(for bounds: CGRect) -> CGRect {
        let inset = ThemeTokens.Layout.Ribbon.outerInset
        return CGRect(
            x: inset,
            y: inset,
            width: controlStripWidth(for: bounds),
            height: bounds.height - inset * 2
        )
    }

    private func controlStripWidth(for bounds: CGRect) -> CGFloat {
        let inset = ThemeTokens.Layout.Ribbon.outerInset
        let desired = RibbonMetrics.controlStripWidth
        let maxWidth = bounds.width - inset * 2 - 40
        return min(desired, max(maxWidth, 0))
    }
}

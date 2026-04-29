import AppKit
import QuartzCore

@MainActor
private final class SurfaceProgressView: NSView {
    static let accessibilityLabel = "Subtitle playback progress"

    private let trackLayer = CALayer()
    private let fillLayer = CALayer()
    private let visualHeight: CGFloat = 4
    private var hoverTrackingArea: NSTrackingArea?
    private var isHovering = false {
        didSet { updateVisualVisibility() }
    }
    private var isScrubbing = false {
        didSet { updateVisualVisibility() }
    }

    var onSeek: ((Double) -> Void)?

    var progress: Double = 0 {
        didSet {
            progress = min(max(progress, 0), 1)
            updateFillFrame()
            setAccessibilityValue("\(Int(progress * 100))%")
        }
    }

    var isPlaybackEnabled = false {
        didSet {
            if !isPlaybackEnabled {
                isHovering = false
                isScrubbing = false
            }
            isHidden = !isPlaybackEnabled
            updateVisualVisibility()
        }
    }

    var isVisuallyVisible: Bool {
        !isHidden && alphaValue > 0.5
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setAccessibilityElement(true)
        setAccessibilityLabel(Self.accessibilityLabel)
        toolTip = Self.accessibilityLabel
        trackLayer.backgroundColor = ThemeTokens.Palette.progressTrack.withAlphaComponent(0.55).cgColor
        fillLayer.backgroundColor = ThemeTokens.Palette.accent.withAlphaComponent(0.82).cgColor
        trackLayer.cornerRadius = visualHeight / 2
        fillLayer.cornerRadius = visualHeight / 2
        layer?.addSublayer(trackLayer)
        layer?.addSublayer(fillLayer)
        isHidden = true
        alphaValue = 0
        trackLayer.opacity = 0
        fillLayer.opacity = 0
        progress = 0
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let barY = max((bounds.height - visualHeight) / 2, 0)
        trackLayer.frame = CGRect(x: 0, y: barY, width: bounds.width, height: visualHeight)
        updateFillFrame()
    }

    override func updateTrackingAreas() {
        if let hoverTrackingArea {
            removeTrackingArea(hoverTrackingArea)
        }

        super.updateTrackingAreas()

        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    func seek(atLocalX x: CGFloat) {
        guard isPlaybackEnabled, bounds.width > 0 else { return }
        let nextProgress = min(max(x / bounds.width, 0), 1)
        onSeek?(Double(nextProgress))
    }

    func setHovering(_ isHovering: Bool) {
        self.isHovering = isHovering
    }

    override func mouseEntered(with event: NSEvent) {
        guard isPlaybackEnabled else { return }
        isHovering = true
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
    }

    override func mouseDown(with event: NSEvent) {
        guard isPlaybackEnabled else { return }
        isScrubbing = true
        isHovering = true
        let point = convert(event.locationInWindow, from: nil)
        seek(atLocalX: point.x)
    }

    override func mouseDragged(with event: NSEvent) {
        guard isScrubbing else { return }
        let point = convert(event.locationInWindow, from: nil)
        seek(atLocalX: point.x)
    }

    override func mouseUp(with event: NSEvent) {
        guard isScrubbing else { return }
        let point = convert(event.locationInWindow, from: nil)
        seek(atLocalX: point.x)
        isHovering = bounds.contains(point)
        isScrubbing = false
    }

    private func updateFillFrame() {
        fillLayer.frame = CGRect(
            x: trackLayer.frame.minX,
            y: trackLayer.frame.minY,
            width: trackLayer.frame.width * CGFloat(progress),
            height: trackLayer.frame.height
        )
    }

    private func updateVisualVisibility() {
        let shouldShow = isPlaybackEnabled && (isHovering || isScrubbing)
        alphaValue = shouldShow ? 1 : 0
        trackLayer.opacity = shouldShow ? 1 : 0
        fillLayer.opacity = shouldShow ? 1 : 0
    }
}

@MainActor
final class DanmakuSurfaceView: NSView {
    private enum PlaybackState {
        case idle
        case playing
        case paused
        case completed
    }

    private let intake = FileDropIntake()
    private let scheduler = LaneScheduler()
    private let danmakuHostLayer = CALayer()
    private let surfaceProgressView = SurfaceProgressView(frame: .zero)
    private var surfaceHoverTrackingArea: NSTrackingArea?
    private let placeholderLabel = NSTextField(labelWithString: "Drop \(SupportedDocumentKind.supportedFormatsSentenceList) here")
    private let detailLabel = NSTextField(labelWithString: "The file will start scrolling immediately.")
    private var isDropTargeted = false
    private var currentDocument: PreparedDocument?
    private var scheduledItems: [ScheduledDanmakuItem] = []
    private var playbackState: PlaybackState = .idle
    private var playbackBaseTime: CFTimeInterval = .zero
    private var playbackDuration: TimeInterval = .zero
    private var progressTimer: Timer?
    private var currentPlaybackRate = AppSettings.playbackRate
    private var playbackRateObservation: NSObjectProtocol?
    private var tickerFontSizeObservation: NSObjectProtocol?
    private var currentTickerFontSize = AppSettings.tickerFontSize
    private var currentDensity = PlaybackDensity.standard
    private let skipInterval: TimeInterval = 15.0
    private let renderPreloadWindow: TimeInterval = 12.0
    private let renderCleanupGrace: TimeInterval = 0.5
    private let surfaceProgressHitHeight: CGFloat = 12
    private var renderedDanmakuLayers: [Int: CATextLayer] = [:]

    var onStatusMessage: ((String) -> Void)?
    var onPlaybackStateChange: ((ControlStripViewModel) -> Void)?
    var onDropTargetStateChange: ((Bool) -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        ThemeTokens.applyGlass(
            to: layer,
            fill: ThemeTokens.Palette.surfaceFill,
            stroke: ThemeTokens.Palette.surfaceStroke,
            radius: ThemeTokens.Radius.Ribbon.surface
        )
        danmakuHostLayer.frame = bounds
        surfaceProgressView.frame = CGRect(
            x: 0,
            y: 0,
            width: bounds.width,
            height: min(surfaceProgressHitHeight, bounds.height)
        )

        let isCompact = bounds.height < 50
        if isCompact {
            placeholderLabel.frame = CGRect(x: 8, y: (bounds.height - 14) / 2, width: bounds.width - 16, height: 14)
            placeholderLabel.font = NSFont.systemFont(ofSize: 11, weight: .medium)
            detailLabel.isHidden = true
        } else {
            placeholderLabel.frame = CGRect(x: 18, y: bounds.midY + 4, width: bounds.width - 36, height: 22)
            detailLabel.frame = CGRect(x: 18, y: bounds.midY - 18, width: bounds.width - 36, height: 18)
            placeholderLabel.font = ThemeTokens.Typography.emptyTitle
            detailLabel.isHidden = false
        }
    }

    override func updateTrackingAreas() {
        if let surfaceHoverTrackingArea {
            removeTrackingArea(surfaceHoverTrackingArea)
        }

        super.updateTrackingAreas()

        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        surfaceHoverTrackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        updateSurfaceProgressHover(with: event)
    }

    override func mouseMoved(with event: NSEvent) {
        updateSurfaceProgressHover(with: event)
    }

    override func mouseExited(with event: NSEvent) {
        surfaceProgressView.setHovering(false)
    }

    override func mouseDown(with event: NSEvent) {
        updateSurfaceProgressHover(with: event)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard let urls = droppedURLs(from: sender), intake.canAccept(urls) else {
            onStatusMessage?("Unsupported file. \(SupportedDocumentKind.supportedFormatsDescription).")
            return []
        }

        setDropTargeted(true)
        onStatusMessage?("Release to start playback.")
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        setDropTargeted(false)
        publishStatusForCurrentState()
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        droppedURLs(from: sender).map(intake.canAccept(_:)) ?? false
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        setDropTargeted(false)

        guard let url = droppedURLs(from: sender)?.first else {
            return false
        }

        do {
            let document = try intake.loadDocument(from: url)
            play(document: document)
            onStatusMessage?("Playing \(url.lastPathComponent) · \(document.segments.count) segments")
            return true
        } catch {
            onStatusMessage?(error.localizedDescription)
            return false
        }
    }

    func play(document: PreparedDocument) {
        currentPlaybackRate = AppSettings.playbackRate
        clearDanmakuLayers()
        resetAnimationClock()
        placeholderLabel.isHidden = true
        detailLabel.isHidden = true
        currentDocument = document

        let configuration = schedulerConfigurationForCurrentSurface()
        scheduledItems = scheduler.schedule(segments: document.segments, configuration: configuration)
        playbackDuration = scheduledItems.reduce(.zero) { partialResult, item in
            max(partialResult, item.startTime + item.duration)
        }
        playbackBaseTime = danmakuHostLayer.convertTime(CACurrentMediaTime(), from: nil)
        playbackState = .playing
        startProgressTimer()
        publishStatusForCurrentState()
        emitPlaybackSnapshot()

        refreshRenderedDanmakuLayers(at: 0)
    }

    private struct SurfaceMetrics {
        let laneHeight: CGFloat
        let laneCount: Int
        let font: NSFont
        let textLayerHeight: CGFloat
        let shadowOpacity: Float
        let shadowRadius: CGFloat
        let maxTextLength: Int
    }

    private func metricsForCurrentBounds(density: PlaybackDensity = .standard) -> SurfaceMetrics {
        let h = bounds.height
        let laneHeight: CGFloat
        let textLayerHeight: CGFloat
        let font: NSFont
        let shadowOpacity: Float
        let shadowRadius: CGFloat
        let maxTextLength: Int
        let padding: CGFloat

        if h >= 80 {
            switch density {
            case .calm:
                laneHeight = 40; padding = 16
            case .standard:
                laneHeight = 34; padding = 16
            case .dense:
                laneHeight = 30; padding = 16
            }
            let metrics = tickerFontMetrics(maximumSize: 22, heightPadding: 14)
            font = metrics.font
            textLayerHeight = metrics.textLayerHeight
            shadowOpacity = 0.25
            shadowRadius = 4
            maxTextLength = 600
        } else if h >= 50 {
            switch density {
            case .calm:
                laneHeight = 34; padding = 10
            case .standard:
                laneHeight = 28; padding = 10
            case .dense:
                laneHeight = 24; padding = 10
            }
            let metrics = tickerFontMetrics(maximumSize: 20, heightPadding: 10)
            font = metrics.font
            textLayerHeight = metrics.textLayerHeight
            shadowOpacity = 0.20
            shadowRadius = 3
            maxTextLength = 400
        } else {
            switch density {
            case .calm:
                laneHeight = 26; padding = 8
            case .standard:
                laneHeight = 22; padding = 8
            case .dense:
                laneHeight = 20; padding = 8
            }
            let metrics = tickerFontMetrics(maximumSize: 20, heightPadding: 8)
            font = metrics.font
            textLayerHeight = metrics.textLayerHeight
            shadowOpacity = 0.15
            shadowRadius = 2
            maxTextLength = 280
        }

        return SurfaceMetrics(
            laneHeight: laneHeight,
            laneCount: max(Int((h - padding) / laneHeight), 1),
            font: font,
            textLayerHeight: textLayerHeight,
            shadowOpacity: shadowOpacity,
            shadowRadius: shadowRadius,
            maxTextLength: maxTextLength
        )
    }

    private func truncatedText(_ text: String, maxLength: Int) -> String {
        guard text.count > maxLength else { return text }
        let index = text.index(text.startIndex, offsetBy: maxLength - 1)
        return String(text[..<index]) + "…"
    }

    private func tickerFontMetrics(maximumSize: CGFloat, heightPadding: CGFloat) -> (font: NSFont, textLayerHeight: CGFloat) {
        let requestedSize = CGFloat(currentTickerFontSize)
        let availableHeight = max(bounds.height - 8, CGFloat(AppSettings.minimumTickerFontSize) + 6)
        let clampedSize = min(
            max(requestedSize, CGFloat(AppSettings.minimumTickerFontSize)),
            min(maximumSize, availableHeight)
        )
        let layerHeight = min(max(clampedSize + heightPadding, clampedSize + 4), availableHeight)
        return (NSFont.systemFont(ofSize: clampedSize, weight: .medium), layerHeight)
    }

    private func schedulerConfigurationForCurrentSurface() -> LaneSchedulerConfiguration {
        var configuration = LaneSchedulerConfiguration.forDensity(
            currentDensity,
            panelWidth: max(bounds.width, 120),
            laneCount: 1
        )
        configuration.averageGlyphWidth = CGFloat(currentTickerFontSize)
        configuration.minimumEstimatedWidth = max(
            configuration.minimumEstimatedWidth,
            CGFloat(currentTickerFontSize) * 2
        )
        return configuration
    }

    func togglePlayback() {
        switch playbackState {
        case .playing:
            pausePlayback()
        case .paused:
            resumePlayback()
        case .completed:
            replay()
        case .idle:
            break
        }
    }

    func replay() {
        guard let currentDocument else {
            return
        }
        play(document: currentDocument)
    }

    func skipBackward() {
        guard playbackDuration > 0 else { return }
        let currentProgress = currentElapsedTime() / playbackDuration
        let step = min(skipInterval / playbackDuration, currentProgress)
        seek(to: max(currentProgress - step, 0))
    }

    func skipForward() {
        guard playbackDuration > 0 else { return }
        let currentProgress = currentElapsedTime() / playbackDuration
        let step = min(skipInterval / playbackDuration, 1 - currentProgress)
        seek(to: min(currentProgress + step, 1))
    }

    func seek(to progress: Double) {
        guard currentDocument != nil, playbackDuration > 0 else {
            return
        }
        let clampedProgress = min(max(progress, 0), 1)
        let targetTime = playbackDuration * clampedProgress

        if playbackState == .completed {
            playbackState = .paused
        }

        rebuildAnimations(from: targetTime)
        publishStatusForCurrentState()
        emitPlaybackSnapshot()

        if targetTime >= playbackDuration {
            playbackState = .completed
            stopProgressTimer()
            publishStatusForCurrentState()
            emitPlaybackSnapshot()
        } else if playbackState == .playing {
            startProgressTimer()
        }
    }

    var subtitleSurfaceProgress: Double {
        surfaceProgressView.progress
    }

    var subtitleSurfaceProgressFrame: CGRect {
        surfaceProgressView.frame
    }

    var isSubtitleSurfaceProgressVisible: Bool {
        surfaceProgressView.isVisuallyVisible
    }

    func setSubtitleSurfaceProgressHovering(_ isHovering: Bool) {
        surfaceProgressView.setHovering(isHovering)
    }

    func seekUsingSubtitleSurfaceProgress(atX x: CGFloat) {
        let width = max(surfaceProgressView.bounds.width, bounds.width)
        guard surfaceProgressView.isPlaybackEnabled, width > 0 else { return }
        let progress = min(max(x / width, 0), 1)
        seek(to: Double(progress))
    }

    func setDensity(_ density: PlaybackDensity) {
        guard currentDensity != density else { return }
        currentDensity = density

        guard let document = currentDocument, playbackState != .idle, playbackState != .completed else {
            emitPlaybackSnapshot()
            return
        }

        let wasProgress = currentElapsedTime() / max(playbackDuration, 1)
        let wasPlaying = playbackState == .playing

        play(document: document)
        seek(to: wasProgress)

        if !wasPlaying {
            pausePlayback()
        }
    }

    func cycleDensity() {
        setDensity(currentDensity.next)
    }

    func increaseTickerFontSize() {
        let oldSize = AppSettings.tickerFontSize
        AppSettings.tickerFontSize = oldSize + AppSettings.tickerFontSizeStep
        if AppSettings.tickerFontSize != oldSize {
            handleTickerFontSizePreferenceChange()
        }
    }

    func decreaseTickerFontSize() {
        let oldSize = AppSettings.tickerFontSize
        AppSettings.tickerFontSize = oldSize - AppSettings.tickerFontSizeStep
        if AppSettings.tickerFontSize != oldSize {
            handleTickerFontSizePreferenceChange()
        }
    }

    func updatePermissionState(_ state: AccessibilityPermissionState) {
        if !isDropTargeted, playbackState == .idle {
            let message: String
            switch state {
            case .granted:
                message = "Ready · Adaptive height on"
            case .denied:
                message = "Ready · Accessibility required for compact mode"
            }
            detailLabel.stringValue = message
            onStatusMessage?(message)
        }
    }

    private func setup() {
        layer?.masksToBounds = true
        wantsLayer = true
        danmakuHostLayer.masksToBounds = true
        layer?.addSublayer(danmakuHostLayer)
        surfaceProgressView.onSeek = { [weak self] progress in
            self?.seek(to: progress)
        }
        addSubview(surfaceProgressView)

        playbackRateObservation = NotificationCenter.default.addObserver(
            forName: .playbackRatePreferenceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePlaybackRatePreferenceChange()
            }
        }

        tickerFontSizeObservation = NotificationCenter.default.addObserver(
            forName: .tickerFontSizePreferenceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleTickerFontSizePreferenceChange()
            }
        }

        placeholderLabel.alignment = .center
        placeholderLabel.font = ThemeTokens.Typography.emptyTitle
        placeholderLabel.textColor = ThemeTokens.Palette.primaryText
        addSubview(placeholderLabel)

        detailLabel.alignment = .center
        detailLabel.font = ThemeTokens.Typography.emptyDetail
        detailLabel.textColor = ThemeTokens.Palette.secondaryText
        addSubview(detailLabel)

        emitPlaybackSnapshot()
    }

    private func updateDropHighlight() {
        layer?.borderWidth = isDropTargeted ? 1.5 : 0
        layer?.borderColor = isDropTargeted
            ? ThemeTokens.Palette.dropHighlight.cgColor
            : nil
    }

    private func setDropTargeted(_ isTargeted: Bool) {
        guard isDropTargeted != isTargeted else {
            return
        }
        isDropTargeted = isTargeted
        updateDropHighlight()
        onDropTargetStateChange?(isTargeted)
    }

    private func clearDanmakuLayers() {
        renderedDanmakuLayers.values.forEach { $0.removeFromSuperlayer() }
        renderedDanmakuLayers.removeAll()
        danmakuHostLayer.sublayers?.removeAll(where: { $0.name == "danmaku" })
    }

    private func resetAnimationClock() {
        danmakuHostLayer.speed = Float(currentPlaybackRate)
        danmakuHostLayer.timeOffset = 0
        danmakuHostLayer.beginTime = 0
    }

    private func rebuildAnimations(from seekTime: TimeInterval) {
        clearDanmakuLayers()

        let currentLayerTime = danmakuHostLayer.convertTime(CACurrentMediaTime(), from: nil)
        let newBaseTime = currentLayerTime - seekTime
        playbackBaseTime = newBaseTime

        refreshRenderedDanmakuLayers(at: seekTime, cleanupGrace: 0)
    }

    private func pausePlayback() {
        guard playbackState == .playing else {
            return
        }

        let pausedTime = danmakuHostLayer.convertTime(CACurrentMediaTime(), from: nil)
        danmakuHostLayer.speed = 0
        danmakuHostLayer.timeOffset = pausedTime
        playbackState = .paused
        stopProgressTimer()
        publishStatusForCurrentState()
        emitPlaybackSnapshot()
    }

    private func resumePlayback() {
        guard playbackState == .paused else {
            return
        }

        let pausedTime = danmakuHostLayer.timeOffset
        danmakuHostLayer.speed = Float(currentPlaybackRate)
        danmakuHostLayer.timeOffset = 0
        danmakuHostLayer.beginTime = 0
        danmakuHostLayer.beginTime = CACurrentMediaTime() - pausedTime / currentPlaybackRate
        playbackState = .playing
        startProgressTimer()
        publishStatusForCurrentState()
        emitPlaybackSnapshot()
    }

    private func handlePlaybackRatePreferenceChange() {
        let newRate = AppSettings.playbackRate
        guard abs(newRate - currentPlaybackRate) > 0.001 else {
            return
        }

        currentPlaybackRate = newRate
        if playbackState == .playing {
            retimeActiveAnimations()
        }

        emitPlaybackSnapshot()
    }

    private func handleTickerFontSizePreferenceChange() {
        let newSize = AppSettings.tickerFontSize
        guard abs(newSize - currentTickerFontSize) > 0.001 else {
            emitPlaybackSnapshot()
            return
        }

        currentTickerFontSize = newSize

        guard let document = currentDocument, playbackState != .idle else {
            emitPlaybackSnapshot()
            return
        }

        guard playbackState != .completed else {
            clearDanmakuLayers()
            emitPlaybackSnapshot()
            return
        }

        let progress = currentElapsedTime() / max(playbackDuration, 1)
        let wasPlaying = playbackState == .playing

        play(document: document)
        seek(to: progress)

        if !wasPlaying {
            pausePlayback()
        }
    }

    private func retimeActiveAnimations() {
        let localTime = danmakuHostLayer.convertTime(CACurrentMediaTime(), from: nil)
        danmakuHostLayer.speed = Float(currentPlaybackRate)
        danmakuHostLayer.timeOffset = 0
        danmakuHostLayer.beginTime = CACurrentMediaTime() - localTime / currentPlaybackRate
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: ThemeTokens.Motion.progressTimerInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.handleProgressTimerTick()
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func handleProgressTimerTick() {
        guard playbackState == .playing else {
            return
        }

        let elapsed = currentElapsedTime()
        refreshRenderedDanmakuLayers(at: elapsed)
        if playbackDuration > 0, elapsed >= playbackDuration {
            playbackState = .completed
            stopProgressTimer()
            publishStatusForCurrentState()
            emitPlaybackSnapshot()
            return
        }

        emitPlaybackSnapshot()
    }

    private func refreshRenderedDanmakuLayers(
        at elapsed: TimeInterval,
        cleanupGrace: TimeInterval? = nil
    ) {
        guard !scheduledItems.isEmpty else {
            clearDanmakuLayers()
            return
        }

        let grace = cleanupGrace ?? renderCleanupGrace
        let visibleStart = max(elapsed - grace, 0)
        let visibleEnd = elapsed + renderPreloadWindow
        var desiredIndexes = Set<Int>()

        for (index, item) in scheduledItems.enumerated() {
            let itemEndTime = item.startTime + item.duration
            guard itemEndTime > visibleStart, item.startTime <= visibleEnd else {
                continue
            }

            desiredIndexes.insert(index)
            if renderedDanmakuLayers[index] == nil {
                renderedDanmakuLayers[index] = renderDanmakuLayer(for: item)
            }
        }

        for index in Array(renderedDanmakuLayers.keys) where !desiredIndexes.contains(index) {
            renderedDanmakuLayers[index]?.removeFromSuperlayer()
            renderedDanmakuLayers[index] = nil
        }
    }

    private func renderDanmakuLayer(for item: ScheduledDanmakuItem) -> CATextLayer {
        let surfaceMetrics = metricsForCurrentBounds(density: currentDensity)
        let textLayer = CATextLayer()
        textLayer.name = "danmaku"
        textLayer.alignmentMode = .left
        textLayer.contentsScale = window?.backingScaleFactor ?? 2
        textLayer.font = surfaceMetrics.font
        textLayer.fontSize = surfaceMetrics.font.pointSize
        textLayer.foregroundColor = ThemeTokens.Palette.primaryText.cgColor
        textLayer.shadowOpacity = surfaceMetrics.shadowOpacity
        textLayer.shadowRadius = surfaceMetrics.shadowRadius
        textLayer.shadowOffset = CGSize(width: 0, height: 1)
        textLayer.string = truncatedText(item.displayText, maxLength: surfaceMetrics.maxTextLength)
        textLayer.isWrapped = false
        textLayer.truncationMode = .end

        textLayer.frame = CGRect(
            x: bounds.maxX + 16,
            y: tickerTextY(for: surfaceMetrics),
            width: item.estimatedWidth,
            height: surfaceMetrics.textLayerHeight
        )

        danmakuHostLayer.addSublayer(textLayer)

        let animation = CABasicAnimation(keyPath: "position.x")
        animation.fromValue = bounds.maxX + item.estimatedWidth / 2 + 16
        animation.toValue = -item.estimatedWidth / 2 - 24
        animation.duration = item.duration
        animation.beginTime = playbackBaseTime + item.startTime
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        animation.fillMode = .forwards
        animation.isRemovedOnCompletion = false
        textLayer.add(animation, forKey: "scroll")

        return textLayer
    }

    private func tickerTextY(for metrics: SurfaceMetrics) -> CGFloat {
        let progressClearance = surfaceProgressView.isPlaybackEnabled ? surfaceProgressHitHeight : 0
        let availableHeight = max(bounds.height - progressClearance, metrics.textLayerHeight)
        let centeredY = progressClearance + (availableHeight - metrics.textLayerHeight) / 2
        return max(centeredY, progressClearance + 2)
    }

    private func updateSurfaceProgressHover(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        surfaceProgressView.setHovering(surfaceProgressView.frame.contains(point))
    }

    private func currentElapsedTime() -> TimeInterval {
        guard playbackDuration > 0 else {
            return 0
        }
        let elapsed = danmakuHostLayer.convertTime(CACurrentMediaTime(), from: nil) - playbackBaseTime
        return min(max(elapsed, 0), playbackDuration)
    }

    private func emitPlaybackSnapshot() {
        let progress = playbackDuration > 0 ? currentElapsedTime() / playbackDuration : 0
        let clampedProgress = min(max(progress, 0), 1)
        let progressPercent = Int(clampedProgress * 100)
        surfaceProgressView.progress = clampedProgress
        surfaceProgressView.isPlaybackEnabled = currentDocument != nil && playbackDuration > 0
        let documentName = currentDocument?.sourceURL.deletingPathExtension().lastPathComponent ?? "Ready for import"
        let documentMeta = currentDocument.map { document in
            "\(document.kind.rawValue.uppercased()) · \(document.segments.count) segments"
        } ?? "Drop \(SupportedDocumentKind.supportedFormatsSentenceList)"

        let detailPrefix: String
        switch playbackState {
        case .idle:
            detailPrefix = "Idle"
        case .playing:
            detailPrefix = "Playing"
        case .paused:
            detailPrefix = "Paused"
        case .completed:
            detailPrefix = "Replay ready"
        }

        onPlaybackStateChange?(
            ControlStripViewModel(
                title: documentName,
                detail: "\(detailPrefix) · \(documentMeta)",
                progress: clampedProgress,
                progressText: "\(progressPercent)%",
                playbackRateText: AppSettings.playbackRateText(for: currentPlaybackRate),
                isPlaying: playbackState == .playing,
                canTogglePlayback: currentDocument != nil && playbackState != .completed,
                canReplay: currentDocument != nil,
                canSeek: currentDocument != nil && playbackDuration > 0,
                canSkip: currentDocument != nil && playbackDuration > 0,
                density: currentDensity,
                canCycleDensity: currentDocument != nil,
                tickerFontSize: currentTickerFontSize,
                canDecreaseTickerFontSize: AppSettings.canDecreaseTickerFontSize,
                canIncreaseTickerFontSize: AppSettings.canIncreaseTickerFontSize,
                intakeTitle: "Drop document",
                intakeDetail: "to import and play"
            )
        )
    }

    private func publishStatusForCurrentState() {
        switch playbackState {
        case .idle:
            onStatusMessage?("Ready for \(SupportedDocumentKind.supportedFormatsSentenceList)")
        case .playing:
            onStatusMessage?("Playing \(currentDocument?.sourceURL.lastPathComponent ?? "document")")
        case .paused:
            onStatusMessage?("Paused \(currentDocument?.sourceURL.lastPathComponent ?? "document")")
        case .completed:
            onStatusMessage?("Replay ready for \(currentDocument?.sourceURL.lastPathComponent ?? "document")")
        }
    }

    private func droppedURLs(from draggingInfo: NSDraggingInfo) -> [URL]? {
        draggingInfo.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]
    }
}

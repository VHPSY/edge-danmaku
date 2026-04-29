import AppKit

struct ControlStripViewModel: Sendable {
    let title: String
    let detail: String
    let progress: Double
    let progressText: String
    let playbackRateText: String
    let isPlaying: Bool
    let canTogglePlayback: Bool
    let canReplay: Bool
    let canSeek: Bool
    let canSkip: Bool
    let density: PlaybackDensity
    let canCycleDensity: Bool
    let tickerFontSize: Double
    let canDecreaseTickerFontSize: Bool
    let canIncreaseTickerFontSize: Bool
    let intakeTitle: String
    let intakeDetail: String

    init(
        title: String,
        detail: String,
        progress: Double,
        progressText: String,
        playbackRateText: String,
        isPlaying: Bool,
        canTogglePlayback: Bool,
        canReplay: Bool,
        canSeek: Bool,
        canSkip: Bool = false,
        density: PlaybackDensity = .standard,
        canCycleDensity: Bool = false,
        tickerFontSize: Double = 12.0,
        canDecreaseTickerFontSize: Bool = true,
        canIncreaseTickerFontSize: Bool = true,
        intakeTitle: String,
        intakeDetail: String
    ) {
        self.title = title
        self.detail = detail
        self.progress = progress
        self.progressText = progressText
        self.playbackRateText = playbackRateText
        self.isPlaying = isPlaying
        self.canTogglePlayback = canTogglePlayback
        self.canReplay = canReplay
        self.canSeek = canSeek
        self.canSkip = canSkip
        self.density = density
        self.canCycleDensity = canCycleDensity
        self.tickerFontSize = tickerFontSize
        self.canDecreaseTickerFontSize = canDecreaseTickerFontSize
        self.canIncreaseTickerFontSize = canIncreaseTickerFontSize
        self.intakeTitle = intakeTitle
        self.intakeDetail = intakeDetail
    }

    @MainActor
    static var idle: ControlStripViewModel {
        ControlStripViewModel(
            title: "Ready for import",
            detail: "Drop \(SupportedDocumentKind.supportedFormatsSentenceList)",
            progress: 0,
            progressText: "0%",
            playbackRateText: AppSettings.playbackRateText(for: AppSettings.playbackRate),
            isPlaying: false,
            canTogglePlayback: false,
            canReplay: false,
            canSeek: false,
            canSkip: false,
            density: .standard,
            canCycleDensity: false,
            tickerFontSize: AppSettings.tickerFontSize,
            canDecreaseTickerFontSize: AppSettings.canDecreaseTickerFontSize,
            canIncreaseTickerFontSize: AppSettings.canIncreaseTickerFontSize,
            intakeTitle: "Drop document",
            intakeDetail: "to import and play"
        )
    }
}

private final class ControlButton: NSButton {
    override func mouseDown(with event: NSEvent) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.06
            self.animator().layer?.transform = CATransform3DMakeScale(0.92, 0.92, 1)
        }
        super.mouseDown(with: event)
    }

    override func mouseUp(with event: NSEvent) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.10
            self.animator().layer?.transform = CATransform3DIdentity
        }
        super.mouseUp(with: event)
    }
}

@MainActor
final class ControlStripView: NSView {
    var onTogglePlayback: (() -> Void)?
    var onReplay: (() -> Void)?
    var onSeek: ((Double) -> Void)?
    var onCycleDensity: (() -> Void)?
    var onDecreaseTickerFontSize: (() -> Void)?
    var onIncreaseTickerFontSize: (() -> Void)?
    var onSkipBackward: (() -> Void)?
    var onSkipForward: (() -> Void)?
    var onQuit: (() -> Void)?

    private let backgroundEffectView = NSVisualEffectView(frame: .zero)
    private let intakeBadgeView = NSVisualEffectView(frame: .zero)
    private let intakeTitleLabel = NSTextField(labelWithString: "")
    private let intakeDetailLabel = NSTextField(labelWithString: "")
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")
    private let progressIndicator = NSProgressIndicator(frame: .zero)
    private let progressLabel = NSTextField(labelWithString: "")
    private let playbackRateLabel = NSTextField(labelWithString: "")
    private let replayButton = ControlButton()
    private let skipBackwardButton = ControlButton()
    private let skipForwardButton = ControlButton()
    private let togglePlaybackButton = ControlButton()
    private let densityButton = ControlButton()
    private let decreaseFontSizeButton = ControlButton()
    private let increaseFontSizeButton = ControlButton()
    private let quitButton = ControlButton()

    private var model = ControlStripViewModel.idle

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setup()
        apply(ControlStripViewModel.idle)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()

        let h = bounds.height
        let w = bounds.width

        // ---- Mode selection based on vertical budget ----
        // Full        : >= 64 pt  -> generous two-line text, 28 pt buttons, 10 pt inset
        // Comfortable : 48..<64   -> two-line badge, 24 pt buttons, 6 pt inset, progress labels
        // Compact     : 36..<48   -> single-line title, 22 pt buttons, 4 pt inset
        // Minimal     : 28..<36   -> title + buttons, no progress labels, 20 pt buttons
        // Micro       : < 28      -> buttons + thin bar only, hide badge text
        let isFull        = h >= 64
        let isComfortable = h >= 48 && h < 64
        let isCompact     = h >= 36 && h < 48
        let isMinimal     = h >= 28 && h < 36
        let isMicro       = h < 28

        let innerInset: CGFloat = isFull ? 10 : (isComfortable ? 6 : 4)
        let contentHeight = max(h - innerInset * 2, 4)
        let buttonSize: CGFloat = isFull ? 28 : (isComfortable ? 24 : (isCompact ? 22 : (isMinimal ? 20 : max(16, h - 8))))
        let spacing: CGFloat = isFull ? 6 : 4
        let progressWidth: CGFloat = isFull ? 52 : (isComfortable ? 48 : (isCompact ? 44 : 36))
        let progressHeight: CGFloat = isFull ? 8 : (isComfortable ? 6 : (isCompact ? 4 : 3))

        // ---- Background ----
        backgroundEffectView.frame = bounds
        let bgRadius = isFull
            ? ThemeTokens.Radius.controlStrip
            : ThemeTokens.Radius.Ribbon.controlStrip
        ThemeTokens.applyGlass(
            to: backgroundEffectView.layer,
            fill: ThemeTokens.Palette.controlStripFill,
            stroke: ThemeTokens.Palette.controlStripStroke,
            radius: bgRadius
        )

        // ---- Right-aligned controls (buttons + progress) ----
        let transportVisible = h >= 36
        let densitySize: CGFloat = transportVisible ? (isFull ? 24 : (isComfortable ? 22 : buttonSize)) : 0
        let skipSize: CGFloat = transportVisible ? buttonSize : 0
        let fontButtonSize: CGFloat = transportVisible ? buttonSize : 0

        let toggleY = (h - buttonSize) / 2
        let quitX = w - innerInset - buttonSize
        quitButton.frame = CGRect(x: quitX, y: toggleY, width: buttonSize, height: buttonSize)
        let toggleX = quitX - spacing - buttonSize
        togglePlaybackButton.frame = CGRect(x: toggleX, y: toggleY, width: buttonSize, height: buttonSize)

        let skipForwardX = toggleX - spacing - skipSize
        skipForwardButton.frame = CGRect(x: skipForwardX, y: toggleY, width: skipSize, height: skipSize)
        skipForwardButton.isHidden = !transportVisible

        let skipBackwardX = skipForwardX - spacing - skipSize
        skipBackwardButton.frame = CGRect(x: skipBackwardX, y: toggleY, width: skipSize, height: skipSize)
        skipBackwardButton.isHidden = !transportVisible

        let densityX = skipBackwardX - spacing - densitySize
        densityButton.frame = CGRect(x: densityX, y: (h - densitySize) / 2, width: densitySize, height: densitySize)
        densityButton.isHidden = !transportVisible

        let increaseFontSizeX = densityX - spacing - fontButtonSize
        increaseFontSizeButton.frame = CGRect(x: increaseFontSizeX, y: toggleY, width: fontButtonSize, height: fontButtonSize)
        increaseFontSizeButton.isHidden = !transportVisible

        let decreaseFontSizeX = increaseFontSizeX - spacing - fontButtonSize
        decreaseFontSizeButton.frame = CGRect(x: decreaseFontSizeX, y: toggleY, width: fontButtonSize, height: fontButtonSize)
        decreaseFontSizeButton.isHidden = !transportVisible

        let replayX = transportVisible ? decreaseFontSizeX - spacing - buttonSize : toggleX - spacing - buttonSize
        replayButton.frame = CGRect(x: replayX, y: toggleY, width: buttonSize, height: buttonSize)
        let buttonGroupLeft = replayButton.frame.minX

        let maxProgressRight = replayX - spacing
        let progressX = max(innerInset, maxProgressRight - progressWidth)
        let progressW = min(progressWidth, max(maxProgressRight - innerInset, 0))
        let progressY = (h - progressHeight) / 2
        progressIndicator.frame = CGRect(x: progressX, y: progressY, width: progressW, height: progressHeight)

        let labelHeight: CGFloat = isFull ? 12 : 10
        let labelOffset: CGFloat = isFull ? 2 : 1
        progressLabel.frame = CGRect(
            x: progressX,
            y: progressIndicator.frame.maxY + labelOffset,
            width: progressW,
            height: labelHeight
        )
        playbackRateLabel.frame = CGRect(
            x: progressX,
            y: progressIndicator.frame.minY - labelOffset - labelHeight,
            width: progressW,
            height: labelHeight
        )

        let hasProgressRoom = progressW >= 24 && buttonGroupLeft >= innerInset + 56
        progressIndicator.isHidden = !hasProgressRoom
        progressLabel.isHidden = !hasProgressRoom || !(isFull || isComfortable || isCompact)
        playbackRateLabel.isHidden = !hasProgressRoom || !(isFull || isComfortable)

        // ---- Intake badge (left) ----
        let badgeWidth: CGFloat = {
            if isMicro { return 0 }
            let availableBeforeButtons = max(buttonGroupLeft - spacing - innerInset, 0)
            guard availableBeforeButtons >= 32 else { return 0 }
            let preferred: CGFloat = isFull ? 74 : (isComfortable ? 64 : (isCompact ? 56 : 44))
            return min(preferred, max(32, w * 0.12), availableBeforeButtons)
        }()
        intakeBadgeView.frame = CGRect(x: innerInset, y: innerInset, width: badgeWidth, height: contentHeight)
        intakeBadgeView.isHidden = badgeWidth <= 0
        let badgeRadius = isFull
            ? ThemeTokens.Radius.intakeBadge
            : ThemeTokens.Radius.Ribbon.intakeBadge
        ThemeTokens.applyGlass(
            to: intakeBadgeView.layer,
            fill: ThemeTokens.Palette.intakeBadgeFill,
            stroke: ThemeTokens.Palette.intakeBadgeStroke,
            radius: badgeRadius
        )

        // Badge text: robust vertical stacking that respects actual badge height
        if badgeWidth > 0, isFull || isComfortable {
            let titleFont = isFull
                ? ThemeTokens.Typography.Ribbon.intakeBadgeTitle
                : ThemeTokens.Typography.Ribbon.Comfortable.intakeBadgeTitle
            let detailFont = isFull
                ? ThemeTokens.Typography.Ribbon.intakeBadgeDetail
                : ThemeTokens.Typography.Ribbon.Comfortable.intakeBadgeDetail
            let titleH = titleFont.pointSize + 3
            let detailH = detailFont.pointSize + 2
            let gap: CGFloat = isFull ? 2 : 1
            let totalH = titleH + detailH + gap
            let startY = max((contentHeight - totalH) / 2, 2)

            intakeTitleLabel.font = titleFont
            intakeDetailLabel.font = detailFont
            intakeTitleLabel.frame = CGRect(
                x: 6,
                y: startY + detailH + gap,
                width: max(badgeWidth - 12, 0),
                height: titleH
            )
            intakeDetailLabel.frame = CGRect(
                x: 6,
                y: startY,
                width: max(badgeWidth - 12, 0),
                height: detailH
            )
            intakeDetailLabel.isHidden = false
        } else if badgeWidth > 0 {
            let singleFont = ThemeTokens.Typography.Ribbon.intakeBadgeTitle
            let singleH = singleFont.pointSize + 2
            intakeTitleLabel.font = singleFont
            intakeTitleLabel.frame = CGRect(
                x: 4,
                y: max((contentHeight - singleH) / 2, 2),
                width: max(badgeWidth - 8, 0),
                height: singleH
            )
            intakeDetailLabel.isHidden = true
        } else {
            intakeTitleLabel.isHidden = true
            intakeDetailLabel.isHidden = true
        }

        // ---- Center text (title + detail) ----
        let textMargin: CGFloat = isFull ? 10 : 6
        let textX = badgeWidth > 0 ? intakeBadgeView.frame.maxX + textMargin : innerInset
        let textMaxX = (hasProgressRoom ? progressIndicator.frame.minX : buttonGroupLeft) - textMargin
        let textWidth = max(textMaxX - textX, 0)
        let hasTextRoom = textWidth >= 40

        if isFull, hasTextRoom {
            titleLabel.frame = CGRect(x: textX, y: h / 2 + 2, width: textWidth, height: 16)
            detailLabel.frame = CGRect(x: textX, y: h / 2 - 14, width: textWidth, height: 13)
            detailLabel.isHidden = false
        } else if (isComfortable || isCompact || isMinimal), hasTextRoom {
            let centerH: CGFloat = isComfortable ? 14 : 13
            titleLabel.frame = CGRect(x: textX, y: (h - centerH) / 2, width: textWidth, height: centerH)
            detailLabel.isHidden = true
        } else {
            // Hide text when the inline button row consumes the compact control strip.
            titleLabel.isHidden = true
            detailLabel.isHidden = true
        }

        // ---- Button style refresh (resizes corner radius when height changes) ----
        applyButtonStyle(togglePlaybackButton, enabled: model.canTogglePlayback)
        applyButtonStyle(replayButton, enabled: model.canReplay)
        applyButtonStyle(skipBackwardButton, enabled: model.canSkip)
        applyButtonStyle(skipForwardButton, enabled: model.canSkip)
        applyButtonStyle(densityButton, enabled: model.canCycleDensity)
        applyButtonStyle(decreaseFontSizeButton, enabled: model.canDecreaseTickerFontSize)
        applyButtonStyle(increaseFontSizeButton, enabled: model.canIncreaseTickerFontSize)
        applyButtonStyle(quitButton, enabled: true)

        updateTrackingAreas()
    }

    func apply(_ model: ControlStripViewModel) {
        self.model = model

        intakeTitleLabel.stringValue = model.intakeTitle
        intakeDetailLabel.stringValue = model.intakeDetail
        titleLabel.stringValue = model.title
        detailLabel.stringValue = model.detail
        progressLabel.stringValue = model.progressText
        playbackRateLabel.stringValue = model.playbackRateText
        progressIndicator.doubleValue = min(max(model.progress * 100, 0), 100)

        let toggleSymbol = model.isPlaying ? "pause.fill" : "play.fill"
        let toggleLabel = model.isPlaying ? "Pause" : "Play"
        togglePlaybackButton.image = NSImage(systemSymbolName: toggleSymbol, accessibilityDescription: toggleLabel)
        togglePlaybackButton.setAccessibilityLabel(toggleLabel)
        togglePlaybackButton.isEnabled = model.canTogglePlayback
        replayButton.isEnabled = model.canReplay
        skipBackwardButton.isEnabled = model.canSkip
        skipForwardButton.isEnabled = model.canSkip
        densityButton.image = NSImage(systemSymbolName: model.density.symbolName, accessibilityDescription: model.density.label)
        densityButton.isEnabled = model.canCycleDensity
        decreaseFontSizeButton.isEnabled = model.canDecreaseTickerFontSize
        increaseFontSizeButton.isEnabled = model.canIncreaseTickerFontSize

        applyButtonStyle(togglePlaybackButton, enabled: model.canTogglePlayback)
        applyButtonStyle(replayButton, enabled: model.canReplay)
        applyButtonStyle(skipBackwardButton, enabled: model.canSkip)
        applyButtonStyle(skipForwardButton, enabled: model.canSkip)
        applyButtonStyle(densityButton, enabled: model.canCycleDensity)
        applyButtonStyle(decreaseFontSizeButton, enabled: model.canDecreaseTickerFontSize)
        applyButtonStyle(increaseFontSizeButton, enabled: model.canIncreaseTickerFontSize)
        applyButtonStyle(quitButton, enabled: true)

        // Restore visibility in case layout() hid them
        titleLabel.isHidden = false
        detailLabel.isHidden = false
        intakeBadgeView.isHidden = false
        intakeTitleLabel.isHidden = false
        intakeDetailLabel.isHidden = false
        progressIndicator.isHidden = false
        needsLayout = true
    }

    private func setup() {
        backgroundEffectView.material = .hudWindow
        backgroundEffectView.state = .active
        backgroundEffectView.blendingMode = .withinWindow
        backgroundEffectView.wantsLayer = true
        addSubview(backgroundEffectView)

        intakeBadgeView.material = .sidebar
        intakeBadgeView.state = .active
        intakeBadgeView.blendingMode = .withinWindow
        intakeBadgeView.wantsLayer = true
        backgroundEffectView.addSubview(intakeBadgeView)

        configure(label: intakeTitleLabel, font: ThemeTokens.Typography.Ribbon.intakeBadgeTitle, color: ThemeTokens.Palette.primaryText)
        configure(label: intakeDetailLabel, font: ThemeTokens.Typography.Ribbon.intakeBadgeDetail, color: ThemeTokens.Palette.tertiaryText)
        intakeBadgeView.addSubview(intakeTitleLabel)
        intakeBadgeView.addSubview(intakeDetailLabel)

        configure(label: titleLabel, font: ThemeTokens.Typography.Ribbon.controlTitle, color: ThemeTokens.Palette.primaryText)
        configure(label: detailLabel, font: ThemeTokens.Typography.Ribbon.controlDetail, color: ThemeTokens.Palette.secondaryText)
        backgroundEffectView.addSubview(titleLabel)
        backgroundEffectView.addSubview(detailLabel)

        configure(label: progressLabel, font: ThemeTokens.Typography.Ribbon.progressLabel, color: ThemeTokens.Palette.tertiaryText)
        progressLabel.alignment = .right
        configure(label: playbackRateLabel, font: ThemeTokens.Typography.Ribbon.progressLabel, color: ThemeTokens.Palette.tertiaryText)
        playbackRateLabel.alignment = .right
        backgroundEffectView.addSubview(progressLabel)
        backgroundEffectView.addSubview(playbackRateLabel)

        progressIndicator.isIndeterminate = false
        progressIndicator.minValue = 0
        progressIndicator.maxValue = 100
        progressIndicator.style = .bar
        progressIndicator.wantsLayer = true
        progressIndicator.layer?.cornerRadius = 2
        backgroundEffectView.addSubview(progressIndicator)

        configure(button: replayButton, symbol: "arrow.counterclockwise", accessibilityLabel: "Replay")
        replayButton.target = self
        replayButton.action = #selector(handleReplay)
        backgroundEffectView.addSubview(replayButton)

        configure(button: skipBackwardButton, symbol: "gobackward.15", accessibilityLabel: "Skip backward 15 seconds")
        skipBackwardButton.target = self
        skipBackwardButton.action = #selector(handleSkipBackward)
        backgroundEffectView.addSubview(skipBackwardButton)

        configure(button: skipForwardButton, symbol: "goforward.15", accessibilityLabel: "Skip forward 15 seconds")
        skipForwardButton.target = self
        skipForwardButton.action = #selector(handleSkipForward)
        backgroundEffectView.addSubview(skipForwardButton)

        configure(button: togglePlaybackButton, symbol: "play.fill", accessibilityLabel: "Play")
        togglePlaybackButton.target = self
        togglePlaybackButton.action = #selector(handleTogglePlayback)
        backgroundEffectView.addSubview(togglePlaybackButton)

        configure(button: densityButton, symbol: PlaybackDensity.standard.symbolName, accessibilityLabel: "Cycle playback density")
        densityButton.target = self
        densityButton.action = #selector(handleCycleDensity)
        backgroundEffectView.addSubview(densityButton)

        configure(button: decreaseFontSizeButton, symbol: "minus", accessibilityLabel: "Decrease ticker font size")
        decreaseFontSizeButton.target = self
        decreaseFontSizeButton.action = #selector(handleDecreaseTickerFontSize)
        backgroundEffectView.addSubview(decreaseFontSizeButton)

        configure(button: increaseFontSizeButton, symbol: "plus", accessibilityLabel: "Increase ticker font size")
        increaseFontSizeButton.target = self
        increaseFontSizeButton.action = #selector(handleIncreaseTickerFontSize)
        backgroundEffectView.addSubview(increaseFontSizeButton)

        configure(button: quitButton, symbol: "power", accessibilityLabel: "Quit Edge Danmaku")
        quitButton.target = self
        quitButton.action = #selector(handleQuit)
        backgroundEffectView.addSubview(quitButton)
    }

    private func configure(label: NSTextField, font: NSFont, color: NSColor) {
        label.font = font
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        label.usesSingleLineMode = true
        label.maximumNumberOfLines = 1
        label.backgroundColor = .clear
        label.isBordered = false
        label.isEditable = false
        label.isSelectable = false
    }

    private func configure(button: NSButton, symbol: String, accessibilityLabel: String) {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: accessibilityLabel)
        button.imageScaling = .scaleProportionallyDown
        button.bezelStyle = .regularSquare
        button.isBordered = false
        button.wantsLayer = true
        button.contentTintColor = ThemeTokens.Palette.primaryText
        button.setAccessibilityLabel(accessibilityLabel)
        button.toolTip = accessibilityLabel
    }

    private func applyButtonStyle(_ button: NSButton, enabled: Bool) {
        button.alphaValue = enabled ? 1 : 0.35
        let radius = bounds.height >= 48
            ? ThemeTokens.Radius.button
            : ThemeTokens.Radius.Ribbon.button
        button.layer?.backgroundColor = enabled
            ? ThemeTokens.Palette.buttonFill.cgColor
            : ThemeTokens.Palette.buttonFillDisabled.cgColor
        button.layer?.cornerRadius = radius
        button.layer?.borderWidth = 0
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: togglePlaybackButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": togglePlaybackButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: replayButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": replayButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: skipBackwardButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": skipBackwardButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: skipForwardButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": skipForwardButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: densityButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": densityButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: decreaseFontSizeButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": decreaseFontSizeButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: increaseFontSizeButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": increaseFontSizeButton]
        ))
        addTrackingArea(NSTrackingArea(
            rect: quitButton.frame,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self,
            userInfo: ["button": quitButton]
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        guard let button = event.trackingArea?.userInfo?["button"] as? NSButton,
              button.isEnabled else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            button.animator().layer?.backgroundColor = ThemeTokens.Palette.buttonFill
                .withAlphaComponent(0.24)
                .cgColor
            button.animator().layer?.borderColor = ThemeTokens.Palette.accent
                .withAlphaComponent(0.18)
                .cgColor
            button.animator().layer?.borderWidth = 1.0
        }
    }

    override func mouseExited(with event: NSEvent) {
        guard let button = event.trackingArea?.userInfo?["button"] as? NSButton else { return }
        let fill = button.isEnabled
            ? ThemeTokens.Palette.buttonFill
            : ThemeTokens.Palette.buttonFillDisabled
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            button.animator().layer?.backgroundColor = fill.cgColor
            button.animator().layer?.borderWidth = 0
        }
    }

    // MARK: - Seek Interaction

    private var isScrubbing = false

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if progressIndicator.frame.contains(point), canSeekInteractively {
            isScrubbing = true
            handleSeek(at: point)
        } else {
            super.mouseDown(with: event)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        if isScrubbing {
            let point = convert(event.locationInWindow, from: nil)
            handleSeek(at: point)
        } else {
            super.mouseDragged(with: event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if isScrubbing {
            isScrubbing = false
        } else {
            super.mouseUp(with: event)
        }
    }

    private var canSeekInteractively: Bool {
        model.canSeek && bounds.height >= 36
    }

    private func handleSeek(at point: NSPoint) {
        let progressFrame = progressIndicator.frame
        guard progressFrame.width > 0 else { return }
        let rawProgress = (point.x - progressFrame.minX) / progressFrame.width
        let clampedProgress = min(max(rawProgress, 0), 1)
        onSeek?(clampedProgress)
    }

    @objc private func handleReplay() {
        onReplay?()
    }

    @objc private func handleTogglePlayback() {
        onTogglePlayback?()
    }

    @objc private func handleCycleDensity() {
        onCycleDensity?()
    }

    @objc private func handleDecreaseTickerFontSize() {
        onDecreaseTickerFontSize?()
    }

    @objc private func handleIncreaseTickerFontSize() {
        onIncreaseTickerFontSize?()
    }

    @objc private func handleSkipBackward() {
        onSkipBackward?()
    }

    @objc private func handleSkipForward() {
        onSkipForward?()
    }

    @objc private func handleQuit() {
        onQuit?()
    }
}

import Cocoa

@MainActor
final class FlowingBorderView: NSView {
    private let borderLayer = ThemeTokens.makeFlowingBorderLayer()

    var cornerRadius: CGFloat = 8 {
        didSet { updateLayerGeometry() }
    }

    var isFlowingEnabled: Bool = true {
        didSet { updateAnimationState() }
    }

    var flowDuration: TimeInterval = ThemeTokens.Flow.Border.rotationDuration {
        didSet { borderLayer.animationDuration = flowDuration }
    }

    var staticOpacity: Float = ThemeTokens.Flow.Border.reducedMotionOpacity {
        didSet { updateAnimationState() }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setup()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup() {
        layer?.addSublayer(borderLayer)
        updateLayerGeometry()
        updateAnimationState()
    }

    override func layout() {
        super.layout()
        updateLayerGeometry()
    }

    private func updateAnimationState() {
        let shouldReduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let shouldAnimate = isFlowingEnabled && !shouldReduceMotion

        borderLayer.idleOpacity = isFlowingEnabled ? staticOpacity : 0
        borderLayer.isAnimationEnabled = shouldAnimate
    }

    private func updateLayerGeometry() {
        borderLayer.frame = bounds
        borderLayer.flowingCornerRadius = cornerRadius
    }
}

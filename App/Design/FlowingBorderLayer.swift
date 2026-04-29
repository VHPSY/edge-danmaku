import AppKit
import QuartzCore

final class FlowingBorderLayer: CALayer {
    private let gradientLayer: CAGradientLayer
    private let maskShape: CAShapeLayer

    var flowingBorderWidth: CGFloat = 1.5 {
        didSet { setNeedsLayout() }
    }

    var flowingCornerRadius: CGFloat = 8.0 {
        didSet { setNeedsLayout() }
    }

    var animationDuration: TimeInterval = ThemeTokens.Flow.Border.rotationDuration {
        didSet { restartAnimation() }
    }

    var idleOpacity: Float = ThemeTokens.Flow.Border.reducedMotionOpacity {
        didSet { updateAnimationState() }
    }

    var isAnimationEnabled: Bool = true {
        didSet { updateAnimationState() }
    }

    override init() {
        gradientLayer = CAGradientLayer()
        maskShape = CAShapeLayer()
        super.init()
        setup()
    }

    override init(layer: Any) {
        gradientLayer = CAGradientLayer()
        maskShape = CAShapeLayer()
        super.init(layer: layer)

        if let source = layer as? FlowingBorderLayer {
            flowingBorderWidth = source.flowingBorderWidth
            flowingCornerRadius = source.flowingCornerRadius
            animationDuration = source.animationDuration
            idleOpacity = source.idleOpacity
            isAnimationEnabled = source.isAnimationEnabled
        }

        setup()
    }

    required init?(coder: NSCoder) {
        gradientLayer = CAGradientLayer()
        maskShape = CAShapeLayer()
        super.init(coder: coder)
        setup()
    }

    override func layoutSublayers() {
        super.layoutSublayers()
        gradientLayer.frame = bounds
        let inset = flowingBorderWidth / 2
        let rect = bounds.insetBy(dx: inset, dy: inset)
        maskShape.path = CGPath(
            roundedRect: rect,
            cornerWidth: flowingCornerRadius,
            cornerHeight: flowingCornerRadius,
            transform: nil
        )
        maskShape.lineWidth = flowingBorderWidth
    }

    private func setup() {
        sublayers?.forEach { $0.removeFromSuperlayer() }

        gradientLayer.type = .conic
        gradientLayer.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradientLayer.endPoint = CGPoint(x: 1.0, y: 0.5)
        gradientLayer.colors = ThemeTokens.Flow.Border.gradientStops.map { $0.cgColor }
        gradientLayer.locations = ThemeTokens.Flow.Border.gradientLocations as [NSNumber]
        addSublayer(gradientLayer)

        maskShape.fillColor = nil
        maskShape.strokeColor = NSColor.black.cgColor
        maskShape.lineWidth = flowingBorderWidth
        gradientLayer.mask = maskShape

        updateAnimationState()
    }

    private func restartAnimation() {
        gradientLayer.removeAnimation(forKey: "flow")

        let rotation = CABasicAnimation(keyPath: "transform.rotation.z")
        rotation.fromValue = 0
        rotation.toValue = Double.pi * 2
        rotation.duration = animationDuration
        rotation.repeatCount = .infinity
        rotation.timingFunction = CAMediaTimingFunction(name: .linear)
        gradientLayer.add(rotation, forKey: "flow")
    }

    private func updateAnimationState() {
        if isAnimationEnabled {
            gradientLayer.opacity = 1
            restartAnimation()
        } else {
            gradientLayer.removeAnimation(forKey: "flow")
            gradientLayer.opacity = idleOpacity
        }
    }
}

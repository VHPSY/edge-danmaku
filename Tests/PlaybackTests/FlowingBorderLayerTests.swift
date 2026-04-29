import Testing
import AppKit
import QuartzCore
@testable import EdgeDanmakuApp

struct FlowingBorderLayerTests {
    @Test
    func layerCreatesGradientSublayer() {
        let layer = FlowingBorderLayer()
        #expect(layer.sublayers?.count == 1)
        #expect(layer.sublayers?.first is CAGradientLayer)
    }

    @Test
    func gradientIsConic() {
        let layer = FlowingBorderLayer()
        guard let gradient = layer.sublayers?.first as? CAGradientLayer else {
            Issue.record("Expected CAGradientLayer sublayer")
            return
        }
        #expect(gradient.type == .conic)
    }

    @Test
    func gradientHasMaskShapeLayer() {
        let layer = FlowingBorderLayer()
        guard let gradient = layer.sublayers?.first as? CAGradientLayer else {
            Issue.record("Expected CAGradientLayer sublayer")
            return
        }
        #expect(gradient.mask is CAShapeLayer)
    }

    @Test
    func maskShapeUsesStrokeNotFill() {
        let layer = FlowingBorderLayer()
        guard let gradient = layer.sublayers?.first as? CAGradientLayer,
              let mask = gradient.mask as? CAShapeLayer else {
            Issue.record("Expected masked gradient")
            return
        }
        #expect(mask.fillColor == nil)
        #expect(mask.strokeColor == NSColor.black.cgColor)
    }

    @Test
    func animationIsAddedOnInit() {
        let layer = FlowingBorderLayer()
        guard let gradient = layer.sublayers?.first as? CAGradientLayer else {
            Issue.record("Expected CAGradientLayer sublayer")
            return
        }
        let animation = gradient.animation(forKey: "flow")
        #expect(animation != nil)
    }

    @Test
    func animationRotatesIndefinitely() {
        let layer = FlowingBorderLayer()
        guard let gradient = layer.sublayers?.first as? CAGradientLayer,
              let animation = gradient.animation(forKey: "flow") as? CABasicAnimation else {
            Issue.record("Expected CABasicAnimation")
            return
        }
        #expect(animation.keyPath == "transform.rotation.z")
        #expect(animation.repeatCount == .infinity)
        #expect(animation.duration == ThemeTokens.Flow.Border.rotationDuration)
    }

    @Test
    func tokenGradientStopsAreNonEmpty() {
        #expect(!ThemeTokens.Flow.Border.gradientStops.isEmpty)
    }

    @Test
    func tokenGradientLocationsMatchStopCount() {
        #expect(ThemeTokens.Flow.Border.gradientLocations.count == ThemeTokens.Flow.Border.gradientStops.count)
    }

    @Test
    func tokenBorderWidthIsThin() {
        #expect(ThemeTokens.Flow.Border.borderWidth <= 2.0)
    }

    @Test
    func factoryMethodReturnsConfiguredLayer() {
        let layer = ThemeTokens.makeFlowingBorderLayer()
        #expect(layer.flowingBorderWidth == ThemeTokens.Flow.Border.borderWidth)
        #expect(layer.flowingCornerRadius == ThemeTokens.Flow.Border.cornerRadius)
        #expect(layer.animationDuration == ThemeTokens.Flow.Border.rotationDuration)
    }

    @Test
    func layoutUpdatesMaskPath() {
        let layer = FlowingBorderLayer()
        layer.bounds = CGRect(x: 0, y: 0, width: 200, height: 48)
        layer.setNeedsLayout()
        layer.layoutIfNeeded()

        guard let gradient = layer.sublayers?.first as? CAGradientLayer,
              let mask = gradient.mask as? CAShapeLayer else {
            Issue.record("Expected masked gradient")
            return
        }
        #expect(mask.path != nil)
    }

    @Test
    func presentationCopyPreservesConfiguration() {
        let source = FlowingBorderLayer()
        source.flowingBorderWidth = 2.0
        source.flowingCornerRadius = 14.0
        source.animationDuration = 9.0
        source.idleOpacity = 0.35
        source.isAnimationEnabled = false

        let copy = FlowingBorderLayer(layer: source)

        #expect(copy.flowingBorderWidth == 2.0)
        #expect(copy.flowingCornerRadius == 14.0)
        #expect(copy.animationDuration == 9.0)
        #expect(copy.idleOpacity == 0.35)
        #expect(copy.isAnimationEnabled == false)
        #expect(copy.sublayers?.count == 1)
    }
}

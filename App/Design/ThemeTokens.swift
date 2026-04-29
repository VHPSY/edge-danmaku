import AppKit

@MainActor
enum ThemeTokens {
    enum Layout {
        static let outerInset: CGFloat = 12
        static let innerInset: CGFloat = 10
        static let headerHeight: CGFloat = 64
        static let controlStripHeight: CGFloat = 60
        static let headerToSurfaceSpacing: CGFloat = 10
        static let surfaceToControlsSpacing: CGFloat = 12
        static let panelMinimumSurfaceHeight: CGFloat = 120

        /// Bottom-ribbon compact values. Adopted by shell geometry owners (B4) and
        /// control layout (B5). Legacy values above remain for tall-panel fallback.
        enum Ribbon {
            static let outerInset: CGFloat = 4
            static let innerInset: CGFloat = 4
            static let controlStripHeight: CGFloat = 32
            static let surfaceToControlsSpacing: CGFloat = 2
            static let panelMinimumSurfaceHeight: CGFloat = 20
        }
    }

    enum Radius {
        static let panel: CGFloat = 22
        static let surface: CGFloat = 18
        static let controlStrip: CGFloat = 16
        static let intakeBadge: CGFloat = 12
        static let button: CGFloat = 10
        static let border: CGFloat = 1

        /// Bottom-ribbon compact radii. Surfaces read as flush, continuous edges.
        enum Ribbon {
            static let panel: CGFloat = 8
            static let surface: CGFloat = 4
            static let controlStrip: CGFloat = 4
            static let intakeBadge: CGFloat = 4
            static let button: CGFloat = 4
        }
    }

    enum Palette {
        static let panelFill = NSColor(calibratedWhite: 0.09, alpha: 0.48)
        static let panelStroke = NSColor.white.withAlphaComponent(0.12)
        static let panelShadow = NSColor.black.withAlphaComponent(0.28)

        static let surfaceFill = NSColor(calibratedWhite: 0.10, alpha: 0.30)
        static let surfaceStroke = NSColor.white.withAlphaComponent(0.08)
        static let dropHighlight = NSColor(
            calibratedRed: 0.36,
            green: 0.59,
            blue: 0.95,
            alpha: 0.92
        )

        static let controlStripFill = NSColor(calibratedWhite: 0.14, alpha: 0.52)
        static let controlStripStroke = NSColor.white.withAlphaComponent(0.10)
        static let intakeBadgeFill = NSColor(calibratedWhite: 0.18, alpha: 0.72)
        static let intakeBadgeStroke = NSColor.white.withAlphaComponent(0.08)
        static let buttonFill = NSColor.white.withAlphaComponent(0.08)
        static let buttonFillDisabled = NSColor.white.withAlphaComponent(0.04)
        static let accent = NSColor(
            calibratedRed: 0.38,
            green: 0.58,
            blue: 0.93,
            alpha: 1
        )

        static let primaryText = NSColor(calibratedWhite: 0.97, alpha: 0.96)
        static let secondaryText = NSColor(calibratedWhite: 0.82, alpha: 0.92)
        static let tertiaryText = NSColor(calibratedWhite: 0.68, alpha: 0.88)
        static let progressTrack = NSColor.white.withAlphaComponent(0.12)

        /// Subtle glow tint used by the flowing border when it passes a control edge.
        static let flowingBorderGlow = NSColor(
            calibratedRed: 0.62,
            green: 0.78,
            blue: 0.95,
            alpha: 0.12
        )
    }

    @MainActor
    enum Typography {
        static let panelTitle = NSFont.systemFont(ofSize: 15, weight: .semibold)
        static let panelStatus = NSFont.systemFont(ofSize: 12, weight: .regular)
        static let emptyTitle = NSFont.systemFont(ofSize: 15, weight: .medium)
        static let emptyDetail = NSFont.systemFont(ofSize: 12, weight: .regular)
        static let controlTitle = NSFont.systemFont(ofSize: 12, weight: .semibold)
        static let controlDetail = NSFont.systemFont(ofSize: 11, weight: .regular)
        static let intakeBadgeTitle = NSFont.systemFont(ofSize: 10, weight: .semibold)
        static let intakeBadgeDetail = NSFont.systemFont(ofSize: 10, weight: .regular)
        static let progressLabel = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
        static let danmaku = NSFont.systemFont(ofSize: 20, weight: .medium)

        /// Bottom-ribbon compact type sizes for high-density, low-height layouts.
        @MainActor
        enum Ribbon {
            static let controlTitle = NSFont.systemFont(ofSize: 11, weight: .semibold)
            static let controlDetail = NSFont.systemFont(ofSize: 10, weight: .regular)
            static let intakeBadgeTitle = NSFont.systemFont(ofSize: 9, weight: .semibold)
            static let intakeBadgeDetail = NSFont.systemFont(ofSize: 9, weight: .regular)
            static let progressLabel = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium)
            static let danmaku = NSFont.systemFont(ofSize: 14, weight: .medium)

            /// Slightly larger variant for the 56 pt band so it does not feel cramped.
            @MainActor
            enum Comfortable {
                static let controlTitle = NSFont.systemFont(ofSize: 12, weight: .semibold)
                static let controlDetail = NSFont.systemFont(ofSize: 11, weight: .regular)
                static let intakeBadgeTitle = NSFont.systemFont(ofSize: 10, weight: .semibold)
                static let intakeBadgeDetail = NSFont.systemFont(ofSize: 10, weight: .regular)
                static let progressLabel = NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .medium)
            }
        }
    }

    enum Motion {
        static let progressTimerInterval: TimeInterval = 0.20
        static let defaultPlaybackRateText = "1.00x"
    }

    enum Flow {
        enum Border {
            static let rotationDuration: TimeInterval = 10.0
            static let borderWidth: CGFloat = 1.2
            static let cornerRadius: CGFloat = 8.0
            static let glowRadius: CGFloat = 4.0
            static let glowOpacity: Float = 0.18
            static let reducedMotionOpacity: Float = 0.25

            /// Low-saturation cool sweep: mostly transparent with a narrow
            /// pale-blue highlight arc. Keeps text readable at 48 pt ribbon.
            static let gradientStops: [NSColor] = [
                NSColor.clear,
                NSColor.clear,
                NSColor(
                    calibratedRed: 0.62,
                    green: 0.78,
                    blue: 0.95,
                    alpha: 0.22
                ),
                NSColor(
                    calibratedRed: 0.72,
                    green: 0.86,
                    blue: 1.00,
                    alpha: 0.30
                ),
                NSColor(
                    calibratedRed: 0.62,
                    green: 0.78,
                    blue: 0.95,
                    alpha: 0.22
                ),
                NSColor.clear,
                NSColor.clear
            ]

            /// Narrow visible arc (~15 % of the circle) so the sweep is
            /// a thin traveling highlight rather than a heavy glowing ring.
            static let gradientLocations: [CGFloat] = [
                0.00, 0.40, 0.46, 0.50, 0.54, 0.60, 1.00
            ]
        }
    }

    static func applyGlass(
        to layer: CALayer?,
        fill: NSColor,
        stroke: NSColor,
        radius: CGFloat
    ) {
        layer?.backgroundColor = fill.cgColor
        layer?.borderColor = stroke.cgColor
        layer?.borderWidth = Radius.border
        layer?.cornerRadius = radius
    }

    /// Returns a configured flowing border layer. The caller (shell/windowing owner)
    /// must add it as a sublayer and set its frame to match the host view bounds.
    nonisolated static func makeFlowingBorderLayer() -> FlowingBorderLayer {
        let layer = FlowingBorderLayer()
        layer.flowingBorderWidth = Flow.Border.borderWidth
        layer.flowingCornerRadius = Flow.Border.cornerRadius
        layer.animationDuration = Flow.Border.rotationDuration
        return layer
    }
}

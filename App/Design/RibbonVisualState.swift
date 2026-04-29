import AppKit

/// Product-level visual states for the bottom-resident ribbon.
/// Each state drives token-derived border and panel appearance.
enum RibbonVisualState: Equatable, CaseIterable {
    case idle
    case dropTargeted
    case playing
    case paused
    case completed
}

/// State-driven appearance tokens for the ribbon host.
/// The host view (windowing owner) reads these and applies thin wiring.
struct RibbonStateTokens {
    struct Border {
        let isFlowing: Bool
        let flowDuration: TimeInterval
        let staticOpacity: Float
    }

    struct Panel {
        let strokeColor: NSColor
        let strokeWidth: CGFloat
        let shadowOpacity: Float
    }

    static func border(for state: RibbonVisualState) -> Border {
        switch state {
        case .idle:
            return Border(
                isFlowing: true,
                flowDuration: ThemeTokens.Flow.Border.rotationDuration,
                staticOpacity: ThemeTokens.Flow.Border.reducedMotionOpacity
            )
        case .dropTargeted:
            return Border(
                isFlowing: false,
                flowDuration: ThemeTokens.Flow.Border.rotationDuration,
                staticOpacity: 0.45
            )
        case .playing:
            return Border(
                isFlowing: true,
                flowDuration: 6.0,
                staticOpacity: 0.30
            )
        case .paused:
            return Border(
                isFlowing: false,
                flowDuration: ThemeTokens.Flow.Border.rotationDuration,
                staticOpacity: 0.35
            )
        case .completed:
            return Border(
                isFlowing: true,
                flowDuration: 15.0,
                staticOpacity: 0.20
            )
        }
    }

    static func panel(for state: RibbonVisualState) -> Panel {
        switch state {
        case .idle:
            return Panel(
                strokeColor: ThemeTokens.Palette.panelStroke,
                strokeWidth: ThemeTokens.Radius.border,
                shadowOpacity: 1.0
            )
        case .dropTargeted:
            return Panel(
                strokeColor: ThemeTokens.Palette.dropHighlight,
                strokeWidth: 1.5,
                shadowOpacity: 1.0
            )
        case .playing:
            return Panel(
                strokeColor: ThemeTokens.Palette.accent.withAlphaComponent(0.18),
                strokeWidth: ThemeTokens.Radius.border,
                shadowOpacity: 1.0
            )
        case .paused:
            return Panel(
                strokeColor: ThemeTokens.Palette.accent.withAlphaComponent(0.12),
                strokeWidth: ThemeTokens.Radius.border,
                shadowOpacity: 0.85
            )
        case .completed:
            return Panel(
                strokeColor: ThemeTokens.Palette.panelStroke.withAlphaComponent(0.08),
                strokeWidth: 0.5,
                shadowOpacity: 0.75
            )
        }
    }
}

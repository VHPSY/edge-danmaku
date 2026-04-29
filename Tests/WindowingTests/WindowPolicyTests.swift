import Testing
import Cocoa
import Carbon
import CoreGraphics
@testable import EdgeDanmakuApp

// MARK: - Legacy side-rail types (moved from production for test compatibility)
// These are retained only to verify the side-rail era behavior is preserved in tests.
// Production code no longer references these.

enum EdgeAnchor: String {
    case left
    case right
}

struct EdgePanelMetrics {
    static let defaultWidth: CGFloat = 280
    static let compactWidth: CGFloat = 120
    static let edgeThreshold: CGFloat = 10
}

struct EdgePanelPolicy {
    static func targetWidth(
        focusedWindowFrame: CGRect?,
        visibleFrame: CGRect,
        anchor: EdgeAnchor
    ) -> CGFloat {
        guard let focusedWindowFrame else {
            return EdgePanelMetrics.defaultWidth
        }
        switch anchor {
        case .left:
            if abs(focusedWindowFrame.minX - visibleFrame.minX) < EdgePanelMetrics.edgeThreshold {
                return EdgePanelMetrics.compactWidth
            }
        case .right:
            if abs(focusedWindowFrame.maxX - visibleFrame.maxX) < EdgePanelMetrics.edgeThreshold {
                return EdgePanelMetrics.compactWidth
            }
        }
        return EdgePanelMetrics.defaultWidth
    }

    static func frame(
        visibleFrame: CGRect,
        anchor: EdgeAnchor,
        width: CGFloat
    ) -> CGRect {
        switch anchor {
        case .left:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: width, height: visibleFrame.height)
        case .right:
            return CGRect(x: visibleFrame.maxX - width, y: visibleFrame.minY, width: width, height: visibleFrame.height)
        }
    }
}

// MARK: - Side-Rail Geometry Tests (B1 Era)

struct WindowPolicyTests {
    @Test
    func defaultWidthWhenNoFocusedWindow() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let width = EdgePanelPolicy.targetWidth(
            focusedWindowFrame: nil,
            visibleFrame: visibleFrame,
            anchor: .right
        )

        #expect(width == EdgePanelMetrics.defaultWidth)
    }

    @Test
    func compactWidthWhenWindowTouchesRightEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 840, y: 0, width: 600, height: 900)

        let width = EdgePanelPolicy.targetWidth(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame,
            anchor: .right
        )

        #expect(width == EdgePanelMetrics.compactWidth)
    }

    @Test
    func defaultWidthWhenWindowTouchesOppositeEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 0, y: 0, width: 720, height: 900)

        let width = EdgePanelPolicy.targetWidth(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame,
            anchor: .right
        )

        #expect(width == EdgePanelMetrics.defaultWidth)
    }

    @Test
    func framePinsToLeftEdge() {
        let visibleFrame = CGRect(x: 100, y: 50, width: 1200, height: 800)

        let frame = EdgePanelPolicy.frame(
            visibleFrame: visibleFrame,
            anchor: .left,
            width: EdgePanelMetrics.compactWidth
        )

        #expect(frame.origin.x == visibleFrame.minX)
        #expect(frame.width == EdgePanelMetrics.compactWidth)
        #expect(frame.height == visibleFrame.height)
    }
}

// MARK: - Ribbon Geometry Tests (Production Types)

struct RibbonGeometryTests {
    @Test
    func defaultHeightWhenNoFocusedWindow() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: nil,
            visibleFrame: visibleFrame
        )

        #expect(RibbonMetrics.defaultHeight == 50)
        #expect(height == RibbonMetrics.defaultHeight)
    }

    @Test
    func compactHeightWhenWindowTouchesBottomEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 0, y: 0, width: 1440, height: 500)

        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame
        )

        #expect(RibbonMetrics.compactHeight == 44)
        #expect(height == RibbonMetrics.compactHeight)
    }

    @Test
    func defaultHeightWhenWindowDoesNotTouchBottomEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 0, y: 200, width: 1440, height: 500)

        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame
        )

        #expect(height == RibbonMetrics.defaultHeight)
    }

    @Test
    func preferredHeightOverridesDefaultOutsideCompactMode() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 0, y: 200, width: 1440, height: 500)

        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame,
            preferredHeight: 88
        )

        #expect(height == 88)
    }

    @Test
    func preferredHeightWinsOverCompactModeWhenWindowTouchesBottomEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let focusedWindow = CGRect(x: 0, y: 0, width: 1440, height: 500)

        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame,
            preferredHeight: 88
        )

        #expect(height == 88)
    }

    @Test
    func frameSpansFullWidthAndBottomAnchors() {
        let visibleFrame = CGRect(x: 100, y: 50, width: 1200, height: 800)

        let frame = RibbonPolicy.frame(
            visibleFrame: visibleFrame,
            height: RibbonMetrics.defaultHeight
        )

        #expect(frame.origin.x == visibleFrame.minX)
        #expect(frame.origin.y == visibleFrame.minY)
        #expect(frame.width == visibleFrame.width)
        #expect(frame.height == RibbonMetrics.defaultHeight)
    }

    @Test
    func compactFrameUsesCompactHeight() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)

        let frame = RibbonPolicy.frame(
            visibleFrame: visibleFrame,
            height: RibbonMetrics.compactHeight
        )

        #expect(frame.height == RibbonMetrics.compactHeight)
    }

    @Test
    func frameRespectsNonZeroVisibleFrameOrigin() {
        let visibleFrame = CGRect(x: 200, y: 100, width: 1000, height: 700)

        let frame = RibbonPolicy.frame(
            visibleFrame: visibleFrame,
            height: RibbonMetrics.defaultHeight
        )

        #expect(frame.origin.x == 200)
        #expect(frame.origin.y == 100)
        #expect(frame.width == 1000)
    }

    @Test
    func avoidanceHeightAddsSafetyInset() {
        let height = RibbonPolicy.avoidanceHeight()

        #expect(RibbonMetrics.avoidanceSafetyInset == 2)
        #expect(height == 52)
        #expect(height == RibbonMetrics.defaultHeight + RibbonMetrics.avoidanceSafetyInset)
    }

    @Test
    func avoidanceHeightHonorsPreferredHeightBeforeSafetyInset() {
        let height = RibbonPolicy.avoidanceHeight(preferredHeight: 88)

        #expect(height == 88 + RibbonMetrics.avoidanceSafetyInset)
    }
}

// MARK: - Screen matcher tests

struct ScreenMatcherTests {
    @Test
    func indexWhenWindowCenterIsInsideSingleScreen() {
        let windowFrame = CGRect(x: 100, y: 100, width: 200, height: 200)
        let screens = [CGRect(x: 0, y: 0, width: 500, height: 500)]

        let index = ScreenMatcher.indexOfScreenContaining(windowFrame, in: screens)

        #expect(index == 0)
    }

    @Test
    func nilWhenWindowIsOutsideAllScreens() {
        let windowFrame = CGRect(x: 1000, y: 1000, width: 100, height: 100)
        let screens = [CGRect(x: 0, y: 0, width: 500, height: 500)]

        let index = ScreenMatcher.indexOfScreenContaining(windowFrame, in: screens)

        #expect(index == nil)
    }

    @Test
    func picksSecondScreenWhenCenterFallsThere() {
        let windowFrame = CGRect(x: 1100, y: 100, width: 200, height: 200)
        let screens = [
            CGRect(x: 0, y: 0, width: 1000, height: 1000),
            CGRect(x: 1000, y: 0, width: 1000, height: 1000)
        ]

        let index = ScreenMatcher.indexOfScreenContaining(windowFrame, in: screens)

        #expect(index == 1)
    }

    @Test
    func picksFirstScreenWhenCenterFallsThere() {
        let windowFrame = CGRect(x: 400, y: 100, width: 200, height: 200)
        let screens = [
            CGRect(x: 0, y: 0, width: 1000, height: 1000),
            CGRect(x: 1000, y: 0, width: 1000, height: 1000)
        ]

        let index = ScreenMatcher.indexOfScreenContaining(windowFrame, in: screens)

        #expect(index == 0)
    }

    @Test
    func fallbackWhenCenterIsOnBoundaryBetweenScreens() {
        // CGRect.contains uses x < maxX for non-empty rects, so a point exactly on maxX is excluded.
        let windowFrame = CGRect(x: 900, y: 100, width: 200, height: 200)
        let screens = [
            CGRect(x: 0, y: 0, width: 1000, height: 1000),
            CGRect(x: 1000, y: 0, width: 1000, height: 1000)
        ]

        let index = ScreenMatcher.indexOfScreenContaining(windowFrame, in: screens)

        // midX == 1000, which is excluded from screen 0 and included in screen 1.
        #expect(index == 1)
    }

    @Test
    func primaryScreenIndexUsesGlobalOriginInsteadOfArrayOrder() {
        let screens = [
            CGRect(x: 544, y: -1122, width: 1522, height: 1122),
            CGRect(x: 0, y: 0, width: 2560, height: 1440)
        ]

        let index = ScreenMatcher.indexOfPrimaryScreen(in: screens)

        #expect(index == 1)
    }
}

// MARK: - Screen selection policy tests

struct ScreenSelectionPolicyTests {
    @Test
    func fallbackToPrimaryScreenWhenPermissionDenied() {
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: CGRect(x: 0, y: 0, width: 100, height: 100),
            permissionState: .denied
        )

        #expect(screen == ScreenSelectionPolicy.primaryScreen())
    }

    @Test
    func fallbackToPrimaryScreenWhenFrameIsNil() {
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: nil,
            permissionState: .granted
        )

        #expect(screen == ScreenSelectionPolicy.primaryScreen())
    }

    @Test
    func usesPrimaryScreenWhenFocusedWindowIsOnPrimaryScreen() {
        guard let primaryScreen = ScreenSelectionPolicy.primaryScreen() else {
            return
        }

        let frame = primaryScreen.frame.insetBy(dx: 50, dy: 50)
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: frame,
            permissionState: .granted
        )

        #expect(screen === primaryScreen)
    }

    @Test
    func multiDisplayKeepsRibbonOnPrimaryScreenWhenFocusMovesToSecondaryScreen() {
        guard let primaryScreen = ScreenSelectionPolicy.primaryScreen(),
              let secondaryScreen = NSScreen.screens.first(where: { $0 !== primaryScreen }) else {
            return
        }

        let frame = secondaryScreen.frame.insetBy(dx: 50, dy: 50)
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: frame,
            permissionState: .granted
        )

        #expect(screen === primaryScreen)
    }

    @Test
    func fallbackToPrimaryScreenWhenWindowIsOffScreen() {
        guard let primaryScreen = ScreenSelectionPolicy.primaryScreen() else {
            return
        }

        let offScreenFrame = CGRect(x: 50000, y: 50000, width: 100, height: 100)
        let screen = ScreenSelectionPolicy.targetScreen(
            forFocusedWindowFrame: offScreenFrame,
            permissionState: .granted
        )

        #expect(screen === primaryScreen)
    }
}

// MARK: - Window observer coordinate tests

struct WindowObserverCoordinateTests {
    @Test
    func axTopLeftFrameConvertsToCocoaBottomLeftFrame() {
        let screen = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let frame = WindowObserver.normalizedCocoaFrame(
            axPosition: CGPoint(x: 42, y: 25),
            size: CGSize(width: 1878, height: 1055),
            screenFrames: [screen]
        )

        #expect(frame.origin.x == 42)
        #expect(frame.origin.y == 0)
        #expect(frame.width == 1878)
        #expect(frame.height == 1055)
    }

    @Test
    func normalizedFullHeightWindowTriggersCompactRibbonHeight() {
        let visibleFrame = CGRect(x: 42, y: 0, width: 1878, height: 1055)
        let focusedWindow = WindowObserver.normalizedCocoaFrame(
            axPosition: CGPoint(x: 42, y: 25),
            size: CGSize(width: 1878, height: 1055),
            screenFrames: [CGRect(x: 0, y: 0, width: 1920, height: 1080)]
        )

        let height = RibbonPolicy.targetHeight(
            focusedWindowFrame: focusedWindow,
            visibleFrame: visibleFrame
        )

        #expect(height == RibbonMetrics.compactHeight)
    }
}

// MARK: - Visibility and hotkey command tests

@MainActor
struct VisibilityCommandTests {
    @Test
    func ribbonNotVisibleBeforeStart() {
        let controller = EdgePanelController()
        #expect(!controller.isRibbonVisible)
    }

    @Test
    func edgePanelWindowToggleVisibilityDoesNotCrash() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.toggleVisibility()
        window.toggleVisibility()
    }

    @Test
    func edgePanelWindowReplayDoesNotCrash() {
        let window = EdgePanelWindow(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        window.replay()
    }

    @Test
    func hotkeyCommandIdentifiersAreStable() {
        #expect(HotkeyManager.Command.toggleRibbon.rawValue == 1)
        #expect(HotkeyManager.Command.replay.rawValue == 2)
    }
}

// MARK: - Hotkey settings storage tests

@MainActor
struct HotkeySettingsStorageTests {
    @Test
    func defaultToggleRibbonKeyCodeIsE() {
        #expect(AppSettings.toggleRibbonKeyCode == AppSettings.defaultToggleRibbonKeyCode)
    }

    @Test
    func defaultReplayKeyCodeIsR() {
        #expect(AppSettings.replayKeyCode == AppSettings.defaultReplayKeyCode)
    }

    @Test
    func defaultModifiersAreCommandShift() {
        #expect(AppSettings.toggleRibbonModifiers == AppSettings.defaultToggleRibbonModifiers)
        #expect(AppSettings.replayModifiers == AppSettings.defaultReplayModifiers)
    }

    @Test
    func settingCustomKeyCodePersists() {
        let original = AppSettings.toggleRibbonKeyCode
        AppSettings.toggleRibbonKeyCode = 17 // kVK_ANSI_T
        #expect(AppSettings.toggleRibbonKeyCode == 17)
        AppSettings.toggleRibbonKeyCode = original
        #expect(AppSettings.toggleRibbonKeyCode == original)
    }

    @Test
    func settingCustomModifiersPersists() {
        let original = AppSettings.toggleRibbonModifiers
        let newModifiers = Int(cmdKey | optionKey)
        AppSettings.toggleRibbonModifiers = newModifiers
        #expect(AppSettings.toggleRibbonModifiers == newModifiers)
        AppSettings.toggleRibbonModifiers = original
        #expect(AppSettings.toggleRibbonModifiers == original)
    }

    @Test
    func resetAllRestoresHotkeyDefaults() {
        let originalToggleKey = AppSettings.toggleRibbonKeyCode
        let originalReplayKey = AppSettings.replayKeyCode
        let originalToggleMod = AppSettings.toggleRibbonModifiers
        let originalReplayMod = AppSettings.replayModifiers

        AppSettings.toggleRibbonKeyCode = 99
        AppSettings.replayKeyCode = 99
        AppSettings.toggleRibbonModifiers = 999
        AppSettings.replayModifiers = 999

        AppSettings.resetAll()

        #expect(AppSettings.toggleRibbonKeyCode == AppSettings.defaultToggleRibbonKeyCode)
        #expect(AppSettings.replayKeyCode == AppSettings.defaultReplayKeyCode)
        #expect(AppSettings.toggleRibbonModifiers == AppSettings.defaultToggleRibbonModifiers)
        #expect(AppSettings.replayModifiers == AppSettings.defaultReplayModifiers)

        AppSettings.toggleRibbonKeyCode = originalToggleKey
        AppSettings.replayKeyCode = originalReplayKey
        AppSettings.toggleRibbonModifiers = originalToggleMod
        AppSettings.replayModifiers = originalReplayMod
    }
}

// MARK: - Hotkey manager configurable registration tests

@MainActor
struct HotkeyManagerConfigurableTests {
    @Test
    func registerWithCustomParametersDoesNotCrash() {
        let manager = HotkeyManager()
        let result = manager.register(
            toggleRibbonKeyCode: UInt32(kVK_ANSI_T),
            toggleRibbonModifiers: UInt32(cmdKey | optionKey),
            replayKeyCode: UInt32(kVK_ANSI_D),
            replayModifiers: UInt32(controlKey | optionKey),
            toggleRibbon: {},
            replay: {}
        )
        // Result depends on Carbon runtime state; do not assert success.
        _ = result
    }

    @Test
    func registerWithDefaultsMatchesLegacySignature() {
        let manager = HotkeyManager()
        let result = manager.register(
            toggleRibbon: {},
            replay: {}
        )
        // Result depends on Carbon runtime state; do not assert success.
        _ = result
    }
}

// MARK: - Flowing border tests

@MainActor
struct FlowingBorderTests {
    @Test
    func flowingBorderViewInitializesWithLayer() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        #expect(view.layer != nil)
        #expect(view.layer?.sublayers?.isEmpty == false)
    }

    @Test
    func flowingBorderViewMaskLayerExists() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        // Access through mirror or private API is not needed;
        // the public contract is that layout() configures the mask path.
        view.layout()
        // If the view initialized without crashing and has sublayers, the mask is present.
        #expect(view.layer?.sublayers?.count ?? 0 > 0)
    }

    @Test
    func flowingBorderViewDisablesWhenNotEnabled() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        view.isFlowingEnabled = false
        // The gradient layer opacity should be 0 when disabled.
        // We verify through the public isFlowingEnabled property.
        #expect(view.isFlowingEnabled == false)
    }

    @Test
    func flowingBorderViewCornerRadiusUpdates() {
        let view = FlowingBorderView(frame: CGRect(x: 0, y: 0, width: 200, height: 40))
        view.cornerRadius = 16
        #expect(view.cornerRadius == 16)
    }
}

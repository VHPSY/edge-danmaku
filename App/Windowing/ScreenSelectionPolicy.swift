import Cocoa

// MARK: - Pure geometry matcher

enum ScreenMatcher {
    /// Returns the index of the first screen frame whose bounds contain the center point of `windowFrame`.
    static func indexOfScreenContaining(
        _ windowFrame: CGRect,
        in screenFrames: [CGRect]
    ) -> Int? {
        let center = CGPoint(x: windowFrame.midX, y: windowFrame.midY)
        return screenFrames.firstIndex { $0.contains(center) }
    }

    /// Returns the primary display by AppKit global-coordinate convention.
    /// The primary display owns the global origin; this is more stable than
    /// relying on screen array order when Sidecar or AirPlay displays appear.
    static func indexOfPrimaryScreen(in screenFrames: [CGRect]) -> Int? {
        screenFrames.firstIndex { $0.contains(CGPoint.zero) }
    }
}

// MARK: - Screen selection policy

struct ScreenSelectionPolicy {
    /// Chooses the target screen for the ribbon.
    ///
    /// Rules:
    /// - The ribbon is pinned to the primary display so playback layers are not
    ///   rebuilt when focus moves across displays.
    /// - The primary display owns global coordinate origin `(0, 0)`, falling
    ///   back to `NSScreen.main` and then the first available screen if needed.
    static func targetScreen(
        forFocusedWindowFrame frame: CGRect?,
        permissionState: AccessibilityPermissionState
    ) -> NSScreen? {
        primaryScreen()
    }

    static func primaryScreen() -> NSScreen? {
        let screens = NSScreen.screens
        if let index = ScreenMatcher.indexOfPrimaryScreen(in: screens.map(\.frame)) {
            return screens[index]
        }
        return NSScreen.main ?? screens.first
    }

    static func screenContainingWindowFrame(_ frame: CGRect) -> NSScreen? {
        let screens = NSScreen.screens
        let index = ScreenMatcher.indexOfScreenContaining(frame, in: screens.map(\.frame))
        return index.map { screens[$0] }
    }

    static func windowFrame(_ frame: CGRect?, belongsTo screen: NSScreen) -> Bool {
        guard let frame, let containingScreen = screenContainingWindowFrame(frame) else {
            return false
        }
        return containingScreen === screen
    }
}

import Cocoa
import ApplicationServices

@MainActor
struct AXWindowResizer {
    struct ResizableWindow {
        let window: AXUIElement
        let frame: CGRect
        let processIdentifier: pid_t
    }

    static func focusedWindow() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        var focusedAppValue: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(
                system,
                kAXFocusedApplicationAttribute as CFString,
                &focusedAppValue
            ) == .success,
            let appValue = focusedAppValue
        else {
            return nil
        }
        let appElement = appValue as! AXUIElement

        var focusedWindowValue: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(
                appElement,
                kAXFocusedWindowAttribute as CFString,
                &focusedWindowValue
            ) == .success,
            let windowValue = focusedWindowValue
        else {
            return nil
        }
        return (windowValue as! AXUIElement)
    }

    static func resizableStandardWindows(
        excludingProcessIdentifier excludedPID: pid_t = ProcessInfo.processInfo.processIdentifier
    ) -> [ResizableWindow] {
        NSWorkspace.shared.runningApplications.flatMap { app -> [ResizableWindow] in
            guard app.processIdentifier != excludedPID else { return [] }
            guard !app.isHidden, app.activationPolicy == .regular else { return [] }

            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            var windowsValue: CFTypeRef?
            guard
                AXUIElementCopyAttributeValue(
                    appElement,
                    kAXWindowsAttribute as CFString,
                    &windowsValue
                ) == .success,
                let windows = windowsValue as? [AXUIElement]
            else {
                return []
            }

            let screenFrames = NSScreen.screens.map(\.frame)
            return windows.compactMap { window in
                guard isWindow(window) else { return nil }
                guard isWindowResizable(window) else { return nil }
                guard let frame = readWindowFrame(window) else { return nil }
                guard !shouldSkipWindow(
                    isMinimized: isMinimized(window),
                    frame: frame,
                    screenFrames: screenFrames
                ) else {
                    return nil
                }
                return ResizableWindow(
                    window: window,
                    frame: frame,
                    processIdentifier: app.processIdentifier
                )
            }
        }
    }

    static func readWindowFrame(_ window: AXUIElement) -> CGRect? {
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(
                window,
                kAXPositionAttribute as CFString,
                &positionValue
            ) == .success,
            AXUIElementCopyAttributeValue(
                window,
                kAXSizeAttribute as CFString,
                &sizeValue
            ) == .success,
            let positionValue,
            let sizeValue
        else {
            return nil
        }

        let positionAX = positionValue as! AXValue
        let sizeAX = sizeValue as! AXValue
        var axPosition = CGPoint.zero
        var axSize = CGSize.zero

        guard
            AXValueGetValue(positionAX, .cgPoint, &axPosition),
            AXValueGetValue(sizeAX, .cgSize, &axSize)
        else {
            return nil
        }

        return appKitFrame(axPosition: axPosition, axSize: axSize)
    }

    static func isWindowResizable(_ window: AXUIElement) -> Bool {
        return isAttributeSettable(window, kAXPositionAttribute as CFString)
            && isAttributeSettable(window, kAXSizeAttribute as CFString)
    }

    @discardableResult
    static func setWindowFrame(_ window: AXUIElement, to appKitFrame: CGRect) -> Bool {
        var axPosition = self.axPosition(for: appKitFrame)
        var axSize = CGSize(width: appKitFrame.width, height: appKitFrame.height)

        guard
            let positionValue = AXValueCreate(.cgPoint, &axPosition),
            let sizeValue = AXValueCreate(.cgSize, &axSize)
        else {
            return false
        }

        let sizeStatus = AXUIElementSetAttributeValue(
            window,
            kAXSizeAttribute as CFString,
            sizeValue
        )
        let positionStatus = AXUIElementSetAttributeValue(
            window,
            kAXPositionAttribute as CFString,
            positionValue
        )

        return sizeStatus == .success && positionStatus == .success
    }

    static func axPosition(for appKitFrame: CGRect) -> CGPoint {
        axPosition(for: appKitFrame, primaryScreenHeight: primaryScreenHeight())
    }

    static func appKitFrame(axPosition: CGPoint, axSize: CGSize) -> CGRect {
        appKitFrame(
            axPosition: axPosition,
            axSize: axSize,
            primaryScreenHeight: primaryScreenHeight()
        )
    }

    nonisolated static func axPosition(
        for appKitFrame: CGRect,
        primaryScreenHeight: CGFloat
    ) -> CGPoint {
        CGPoint(
            x: appKitFrame.minX,
            y: primaryScreenHeight - appKitFrame.maxY
        )
    }

    nonisolated static func appKitFrame(
        axPosition: CGPoint,
        axSize: CGSize,
        primaryScreenHeight: CGFloat
    ) -> CGRect {
        CGRect(
            x: axPosition.x,
            y: primaryScreenHeight - axPosition.y - axSize.height,
            width: axSize.width,
            height: axSize.height
        )
    }

    nonisolated static func shouldSkipWindow(
        isMinimized: Bool,
        frame: CGRect,
        screenFrames: [CGRect]
    ) -> Bool {
        guard isMinimized else { return false }
        guard frame.width > 1, frame.height > 1 else { return true }

        // DingTalk reports its visible tiled main window as AXMinimized=true.
        // Treat a "minimized" window as skippable only when its frame is not
        // visibly present on any attached display.
        let visibleIntersection = screenFrames.contains { screenFrame in
            let intersection = frame.intersection(screenFrame)
            return !intersection.isNull && intersection.width > 1 && intersection.height > 1
        }
        return !visibleIntersection
    }

    private static func isAttributeSettable(
        _ element: AXUIElement,
        _ attribute: CFString
    ) -> Bool {
        var settable: DarwinBoolean = false
        let status = AXUIElementIsAttributeSettable(element, attribute, &settable)
        return status == .success && settable.boolValue
    }

    private static func isWindow(_ window: AXUIElement) -> Bool {
        // Some apps expose tiled main windows without AXStandardWindow subrole.
        // Geometry policy still decides whether a readable/resizable window is safe to adjust.
        attributeString(window, kAXRoleAttribute as CFString) == "AXWindow"
    }

    private static func isMinimized(_ window: AXUIElement) -> Bool {
        attributeBool(window, kAXMinimizedAttribute as CFString) == true
    }

    private static func attributeString(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
            let value
        else {
            return nil
        }
        return value as? String
    }

    private static func attributeBool(_ element: AXUIElement, _ attribute: CFString) -> Bool? {
        var value: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(element, attribute, &value) == .success,
            let value
        else {
            return nil
        }
        return value as? Bool
    }

    private static func primaryScreenHeight() -> CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }
}

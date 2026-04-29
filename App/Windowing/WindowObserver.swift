import Cocoa
import ApplicationServices

enum AccessibilityPermissionState: Equatable {
    case granted
    case denied
}

@MainActor
final class WindowObserver {
    private var timer: Timer?
    private var lastFocusedWindowFrame: CGRect?
    var onFocusedWindowFrameChange: ((CGRect?) -> Void)?

    var permissionState: AccessibilityPermissionState {
        let options = ["AXTrustedCheckOptionPrompt": false]
        let trusted = AXIsProcessTrustedWithOptions(options as CFDictionary)
        return trusted ? .granted : .denied
    }

    func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
    }

    func start(interval: TimeInterval = 0.4) {
        guard permissionState == .granted else {
            onFocusedWindowFrameChange?(nil)
            return
        }

        stop()

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.pollFocusedWindowFrame()
            }
        }
        timer?.tolerance = 0.1
        timer?.fire()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func pollFocusedWindowFrame() {
        let system = AXUIElementCreateSystemWide()
        var focusedApp: CFTypeRef?
        var focusedWindow: CFTypeRef?
        var positionValue: CFTypeRef?
        var sizeValue: CFTypeRef?

        guard
            AXUIElementCopyAttributeValue(system, kAXFocusedApplicationAttribute as CFString, &focusedApp) == .success,
            let appElement = focusedApp
        else {
            notifyIfChanged(nil)
            return
        }

        guard
            AXUIElementCopyAttributeValue(appElement as! AXUIElement, kAXFocusedWindowAttribute as CFString, &focusedWindow) == .success,
            let windowElement = focusedWindow
        else {
            notifyIfChanged(nil)
            return
        }

        guard
            AXUIElementCopyAttributeValue(windowElement as! AXUIElement, kAXPositionAttribute as CFString, &positionValue) == .success,
            AXUIElementCopyAttributeValue(windowElement as! AXUIElement, kAXSizeAttribute as CFString, &sizeValue) == .success,
            let positionValue,
            let sizeValue
        else {
            notifyIfChanged(nil)
            return
        }

        let positionAX = positionValue as! AXValue
        let sizeAX = sizeValue as! AXValue
        var position = CGPoint.zero
        var size = CGSize.zero

        guard
            AXValueGetValue(positionAX, .cgPoint, &position),
            AXValueGetValue(sizeAX, .cgSize, &size)
        else {
            notifyIfChanged(nil)
            return
        }

        notifyIfChanged(Self.normalizedCocoaFrame(
            axPosition: position,
            size: size,
            screenFrames: NSScreen.screens.map(\.frame)
        ))
    }

    nonisolated static func normalizedCocoaFrame(
        axPosition position: CGPoint,
        size: CGSize,
        screenFrames: [CGRect]
    ) -> CGRect {
        let screens = screenFrames.isEmpty
            ? [CGRect(origin: .zero, size: .zero)]
            : screenFrames

        for screen in screens {
            let frame = cocoaFrame(axPosition: position, size: size, screenFrame: screen)
            if frame.intersects(screen) || screen.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                return frame
            }
        }

        return cocoaFrame(axPosition: position, size: size, screenFrame: screens[0])
    }

    private nonisolated static func cocoaFrame(
        axPosition position: CGPoint,
        size: CGSize,
        screenFrame: CGRect
    ) -> CGRect {
        CGRect(
            x: position.x,
            y: screenFrame.maxY - position.y - size.height,
            width: size.width,
            height: size.height
        )
    }

    private func notifyIfChanged(_ frame: CGRect?) {
        if lastFocusedWindowFrame != frame {
            lastFocusedWindowFrame = frame
            onFocusedWindowFrameChange?(frame)
        }
    }
}

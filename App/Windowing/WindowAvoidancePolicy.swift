import CoreGraphics

enum AvoidanceTileSide {
    case left
    case right
}

enum WindowAvoidancePolicy {
    // macOS AX frames can drift from NSScreen.visibleFrame by the menu bar,
    // titlebar, or third-party window chrome. Keep this wide enough to catch
    // real system-tiled windows without snapping arbitrary small windows.
    static let defaultDetectionTolerance: CGFloat = 24
    static let minimumCorrectionOverlap: CGFloat = 12

    static func availableFrameAvoidingBottomBar(
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat
    ) -> CGRect {
        let clampedHeight = max(min(bottomBarHeight, visibleFrame.height), 0)
        return CGRect(
            x: visibleFrame.minX,
            y: visibleFrame.minY + clampedHeight,
            width: visibleFrame.width,
            height: visibleFrame.height - clampedHeight
        )
    }

    static func reservedBottomArea(
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat
    ) -> CGRect {
        let clampedHeight = max(min(bottomBarHeight, visibleFrame.height), 0)
        return CGRect(
            x: visibleFrame.minX,
            y: visibleFrame.minY,
            width: visibleFrame.width,
            height: clampedHeight
        )
    }

    static func tileRect(
        side: AvoidanceTileSide,
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat,
        gap: CGFloat = 0
    ) -> CGRect {
        let work = availableFrameAvoidingBottomBar(
            visibleFrame: visibleFrame,
            bottomBarHeight: bottomBarHeight
        )
        let halfWidth = max((work.width - gap) / 2, 0)

        switch side {
        case .left:
            return CGRect(
                x: work.minX,
                y: work.minY,
                width: halfWidth,
                height: work.height
            )
        case .right:
            return CGRect(
                x: work.minX + halfWidth + gap,
                y: work.minY,
                width: halfWidth,
                height: work.height
            )
        }
    }

    static func maximizedRect(
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat
    ) -> CGRect {
        availableFrameAvoidingBottomBar(
            visibleFrame: visibleFrame,
            bottomBarHeight: bottomBarHeight
        )
    }

    static func intersectsReservedBottomArea(
        _ frame: CGRect,
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat,
        minimumOverlap: CGFloat = WindowAvoidancePolicy.minimumCorrectionOverlap
    ) -> Bool {
        let reserved = reservedBottomArea(
            visibleFrame: visibleFrame,
            bottomBarHeight: bottomBarHeight
        )
        let intersection = frame.intersection(reserved)
        guard !intersection.isNull else { return false }
        return intersection.height >= minimumOverlap
    }

    static func looksLikeLeftOrRightTile(
        _ frame: CGRect,
        visibleFrame: CGRect,
        tolerance: CGFloat = WindowAvoidancePolicy.defaultDetectionTolerance
    ) -> AvoidanceTileSide? {
        let touchesBottom = abs(frame.minY - visibleFrame.minY) <= tolerance
        let nearFullHeight = abs(frame.height - visibleFrame.height) <= tolerance
        let nearHalfWidth = abs(frame.width - visibleFrame.width / 2) <= tolerance
        guard touchesBottom, nearFullHeight, nearHalfWidth else { return nil }

        let leftAligned = abs(frame.minX - visibleFrame.minX) <= tolerance
        if leftAligned { return .left }

        let rightAligned = abs(frame.maxX - visibleFrame.maxX) <= tolerance
        if rightAligned { return .right }

        return nil
    }

    static func looksLikeMaximized(
        _ frame: CGRect,
        visibleFrame: CGRect,
        tolerance: CGFloat = WindowAvoidancePolicy.defaultDetectionTolerance
    ) -> Bool {
        let leftAligned = abs(frame.minX - visibleFrame.minX) <= tolerance
        let bottomAligned = abs(frame.minY - visibleFrame.minY) <= tolerance
        let nearFullWidth = abs(frame.width - visibleFrame.width) <= tolerance
        let nearFullHeight = abs(frame.height - visibleFrame.height) <= tolerance
        return leftAligned && bottomAligned && nearFullWidth && nearFullHeight
    }

    static func correctionTarget(
        for frame: CGRect,
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat,
        tolerance: CGFloat = WindowAvoidancePolicy.defaultDetectionTolerance
    ) -> CGRect? {
        guard intersectsReservedBottomArea(
            frame,
            visibleFrame: visibleFrame,
            bottomBarHeight: bottomBarHeight
        ) else {
            return retargetAlreadyAvoidedWindow(
                frame,
                visibleFrame: visibleFrame,
                bottomBarHeight: bottomBarHeight,
                tolerance: tolerance
            )
        }

        if looksLikeMaximized(frame, visibleFrame: visibleFrame, tolerance: tolerance) {
            return maximizedRect(
                visibleFrame: visibleFrame,
                bottomBarHeight: bottomBarHeight
            )
        }

        if let side = looksLikeLeftOrRightTile(
            frame,
            visibleFrame: visibleFrame,
            tolerance: tolerance
        ) {
            return tileRect(
                side: side,
                visibleFrame: visibleFrame,
                bottomBarHeight: bottomBarHeight
            )
        }

        return nil
    }

    private static func retargetAlreadyAvoidedWindow(
        _ frame: CGRect,
        visibleFrame: CGRect,
        bottomBarHeight: CGFloat,
        tolerance: CGFloat
    ) -> CGRect? {
        let desiredMinY = visibleFrame.minY + bottomBarHeight
        let currentGap = frame.minY - visibleFrame.minY
        let topAligned = abs(frame.maxY - visibleFrame.maxY) <= tolerance
        let gapNearDesired = currentGap >= 0 && abs(frame.minY - desiredMinY) <= tolerance

        guard topAligned, gapNearDesired else { return nil }

        let leftAligned = abs(frame.minX - visibleFrame.minX) <= tolerance
        let rightAligned = abs(frame.maxX - visibleFrame.maxX) <= tolerance
        let nearFullWidth = abs(frame.width - visibleFrame.width) <= tolerance
        let nearHalfWidth = abs(frame.width - visibleFrame.width / 2) <= tolerance

        if leftAligned && nearFullWidth {
            return maximizedRect(
                visibleFrame: visibleFrame,
                bottomBarHeight: bottomBarHeight
            )
        }

        if nearHalfWidth {
            if leftAligned {
                return tileRect(
                    side: .left,
                    visibleFrame: visibleFrame,
                    bottomBarHeight: bottomBarHeight
                )
            }

            if rightAligned {
                return tileRect(
                    side: .right,
                    visibleFrame: visibleFrame,
                    bottomBarHeight: bottomBarHeight
                )
            }
        }

        return nil
    }

    static func framesEffectivelyEqual(
        _ lhs: CGRect,
        _ rhs: CGRect,
        tolerance: CGFloat = 1
    ) -> Bool {
        abs(lhs.minX - rhs.minX) <= tolerance
            && abs(lhs.minY - rhs.minY) <= tolerance
            && abs(lhs.width - rhs.width) <= tolerance
            && abs(lhs.height - rhs.height) <= tolerance
    }
}

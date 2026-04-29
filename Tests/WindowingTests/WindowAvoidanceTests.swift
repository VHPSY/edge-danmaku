import Testing
import CoreGraphics
@testable import EdgeDanmakuApp

// MARK: - Pure layout helpers

struct WindowAvoidancePolicyLayoutTests {
    @Test
    func availableFrameTrimsBottomBarHeight() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let work = WindowAvoidancePolicy.availableFrameAvoidingBottomBar(
            visibleFrame: visible,
            bottomBarHeight: 100
        )

        #expect(work.minX == 0)
        #expect(work.minY == 100)
        #expect(work.width == 1440)
        #expect(work.height == 800)
    }

    @Test
    func availableFrameWithDockedLeftEdgeRespectsVisibleOrigin() {
        let visible = CGRect(x: 80, y: 0, width: 1360, height: 880)
        let work = WindowAvoidancePolicy.availableFrameAvoidingBottomBar(
            visibleFrame: visible,
            bottomBarHeight: 96
        )

        #expect(work.minX == 80)
        #expect(work.minY == 96)
        #expect(work.width == 1360)
        #expect(work.height == 784)
    }

    @Test
    func availableFrameClampsBottomBarToZeroIfNegative() {
        let visible = CGRect(x: 0, y: 0, width: 800, height: 600)
        let work = WindowAvoidancePolicy.availableFrameAvoidingBottomBar(
            visibleFrame: visible,
            bottomBarHeight: -10
        )

        #expect(work == visible)
    }

    @Test
    func availableFrameClampsBottomBarToVisibleHeight() {
        let visible = CGRect(x: 0, y: 0, width: 800, height: 600)
        let work = WindowAvoidancePolicy.availableFrameAvoidingBottomBar(
            visibleFrame: visible,
            bottomBarHeight: 9999
        )

        #expect(work.minY == 600)
        #expect(work.height == 0)
    }

    @Test
    func reservedBottomAreaPinsToVisibleBottom() {
        let visible = CGRect(x: 100, y: 50, width: 1200, height: 800)
        let reserved = WindowAvoidancePolicy.reservedBottomArea(
            visibleFrame: visible,
            bottomBarHeight: 100
        )

        #expect(reserved.minX == 100)
        #expect(reserved.minY == 50)
        #expect(reserved.width == 1200)
        #expect(reserved.height == 100)
    }

    @Test
    func leftTileTakesLeftHalfOfWorkArea() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let leftRect = WindowAvoidancePolicy.tileRect(
            side: .left,
            visibleFrame: visible,
            bottomBarHeight: 100
        )

        #expect(leftRect.minX == 0)
        #expect(leftRect.minY == 100)
        #expect(leftRect.width == 720)
        #expect(leftRect.height == 800)
    }

    @Test
    func rightTileTakesRightHalfOfWorkArea() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let rightRect = WindowAvoidancePolicy.tileRect(
            side: .right,
            visibleFrame: visible,
            bottomBarHeight: 100
        )

        #expect(rightRect.minX == 720)
        #expect(rightRect.minY == 100)
        #expect(rightRect.width == 720)
        #expect(rightRect.height == 800)
    }

    @Test
    func tileRectsHonorGapBetweenHalves() {
        let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let leftRect = WindowAvoidancePolicy.tileRect(
            side: .left,
            visibleFrame: visible,
            bottomBarHeight: 100,
            gap: 16
        )
        let rightRect = WindowAvoidancePolicy.tileRect(
            side: .right,
            visibleFrame: visible,
            bottomBarHeight: 100,
            gap: 16
        )

        let expectedHalfWidth: CGFloat = 712
        let expectedGap: CGFloat = 16

        #expect(leftRect.width == expectedHalfWidth)
        #expect(rightRect.minX == expectedHalfWidth + expectedGap)
        #expect(rightRect.width == expectedHalfWidth)
    }

    @Test
    func maximizedRectMatchesAvailableArea() {
        let visible = CGRect(x: 50, y: 25, width: 1200, height: 800)
        let maxRect = WindowAvoidancePolicy.maximizedRect(
            visibleFrame: visible,
            bottomBarHeight: 80
        )
        let available = WindowAvoidancePolicy.availableFrameAvoidingBottomBar(
            visibleFrame: visible,
            bottomBarHeight: 80
        )

        #expect(maxRect == available)
    }
}

// MARK: - Detection and correction targets

struct WindowAvoidancePolicyDetectionTests {
    private let visible = CGRect(x: 0, y: 0, width: 1440, height: 900)
    private let barHeight: CGFloat = 100

    @Test
    func intersectsReservedBottomAreaWhenWindowOverlapsBottomStrip() {
        let frame = CGRect(x: 100, y: 0, width: 800, height: 200)

        #expect(
            WindowAvoidancePolicy.intersectsReservedBottomArea(
                frame,
                visibleFrame: visible,
                bottomBarHeight: barHeight
            )
        )
    }

    @Test
    func doesNotIntersectReservedBottomAreaWhenWindowSitsAboveBar() {
        let frame = CGRect(x: 100, y: 110, width: 800, height: 400)

        #expect(
            !WindowAvoidancePolicy.intersectsReservedBottomArea(
                frame,
                visibleFrame: visible,
                bottomBarHeight: barHeight
            )
        )
    }

    @Test
    func doesNotIntersectWhenOverlapIsBelowMinimum() {
        // Window dips into the reserved area by only 4 points.
        let frame = CGRect(x: 100, y: 96, width: 800, height: 400)

        #expect(
            !WindowAvoidancePolicy.intersectsReservedBottomArea(
                frame,
                visibleFrame: visible,
                bottomBarHeight: barHeight,
                minimumOverlap: 12
            )
        )
    }

    @Test
    func detectsLeftHalfTile() {
        let frame = CGRect(x: 0, y: 0, width: 720, height: 900)

        #expect(
            WindowAvoidancePolicy.looksLikeLeftOrRightTile(
                frame,
                visibleFrame: visible
            ) == .left
        )
    }

    @Test
    func detectsRightHalfTile() {
        let frame = CGRect(x: 720, y: 0, width: 720, height: 900)

        #expect(
            WindowAvoidancePolicy.looksLikeLeftOrRightTile(
                frame,
                visibleFrame: visible
            ) == .right
        )
    }

    @Test
    func detectsSystemTileWithWindowChromeDrift() {
        let dockedVisible = CGRect(x: 51, y: 0, width: 2509, height: 1415)
        let frame = CGRect(x: 58, y: 8, width: 1242, height: 1399)

        #expect(
            WindowAvoidancePolicy.looksLikeLeftOrRightTile(
                frame,
                visibleFrame: dockedVisible
            ) == .left
        )
    }

    @Test
    func correctionTargetMovesChromeDriftedTileAboveSafeRibbonArea() {
        let dockedVisible = CGRect(x: 51, y: 0, width: 2509, height: 1415)
        let frame = CGRect(x: 58, y: 8, width: 1242, height: 1399)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: dockedVisible,
            bottomBarHeight: RibbonPolicy.avoidanceHeight()
        )

        #expect(target == CGRect(x: 51, y: 52, width: 1254.5, height: 1363))
    }

    @Test
    func correctionTargetMovesSafariRightTileWithChromeDriftAboveSafeRibbonArea() {
        let dockedVisible = CGRect(x: 51, y: 0, width: 2509, height: 1415)
        let frame = CGRect(x: 1304, y: 16, width: 1244, height: 1399)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: dockedVisible,
            bottomBarHeight: RibbonPolicy.avoidanceHeight()
        )

        #expect(target == CGRect(x: 1305.5, y: 52, width: 1254.5, height: 1363))
    }

    @Test
    func correctionTargetDoesNotRetargetPreviouslyAvoidedRightTileWithLargeGap() {
        let dockedVisible = CGRect(x: 51, y: 0, width: 2509, height: 1415)
        let frame = CGRect(x: 1305.5, y: 120, width: 1254.5, height: 1295)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: dockedVisible,
            bottomBarHeight: RibbonPolicy.avoidanceHeight()
        )

        #expect(target == nil)
    }

    @Test
    func correctionTargetDoesNotRetargetTopAlignedManualWindowWithLargeGap() {
        let dockedVisible = CGRect(x: 51, y: 0, width: 2509, height: 1415)
        let frame = CGRect(x: 51, y: 300, width: 1254.5, height: 1115)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: dockedVisible,
            bottomBarHeight: RibbonPolicy.avoidanceHeight()
        )

        #expect(target == nil)
    }

    @Test
    func correctionTargetMovesSecondaryDisplayMaximizedWindowAboveRibbon() {
        let secondaryVisible = CGRect(x: 544, y: -1122, width: 1522, height: 1122)
        let frame = CGRect(x: 544, y: -1122, width: 1522, height: 1122)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: secondaryVisible,
            bottomBarHeight: RibbonPolicy.avoidanceHeight()
        )

        #expect(target == CGRect(x: 544, y: -1070, width: 1522, height: 1070))
    }

    @Test
    func ignoresNonTileWindowEvenWhenBottomTouches() {
        // Touches bottom but is much smaller than half-screen (e.g. a calculator).
        let frame = CGRect(x: 200, y: 0, width: 320, height: 480)

        #expect(
            WindowAvoidancePolicy.looksLikeLeftOrRightTile(
                frame,
                visibleFrame: visible
            ) == nil
        )
    }

    @Test
    func detectsMaximizedWindow() {
        let frame = CGRect(x: 0, y: 0, width: 1440, height: 900)

        #expect(
            WindowAvoidancePolicy.looksLikeMaximized(
                frame,
                visibleFrame: visible
            )
        )
    }

    @Test
    func doesNotMisclassifyTileAsMaximized() {
        let frame = CGRect(x: 0, y: 0, width: 720, height: 900)

        #expect(
            !WindowAvoidancePolicy.looksLikeMaximized(
                frame,
                visibleFrame: visible
            )
        )
    }

    @Test
    func correctionTargetReturnsNilWhenWindowDoesNotOverlapReservedArea() {
        let frame = CGRect(x: 100, y: 200, width: 800, height: 400)

        #expect(
            WindowAvoidancePolicy.correctionTarget(
                for: frame,
                visibleFrame: visible,
                bottomBarHeight: barHeight
            ) == nil
        )
    }

    @Test
    func correctionTargetMovesLeftHalfTileAboveRibbon() {
        let frame = CGRect(x: 0, y: 0, width: 720, height: 900)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: visible,
            bottomBarHeight: barHeight
        )

        #expect(target == CGRect(x: 0, y: 100, width: 720, height: 800))
    }

    @Test
    func correctionTargetMovesRightHalfTileAboveRibbon() {
        let frame = CGRect(x: 720, y: 0, width: 720, height: 900)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: visible,
            bottomBarHeight: barHeight
        )

        #expect(target == CGRect(x: 720, y: 100, width: 720, height: 800))
    }

    @Test
    func correctionTargetMovesMaximizedAboveRibbon() {
        let frame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: visible,
            bottomBarHeight: barHeight
        )

        #expect(target == CGRect(x: 0, y: 100, width: 1440, height: 800))
    }

    @Test
    func correctionTargetIgnoresArbitraryDraggedWindowCrossingRibbon() {
        // A user is dragging a regular window that happens to clip the ribbon. We
        // intentionally do not snap arbitrary windows; only system tile/maximize.
        let frame = CGRect(x: 200, y: 30, width: 600, height: 500)
        let target = WindowAvoidancePolicy.correctionTarget(
            for: frame,
            visibleFrame: visible,
            bottomBarHeight: barHeight
        )

        #expect(target == nil)
    }
}

// MARK: - AX coordinate conversion (pure helpers)

struct AXCoordinateConversionTests {
    @Test
    func axPositionFromAppKitTopLeftMaps() {
        let appKit = CGRect(x: 100, y: 200, width: 400, height: 300)
        let primaryHeight: CGFloat = 1080

        let axPos = AXWindowResizer.axPosition(
            for: appKit,
            primaryScreenHeight: primaryHeight
        )

        // AppKit maxY = 500 (200 + 300).
        // AX y of top-left = 1080 - 500 = 580.
        #expect(axPos == CGPoint(x: 100, y: 580))
    }

    @Test
    func appKitFrameRoundTripsThroughAXConversion() {
        let appKit = CGRect(x: 256, y: 480, width: 1024, height: 600)
        let primaryHeight: CGFloat = 1440

        let axPos = AXWindowResizer.axPosition(
            for: appKit,
            primaryScreenHeight: primaryHeight
        )
        let roundTrip = AXWindowResizer.appKitFrame(
            axPosition: axPos,
            axSize: appKit.size,
            primaryScreenHeight: primaryHeight
        )

        #expect(roundTrip == appKit)
    }

    @Test
    func appKitFrameForWindowOnSecondaryDisplayAboveCanProduceNegativeAXY() {
        // Primary at AppKit (0..1080); secondary above at AppKit (1080..2160).
        // A window centered on the secondary display should map to negative AX y.
        let appKit = CGRect(x: 0, y: 1500, width: 800, height: 400)
        let primaryHeight: CGFloat = 1080

        let axPos = AXWindowResizer.axPosition(
            for: appKit,
            primaryScreenHeight: primaryHeight
        )

        // Top of window in AppKit = 1900; AX y (top) = 1080 - 1900 = -820.
        #expect(axPos == CGPoint(x: 0, y: -820))
    }

    @Test
    func visibleOnScreenWindowIsNotSkippedWhenAppReportsMinimized() {
        let frame = CGRect(x: 1305, y: 102, width: 1254, height: 1313)
        let screen = CGRect(x: 48, y: 0, width: 2512, height: 1440)

        let shouldSkip = AXWindowResizer.shouldSkipWindow(
            isMinimized: true,
            frame: frame,
            screenFrames: [screen]
        )

        #expect(shouldSkip == false)
    }

    @Test
    func offscreenMinimizedWindowIsSkipped() {
        let frame = CGRect(x: -4000, y: -4000, width: 1254, height: 1313)
        let screen = CGRect(x: 48, y: 0, width: 2512, height: 1440)

        let shouldSkip = AXWindowResizer.shouldSkipWindow(
            isMinimized: true,
            frame: frame,
            screenFrames: [screen]
        )

        #expect(shouldSkip)
    }
}

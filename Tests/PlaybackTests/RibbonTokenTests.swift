import Testing
import AppKit
@testable import EdgeDanmakuApp

@MainActor
struct RibbonTokenTests {

    // MARK: - Compact radii are smaller than default radii

    @Test
    func ribbonPanelRadiusIsSmallerThanDefault() {
        #expect(ThemeTokens.Radius.Ribbon.panel < ThemeTokens.Radius.panel)
    }

    @Test
    func ribbonSurfaceRadiusIsSmallerThanDefault() {
        #expect(ThemeTokens.Radius.Ribbon.surface < ThemeTokens.Radius.surface)
    }

    @Test
    func ribbonControlStripRadiusIsSmallerThanDefault() {
        #expect(ThemeTokens.Radius.Ribbon.controlStrip < ThemeTokens.Radius.controlStrip)
    }

    @Test
    func ribbonIntakeBadgeRadiusIsSmallerThanDefault() {
        #expect(ThemeTokens.Radius.Ribbon.intakeBadge < ThemeTokens.Radius.intakeBadge)
    }

    @Test
    func ribbonButtonRadiusIsSmallerThanDefault() {
        #expect(ThemeTokens.Radius.Ribbon.button < ThemeTokens.Radius.button)
    }

    // MARK: - Compact layout values are smaller than default

    @Test
    func ribbonOuterInsetIsSmallerThanDefault() {
        #expect(ThemeTokens.Layout.Ribbon.outerInset < ThemeTokens.Layout.outerInset)
    }

    @Test
    func ribbonInnerInsetIsSmallerThanDefault() {
        #expect(ThemeTokens.Layout.Ribbon.innerInset < ThemeTokens.Layout.innerInset)
    }

    @Test
    func ribbonControlStripHeightIsSmallerThanDefault() {
        #expect(ThemeTokens.Layout.Ribbon.controlStripHeight < ThemeTokens.Layout.controlStripHeight)
    }

    // MARK: - Palette colors are valid

    private func assertColorHasAlpha(_ color: NSColor) {
        let rgb = color.usingColorSpace(.deviceRGB)
        #expect(rgb != nil)
        #expect(rgb!.alphaComponent > 0)
    }

    @Test
    func panelFillColorIsValid() {
        assertColorHasAlpha(ThemeTokens.Palette.panelFill)
    }

    @Test
    func accentColorIsValid() {
        assertColorHasAlpha(ThemeTokens.Palette.accent)
    }

    @Test
    func buttonFillColorIsValid() {
        assertColorHasAlpha(ThemeTokens.Palette.buttonFill)
    }

    @Test
    func buttonFillDisabledColorIsValid() {
        assertColorHasAlpha(ThemeTokens.Palette.buttonFillDisabled)
    }

    @Test
    func primaryTextColorIsValid() {
        assertColorHasAlpha(ThemeTokens.Palette.primaryText)
    }

    // MARK: - Typography sizes are non-zero

    @Test
    func ribbonTypographySizesArePositive() {
        #expect(ThemeTokens.Typography.Ribbon.controlTitle.pointSize > 0)
        #expect(ThemeTokens.Typography.Ribbon.controlDetail.pointSize > 0)
        #expect(ThemeTokens.Typography.Ribbon.intakeBadgeTitle.pointSize > 0)
        #expect(ThemeTokens.Typography.Ribbon.intakeBadgeDetail.pointSize > 0)
        #expect(ThemeTokens.Typography.Ribbon.progressLabel.pointSize > 0)
        #expect(ThemeTokens.Typography.Ribbon.danmaku.pointSize > 0)
    }

    @Test
    func comfortableTypographyIsLargerThanCompact() {
        #expect(ThemeTokens.Typography.Ribbon.Comfortable.controlTitle.pointSize >= ThemeTokens.Typography.Ribbon.controlTitle.pointSize)
        #expect(ThemeTokens.Typography.Ribbon.Comfortable.intakeBadgeTitle.pointSize >= ThemeTokens.Typography.Ribbon.intakeBadgeTitle.pointSize)
    }
}

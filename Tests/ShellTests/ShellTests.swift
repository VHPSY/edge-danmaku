import Testing
import Cocoa
import Carbon
@testable import EdgeDanmakuApp

@MainActor
@Suite(.serialized)
struct ShellTests {

    // MARK: - Persistence

    @Test
    func shortcutSettingsRoundTrip() {
        let originalToggleKey = AppSettings.toggleRibbonKeyCode
        let originalToggleMod = AppSettings.toggleRibbonModifiers
        let originalReplayKey = AppSettings.replayKeyCode
        let originalReplayMod = AppSettings.replayModifiers

        AppSettings.toggleRibbonKeyCode = kVK_ANSI_X
        AppSettings.toggleRibbonModifiers = Int(cmdKey | optionKey)
        AppSettings.replayKeyCode = kVK_ANSI_Y
        AppSettings.replayModifiers = Int(controlKey | optionKey)

        #expect(AppSettings.toggleRibbonKeyCode == kVK_ANSI_X)
        #expect(AppSettings.toggleRibbonModifiers == Int(cmdKey | optionKey))
        #expect(AppSettings.replayKeyCode == kVK_ANSI_Y)
        #expect(AppSettings.replayModifiers == Int(controlKey | optionKey))

        AppSettings.toggleRibbonKeyCode = originalToggleKey
        AppSettings.toggleRibbonModifiers = originalToggleMod
        AppSettings.replayKeyCode = originalReplayKey
        AppSettings.replayModifiers = originalReplayMod
    }

    @Test
    func defaultShortcutsAfterReset() {
        let originalToggleKey = AppSettings.toggleRibbonKeyCode
        let originalToggleMod = AppSettings.toggleRibbonModifiers
        let originalReplayKey = AppSettings.replayKeyCode
        let originalReplayMod = AppSettings.replayModifiers
        let originalHeight = AppSettings.preferredRibbonHeight
        let originalRate = AppSettings.playbackRate

        AppSettings.toggleRibbonKeyCode = kVK_ANSI_Z
        AppSettings.toggleRibbonModifiers = Int(controlKey | shiftKey)
        AppSettings.replayKeyCode = kVK_ANSI_1
        AppSettings.replayModifiers = Int(cmdKey | shiftKey)

        AppSettings.resetAll()

        #expect(AppSettings.toggleRibbonKeyCode == AppSettings.defaultToggleRibbonKeyCode)
        #expect(AppSettings.toggleRibbonModifiers == AppSettings.defaultToggleRibbonModifiers)
        #expect(AppSettings.replayKeyCode == AppSettings.defaultReplayKeyCode)
        #expect(AppSettings.replayModifiers == AppSettings.defaultReplayModifiers)

        AppSettings.toggleRibbonKeyCode = originalToggleKey
        AppSettings.toggleRibbonModifiers = originalToggleMod
        AppSettings.replayKeyCode = originalReplayKey
        AppSettings.replayModifiers = originalReplayMod
        if let originalHeight {
            AppSettings.preferredRibbonHeight = originalHeight
        }
        AppSettings.playbackRate = originalRate
    }

    // MARK: - Collision handling

    @Test
    func collisionDetectedForIdenticalShortcuts() {
        #expect(ShortcutValidator.wouldCollide(
            firstKeyCode: 14, firstModifiers: 768,
            secondKeyCode: 14, secondModifiers: 768
        ))
    }

    @Test
    func collisionNotDetectedForDifferentKeys() {
        #expect(!ShortcutValidator.wouldCollide(
            firstKeyCode: 14, firstModifiers: 768,
            secondKeyCode: 15, secondModifiers: 768
        ))
    }

    @Test
    func collisionNotDetectedForDifferentModifiers() {
        #expect(!ShortcutValidator.wouldCollide(
            firstKeyCode: 14, firstModifiers: 768,
            secondKeyCode: 14, secondModifiers: 512
        ))
    }

    @Test
    func collisionNotDetectedForBothDifferent() {
        #expect(!ShortcutValidator.wouldCollide(
            firstKeyCode: 14, firstModifiers: 768,
            secondKeyCode: 15, secondModifiers: 512
        ))
    }

    // MARK: - Menu / key-equivalent mapping

    @Test
    func keyEquivalentStringMapsLetters() {
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_E) == "e")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_R) == "r")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_Z) == "z")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_A) == "a")
    }

    @Test
    func keyEquivalentStringMapsNumbers() {
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_0) == "0")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_9) == "9")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_ANSI_5) == "5")
    }

    @Test
    func keyEquivalentStringMapsSpecialKeys() {
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_Space) == " ")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_Return) == "\r")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_Escape) == "\u{1b}")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_Tab) == "\t")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_LeftArrow) == "\u{2190}")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_RightArrow) == "\u{2192}")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_UpArrow) == "\u{2191}")
        #expect(ShortcutFormatter.keyEquivalentString(for: kVK_DownArrow) == "\u{2193}")
    }

    @Test
    func keyEquivalentStringReturnsEmptyForUnknown() {
        #expect(ShortcutFormatter.keyEquivalentString(for: 9999) == "")
        #expect(ShortcutFormatter.keyEquivalentString(for: -1) == "")
    }

    @Test
    func modifierFlagsMapsCommandShift() {
        let flags = ShortcutFormatter.modifierFlags(for: Int(cmdKey | shiftKey))
        #expect(flags.contains(.command))
        #expect(flags.contains(.shift))
        #expect(!flags.contains(.option))
        #expect(!flags.contains(.control))
    }

    @Test
    func modifierFlagsMapsControlOption() {
        let flags = ShortcutFormatter.modifierFlags(for: Int(controlKey | optionKey))
        #expect(!flags.contains(.command))
        #expect(!flags.contains(.shift))
        #expect(flags.contains(.option))
        #expect(flags.contains(.control))
    }

    @Test
    func modifierFlagsMapsAllModifiers() {
        let flags = ShortcutFormatter.modifierFlags(for: Int(cmdKey | shiftKey | optionKey | controlKey))
        #expect(flags.contains(.command))
        #expect(flags.contains(.shift))
        #expect(flags.contains(.option))
        #expect(flags.contains(.control))
    }

    @Test
    func modifierFlagsReturnsEmptyForZero() {
        let flags = ShortcutFormatter.modifierFlags(for: 0)
        #expect(flags.isEmpty)
    }

    @Test
    func appVersionFallsBackToReleaseVersionWhenBundleKeyMissing() {
        #expect(AppSettings.bundleInfoString("MissingVersionKey", fallback: "0.1.0") == "0.1.0")
        #expect(AppSettings.fallbackAppVersion == "0.1.0")
        #expect(AppSettings.fallbackAppBuild == "1")
    }

    @Test
    func ribbonHeightPresetsExposeHalfHeightDefault() {
        #expect(AppSettings.quickRibbonHeights == [50.0, 64.0, 80.0, 100.0])
        #expect(AppSettings.minimumRibbonHeight == 50.0)
        #expect(AppSettings.maximumRibbonHeight == 100.0)
    }

    @Test
    func ribbonHeightNormalizationSnapsToPresetChoices() {
        #expect(AppSettings.normalizedRibbonHeight(44) == 50.0)
        #expect(AppSettings.normalizedRibbonHeight(50) == 50.0)
        #expect(AppSettings.normalizedRibbonHeight(72) == 64.0)
        #expect(AppSettings.normalizedRibbonHeight(92) == 100.0)
        #expect(AppSettings.normalizedRibbonHeight(120) == 100.0)
    }

    @Test
    func preferredRibbonHeightPersistsAsNearestPreset() {
        let original = AppSettings.preferredRibbonHeight
        defer {
            AppSettings.preferredRibbonHeight = original
        }

        AppSettings.preferredRibbonHeight = 88

        #expect(AppSettings.preferredRibbonHeight == 80.0)
    }
}

// MARK: - Menu command truthfulness

@MainActor
@Suite(.serialized)
struct MenuCommandTruthfulnessTests {
    private func makeMenuController(
        edgePanelController: EdgePanelController = EdgePanelController(),
        accessibilityGranted: Bool = false
    ) -> AppMenuController {
        AppMenuController(
            edgePanelController: edgePanelController,
            installsStatusItem: false,
            accessibilityPermissionProvider: { accessibilityGranted }
        )
    }

    @Test
    func replayMenuItemDisabledWhenNoDocumentLoaded() {
        let menuController = makeMenuController()
        #expect(menuController.replayItem?.isEnabled == false)
    }

    @Test
    func skipMenuItemsDisabledWhenNoDocumentLoaded() {
        let menuController = makeMenuController()
        #expect(menuController.skipBackwardItem?.isEnabled == false)
        #expect(menuController.skipForwardItem?.isEnabled == false)
    }

    @Test
    func replayMenuItemEnabledAfterOpeningDocument() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "One. Two. Three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let controller = EdgePanelController()
        controller.start()
        let menuController = makeMenuController(edgePanelController: controller)

        try controller.openDocument(at: url)
        menuController.refreshMenuState()

        #expect(menuController.replayItem?.isEnabled == true)
    }

    @Test
    func skipMenuItemsEnabledAfterOpeningDocument() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        try "One. Two. Three.".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }

        let controller = EdgePanelController()
        controller.start()
        let menuController = makeMenuController(edgePanelController: controller)

        try controller.openDocument(at: url)
        menuController.refreshMenuState()

        #expect(menuController.skipBackwardItem?.isEnabled == true)
        #expect(menuController.skipForwardItem?.isEnabled == true)
    }

    @Test
    func menuContainsSkipItems() {
        let menuController = makeMenuController()
        let titles = menuController.menu.items.map(\.title)
        #expect(titles.contains("Skip Backward"))
        #expect(titles.contains("Skip Forward"))
    }

    @Test
    func menuExposesActiveWindowItems() {
        let menuController = makeMenuController()
        #expect(menuController.correctActiveWindowItem != nil)
        #expect(menuController.tileActiveWindowLeftItem != nil)
        #expect(menuController.tileActiveWindowRightItem != nil)
        #expect(menuController.maximizeActiveWindowItem != nil)
    }

    @Test
    func menuExposesRibbonHeightChoices() {
        let menuController = makeMenuController()
        let submenu = menuController.menu.items.first { $0.title == "Ribbon Height" }?.submenu
        #expect(submenu != nil)

        let titles = submenu?.items.map(\.title) ?? []
        #expect(titles.contains("Automatic"))
        #expect(titles.contains("50 pt"))
        #expect(titles.contains("64 pt"))
        #expect(titles.contains("80 pt"))
        #expect(titles.contains("100 pt"))
    }

    @Test
    func activeWindowItemsDisabledWithoutAccessibility() {
        let menuController = makeMenuController(accessibilityGranted: false)
        menuController.refreshMenuState()
        #expect(menuController.correctActiveWindowItem?.isEnabled == false)
        #expect(menuController.tileActiveWindowLeftItem?.isEnabled == false)
        #expect(menuController.tileActiveWindowRightItem?.isEnabled == false)
        #expect(menuController.maximizeActiveWindowItem?.isEnabled == false)
    }

    @Test
    func activeWindowSubmenuTitlesArePresent() {
        let menuController = makeMenuController()
        let topLevelTitles = menuController.menu.items.map(\.title)
        #expect(topLevelTitles.contains("Active Window"))

        let submenu = menuController.menu.items.first { $0.title == "Active Window" }?.submenu
        #expect(submenu != nil)
        let submenuTitles = submenu?.items.map(\.title) ?? []
        #expect(submenuTitles.contains("Correct Active Window Now"))
        #expect(submenuTitles.contains("Tile Active Window Left Above Ribbon"))
        #expect(submenuTitles.contains("Tile Active Window Right Above Ribbon"))
        #expect(submenuTitles.contains("Maximize Active Window Above Ribbon"))
    }
}

// MARK: - Window avoidance settings

@MainActor
@Suite(.serialized)
struct WindowAvoidanceSettingsTests {
    @Test
    func automaticWindowAvoidanceDefaultsToFalseAfterReset() {
        let original = AppSettings.automaticWindowAvoidanceEnabled
        AppSettings.automaticWindowAvoidanceEnabled = true
        AppSettings.resetAll()
        #expect(AppSettings.automaticWindowAvoidanceEnabled == AppSettings.defaultAutomaticWindowAvoidanceEnabled)
        #expect(AppSettings.automaticWindowAvoidanceEnabled == false)
        AppSettings.automaticWindowAvoidanceEnabled = original
    }

    @Test
    func automaticWindowAvoidanceRoundTripsTrue() {
        let original = AppSettings.automaticWindowAvoidanceEnabled
        AppSettings.automaticWindowAvoidanceEnabled = true
        #expect(AppSettings.automaticWindowAvoidanceEnabled == true)
        AppSettings.automaticWindowAvoidanceEnabled = original
    }

    @Test
    func automaticWindowAvoidanceRoundTripsFalse() {
        let original = AppSettings.automaticWindowAvoidanceEnabled
        AppSettings.automaticWindowAvoidanceEnabled = false
        #expect(AppSettings.automaticWindowAvoidanceEnabled == false)
        AppSettings.automaticWindowAvoidanceEnabled = original
    }

    @Test
    func togglingAutomaticAvoidanceEmitsNotification() async throws {
        let original = AppSettings.automaticWindowAvoidanceEnabled
        AppSettings.automaticWindowAvoidanceEnabled = false

        let expectation = NotificationExpectation(name: .windowAvoidancePreferenceDidChange)
        AppSettings.automaticWindowAvoidanceEnabled = true
        try await expectation.fulfilled(timeout: 1.0)

        AppSettings.automaticWindowAvoidanceEnabled = original
    }
}

@MainActor
private final class NotificationExpectation {
    private let name: Notification.Name
    private var didFire = false
    private var observer: NSObjectProtocol?

    init(name: Notification.Name) {
        self.name = name
        observer = NotificationCenter.default.addObserver(
            forName: name,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.didFire = true
            }
        }
    }

    func fulfilled(timeout: TimeInterval) async throws {
        defer {
            if let observer {
                NotificationCenter.default.removeObserver(observer)
            }
            observer = nil
        }
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if didFire { return }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        throw NotificationFulfillmentError.timeout(name)
    }
}

private enum NotificationFulfillmentError: Error {
    case timeout(Notification.Name)
}

// MARK: - Bundle metadata

struct InfoPlistTests {
    private var projectRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    @Test
    func infoPlistDeclaresOpenableDocumentTypes() throws {
        let plistURL = projectRoot.appendingPathComponent("Project/Info.plist")
        let data = try Data(contentsOf: plistURL)
        let plist = try #require(PropertyListSerialization.propertyList(
            from: data,
            options: [],
            format: nil
        ) as? [String: Any])
        let documentTypes = try #require(plist["CFBundleDocumentTypes"] as? [[String: Any]])
        let extensions = Set(documentTypes.flatMap { $0["CFBundleTypeExtensions"] as? [String] ?? [] })
        let contentTypes = Set(documentTypes.flatMap { $0["LSItemContentTypes"] as? [String] ?? [] })

        for ext in ["txt", "md", "markdown", "pdf", "rtf", "html", "htm"] {
            #expect(extensions.contains(ext))
        }

        for contentType in ["public.plain-text", "com.adobe.pdf", "public.rtf", "public.html"] {
            #expect(contentTypes.contains(contentType))
        }

        #expect(documentTypes.contains { ($0["LSHandlerRank"] as? String) == "Alternate" })
    }
}

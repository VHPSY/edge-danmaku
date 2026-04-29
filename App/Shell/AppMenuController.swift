import AppKit
import ApplicationServices
import Carbon

@MainActor
final class AppMenuController: NSObject, NSMenuDelegate {
    private let edgePanelController: EdgePanelController
    private let accessibilityPermissionProvider: () -> Bool
    private let statusItem: NSStatusItem?
    private lazy var preferencesWindowController = PreferencesWindowController { [weak self] in
        self?.edgePanelController.requestAccessibilityIfNeeded()
    }

    let menu = NSMenu()
    var toggleRibbonItem: NSMenuItem?
    var replayItem: NSMenuItem?
    private var playbackRateItems: [NSMenuItem] = []
    private var ribbonHeightItems: [NSMenuItem] = []
    private var automaticRibbonHeightItem: NSMenuItem?
    private var reopenItem: NSMenuItem?
    private var recentDocumentsRootItem: NSMenuItem?
    private var recentDocumentsMenu: NSMenu?
    private var recentDocumentItems: [NSMenuItem] = []
    private var clearRecentItem: NSMenuItem?
    var skipBackwardItem: NSMenuItem?
    var skipForwardItem: NSMenuItem?
    var correctActiveWindowItem: NSMenuItem?
    var tileActiveWindowLeftItem: NSMenuItem?
    var tileActiveWindowRightItem: NSMenuItem?
    var maximizeActiveWindowItem: NSMenuItem?
    private var hotkeyObservation: NSObjectProtocol?

    init(
        edgePanelController: EdgePanelController,
        installsStatusItem: Bool = true,
        accessibilityPermissionProvider: (() -> Bool)? = nil
    ) {
        self.edgePanelController = edgePanelController
        self.statusItem = installsStatusItem ? NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength) : nil
        self.accessibilityPermissionProvider = accessibilityPermissionProvider ?? {
            edgePanelController.accessibilityPermissionState == .granted
        }
        super.init()
        configureStatusItem()
        configureMenu()
        refreshMenuState()

        hotkeyObservation = NotificationCenter.default.addObserver(
            forName: .hotkeyPreferenceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.configureMenuShortcuts()
                self?.refreshMenuState()
            }
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refreshMenuState()
    }

    private func configureStatusItem() {
        guard let statusItem, let button = statusItem.button else {
            return
        }

        button.attributedTitle = NSAttributedString(
            string: "幕",
            attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
                .foregroundColor: NSColor.labelColor
            ]
        )
        button.toolTip = "Edge Danmaku"
        statusItem.menu = menu
    }

    private func configureMenu() {
        menu.delegate = self

        let aboutItem = NSMenuItem(
            title: "About Edge Danmaku",
            action: #selector(showAbout),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        let preferencesItem = NSMenuItem(
            title: "Preferences…",
            action: #selector(showPreferences),
            keyEquivalent: ","
        )
        preferencesItem.target = self
        menu.addItem(preferencesItem)
        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: "Hide Ribbon",
            action: #selector(toggleRibbonVisibility),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)
        toggleRibbonItem = toggleItem

        let replayMenuItem = NSMenuItem(
            title: "Replay",
            action: #selector(replay),
            keyEquivalent: ""
        )
        replayMenuItem.target = self
        menu.addItem(replayMenuItem)
        replayItem = replayMenuItem

        let skipBackwardMenuItem = NSMenuItem(
            title: "Skip Backward",
            action: #selector(skipBackward),
            keyEquivalent: ""
        )
        skipBackwardMenuItem.target = self
        menu.addItem(skipBackwardMenuItem)
        skipBackwardItem = skipBackwardMenuItem

        let skipForwardMenuItem = NSMenuItem(
            title: "Skip Forward",
            action: #selector(skipForward),
            keyEquivalent: ""
        )
        skipForwardMenuItem.target = self
        menu.addItem(skipForwardMenuItem)
        skipForwardItem = skipForwardMenuItem

        let reopenMenuItem = NSMenuItem(
            title: "Reopen Last Document",
            action: #selector(reopenLastDocument),
            keyEquivalent: ""
        )
        reopenMenuItem.target = self
        menu.addItem(reopenMenuItem)
        reopenItem = reopenMenuItem

        let recentMenu = NSMenu(title: "Recent Documents")
        recentMenu.delegate = self
        let recentRootItem = NSMenuItem(title: "Recent Documents", action: nil, keyEquivalent: "")
        recentRootItem.submenu = recentMenu
        menu.addItem(recentRootItem)
        recentDocumentsRootItem = recentRootItem
        recentDocumentsMenu = recentMenu

        let clearRecentMenuItem = NSMenuItem(
            title: "Clear Menu",
            action: #selector(clearRecentDocuments),
            keyEquivalent: ""
        )
        clearRecentMenuItem.target = self
        clearRecentItem = clearRecentMenuItem

        configureMenuShortcuts()

        menu.addItem(.separator())

        let playbackRateMenu = NSMenu(title: "Playback Rate")
        for rate in AppSettings.quickPlaybackRates {
            let item = NSMenuItem(
                title: AppSettings.playbackRateText(for: rate),
                action: #selector(selectPlaybackRate(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = rate
            playbackRateMenu.addItem(item)
            playbackRateItems.append(item)
        }

        let playbackRateRootItem = NSMenuItem(title: "Playback Rate", action: nil, keyEquivalent: "")
        playbackRateRootItem.submenu = playbackRateMenu
        menu.addItem(playbackRateRootItem)

        let ribbonHeightMenu = NSMenu(title: "Ribbon Height")
        let automaticItem = NSMenuItem(
            title: "Automatic",
            action: #selector(selectAutomaticRibbonHeight),
            keyEquivalent: ""
        )
        automaticItem.target = self
        ribbonHeightMenu.addItem(automaticItem)
        automaticRibbonHeightItem = automaticItem
        ribbonHeightMenu.addItem(.separator())

        for height in AppSettings.quickRibbonHeights {
            let item = NSMenuItem(
                title: "\(Int(height)) pt",
                action: #selector(selectRibbonHeight(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = height
            ribbonHeightMenu.addItem(item)
            ribbonHeightItems.append(item)
        }

        let ribbonHeightRootItem = NSMenuItem(title: "Ribbon Height", action: nil, keyEquivalent: "")
        ribbonHeightRootItem.submenu = ribbonHeightMenu
        menu.addItem(ribbonHeightRootItem)

        menu.addItem(.separator())

        let activeWindowMenu = NSMenu(title: "Active Window")

        let correctItem = NSMenuItem(
            title: "Correct Active Window Now",
            action: #selector(correctActiveWindowNow),
            keyEquivalent: ""
        )
        correctItem.target = self
        correctItem.toolTip = "Resize the focused window so it does not overlap the bottom ribbon."
        activeWindowMenu.addItem(correctItem)
        correctActiveWindowItem = correctItem

        let tileLeftItem = NSMenuItem(
            title: "Tile Active Window Left Above Ribbon",
            action: #selector(tileActiveWindowLeft),
            keyEquivalent: ""
        )
        tileLeftItem.target = self
        activeWindowMenu.addItem(tileLeftItem)
        tileActiveWindowLeftItem = tileLeftItem

        let tileRightItem = NSMenuItem(
            title: "Tile Active Window Right Above Ribbon",
            action: #selector(tileActiveWindowRight),
            keyEquivalent: ""
        )
        tileRightItem.target = self
        activeWindowMenu.addItem(tileRightItem)
        tileActiveWindowRightItem = tileRightItem

        let maximizeItem = NSMenuItem(
            title: "Maximize Active Window Above Ribbon",
            action: #selector(maximizeActiveWindow),
            keyEquivalent: ""
        )
        maximizeItem.target = self
        activeWindowMenu.addItem(maximizeItem)
        maximizeActiveWindowItem = maximizeItem

        let activeWindowRootItem = NSMenuItem(title: "Active Window", action: nil, keyEquivalent: "")
        activeWindowRootItem.submenu = activeWindowMenu
        activeWindowRootItem.toolTip = "Dock-like correction for the focused window. Requires Accessibility permission."
        menu.addItem(activeWindowRootItem)

        menu.addItem(.separator())

        let accessibilityItem = NSMenuItem(
            title: "Accessibility Permission…",
            action: #selector(requestAccessibilityPermission),
            keyEquivalent: ""
        )
        accessibilityItem.toolTip = "Required for adaptive ribbon height when a primary-display window touches the bottom edge"
        accessibilityItem.target = self
        menu.addItem(accessibilityItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Edge Danmaku",
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func configureMenuShortcuts() {
        toggleRibbonItem?.keyEquivalent = ShortcutFormatter.keyEquivalentString(for: AppSettings.toggleRibbonKeyCode)
        toggleRibbonItem?.keyEquivalentModifierMask = ShortcutFormatter.modifierFlags(for: AppSettings.toggleRibbonModifiers)
        replayItem?.keyEquivalent = ShortcutFormatter.keyEquivalentString(for: AppSettings.replayKeyCode)
        replayItem?.keyEquivalentModifierMask = ShortcutFormatter.modifierFlags(for: AppSettings.replayModifiers)
    }

    func refreshMenuState() {
        let currentPlaybackRate = AppSettings.playbackRate
        for item in playbackRateItems {
            guard let rate = item.representedObject as? Double else {
                continue
            }
            item.state = abs(rate - currentPlaybackRate) < 0.001 ? .on : .off
        }

        let preferredRibbonHeight = AppSettings.preferredRibbonHeight
        automaticRibbonHeightItem?.state = preferredRibbonHeight == nil ? .on : .off
        for item in ribbonHeightItems {
            guard let height = item.representedObject as? Double else {
                continue
            }
            item.state = preferredRibbonHeight == height ? .on : .off
        }

        toggleRibbonItem?.title = edgePanelController.isRibbonVisible ? "Hide Ribbon" : "Show Ribbon"
        replayItem?.isEnabled = edgePanelController.canReplay
        skipBackwardItem?.isEnabled = edgePanelController.canSkip
        skipForwardItem?.isEnabled = edgePanelController.canSkip

        let accessibilityGranted = isAccessibilityGranted
        correctActiveWindowItem?.isEnabled = accessibilityGranted
        tileActiveWindowLeftItem?.isEnabled = accessibilityGranted
        tileActiveWindowRightItem?.isEnabled = accessibilityGranted
        maximizeActiveWindowItem?.isEnabled = accessibilityGranted

        let avoidanceTooltip = accessibilityGranted
            ? "Dock-like correction for the focused window. Some windows may ignore the resize request."
            : "Grant Accessibility permission to enable Dock-like window correction."
        correctActiveWindowItem?.toolTip = avoidanceTooltip
        tileActiveWindowLeftItem?.toolTip = avoidanceTooltip
        tileActiveWindowRightItem?.toolTip = avoidanceTooltip
        maximizeActiveWindowItem?.toolTip = avoidanceTooltip

        if let record = LastDocumentMemory.recall() {
            reopenItem?.isEnabled = true
            reopenItem?.title = "Reopen \"\(record.name)\""
        } else {
            reopenItem?.isEnabled = false
            reopenItem?.title = "Reopen Last Document"
        }

        populateRecentDocumentsMenu()
    }

    private func populateRecentDocumentsMenu() {
        guard let recentMenu = recentDocumentsMenu else { return }

        // Remove old dynamic items
        for item in recentDocumentItems {
            recentMenu.removeItem(item)
        }
        recentDocumentItems.removeAll()

        // Remove the clear item and separator so we can rebuild
        if let clearItem = clearRecentItem, clearItem.menu === recentMenu {
            recentMenu.removeItem(clearItem)
        }
        // Remove any existing separators
        recentMenu.items.filter { $0.isSeparatorItem }.forEach { recentMenu.removeItem($0) }

        let records = LastDocumentMemory.recallAll()
        if records.isEmpty {
            let emptyItem = NSMenuItem(title: "No Recent Documents", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            recentMenu.addItem(emptyItem)
            recentDocumentItems.append(emptyItem)
        } else {
            for record in records {
                let item = NSMenuItem(
                    title: record.name,
                    action: #selector(openRecentDocument(_:)),
                    keyEquivalent: ""
                )
                item.target = self
                item.representedObject = URL(fileURLWithPath: record.path)
                recentMenu.addItem(item)
                recentDocumentItems.append(item)
            }
        }

        recentMenu.addItem(.separator())

        if let clearItem = clearRecentItem {
            clearItem.isEnabled = !records.isEmpty
            recentMenu.addItem(clearItem)
        }
    }

    @objc private func showPreferences() {
        preferencesWindowController.showWindow(nil)
    }

    @objc private func showAbout() {
        let aboutOptions: [NSApplication.AboutPanelOptionKey: Any] = [
            .applicationName: "Edge Danmaku",
            .applicationVersion: AppSettings.appVersion,
            .version: "Build \(AppSettings.appBuild)",
            .credits: NSAttributedString(
                string: "Ambient text reader for macOS.\nDrop one \(SupportedDocumentKind.supportedFormatsSentenceList) file to start.",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 11),
                    .foregroundColor: NSColor.secondaryLabelColor
                ]
            )
        ]
        NSApp.orderFrontStandardAboutPanel(options: aboutOptions)
    }

    @objc private func selectPlaybackRate(_ sender: NSMenuItem) {
        guard let rate = sender.representedObject as? Double else {
            return
        }

        AppSettings.playbackRate = rate
        refreshMenuState()
    }

    @objc private func selectAutomaticRibbonHeight() {
        AppSettings.preferredRibbonHeight = nil
        refreshMenuState()
    }

    @objc private func selectRibbonHeight(_ sender: NSMenuItem) {
        guard let height = sender.representedObject as? Double else {
            return
        }

        AppSettings.preferredRibbonHeight = height
        refreshMenuState()
    }

    @objc private func toggleRibbonVisibility() {
        edgePanelController.toggleVisibility()
        refreshMenuState()
    }

    @objc private func replay() {
        edgePanelController.replay()
    }

    @objc private func skipBackward() {
        edgePanelController.skipBackward()
    }

    @objc private func skipForward() {
        edgePanelController.skipForward()
    }

    @objc private func reopenLastDocument() {
        let success = edgePanelController.reopenLastDocument()
        if !success {
            let alert = NSAlert()
            alert.messageText = "Could not reopen the last document."
            alert.informativeText = "The file may have been moved, deleted, or is no longer supported."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
        refreshMenuState()
    }

    @objc private func clearRecentDocuments() {
        LastDocumentMemory.clear()
        refreshMenuState()
    }

    @objc private func openRecentDocument(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        let success = edgePanelController.openRecentDocument(at: url)
        if !success {
            let alert = NSAlert()
            alert.messageText = "Could not open \"\(url.lastPathComponent)\"."
            alert.informativeText = "The file may have been moved, deleted, or is no longer supported."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
        refreshMenuState()
    }

    @objc private func requestAccessibilityPermission() {
        edgePanelController.requestAccessibilityIfNeeded()
    }

    @objc private func correctActiveWindowNow() {
        guard isAccessibilityGranted else {
            edgePanelController.requestAccessibilityIfNeeded()
            return
        }
        _ = edgePanelController.correctFocusedWindowIfNeeded()
    }

    @objc private func tileActiveWindowLeft() {
        guard isAccessibilityGranted else {
            edgePanelController.requestAccessibilityIfNeeded()
            return
        }
        _ = edgePanelController.tileFocusedWindowLeftAvoidingRibbon()
    }

    @objc private func tileActiveWindowRight() {
        guard isAccessibilityGranted else {
            edgePanelController.requestAccessibilityIfNeeded()
            return
        }
        _ = edgePanelController.tileFocusedWindowRightAvoidingRibbon()
    }

    @objc private func maximizeActiveWindow() {
        guard isAccessibilityGranted else {
            edgePanelController.requestAccessibilityIfNeeded()
            return
        }
        _ = edgePanelController.maximizeFocusedWindowAvoidingRibbon()
    }

    private var isAccessibilityGranted: Bool {
        accessibilityPermissionProvider()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

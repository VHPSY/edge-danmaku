import Cocoa

@main
enum EdgeDanmakuAppMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = EdgeDanmakuAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class EdgeDanmakuAppDelegate: NSObject, NSApplicationDelegate {
    private var edgePanelController: EdgePanelController?
    private var appMenuController: AppMenuController?
    private var onboardingWindowController: OnboardingWindowController?
    private var hotkeyManager: HotkeyManager?
    private var hotkeyObservation: NSObjectProtocol?
    private var pendingDocumentURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = EdgePanelController()
        controller.start()
        edgePanelController = controller
        appMenuController = AppMenuController(edgePanelController: controller)

        registerHotkeys()

        hotkeyObservation = NotificationCenter.default.addObserver(
            forName: .hotkeyPreferenceDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.registerHotkeys()
            }
        }

        if !AppSettings.hasShownOnboarding {
            let onboarding = OnboardingWindowController()
            onboarding.showWindow(nil)
            onboardingWindowController = onboarding
        }

        if !pendingDocumentURLs.isEmpty {
            let urls = pendingDocumentURLs
            pendingDocumentURLs.removeAll()
            _ = openDocumentURLs(urls)
        }
    }

    func application(_ sender: NSApplication, openFile filename: String) -> Bool {
        openDocumentURLs([URL(fileURLWithPath: filename)])
    }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        let urls = filenames.map { URL(fileURLWithPath: $0) }
        let success = openDocumentURLs(urls)
        sender.reply(toOpenOrPrint: success ? .success : .failure)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        _ = openDocumentURLs(urls)
    }

    private func openDocumentURLs(_ urls: [URL]) -> Bool {
        guard FileDropIntake().canAccept(urls) else {
            return false
        }

        guard let edgePanelController else {
            pendingDocumentURLs = urls
            return true
        }

        do {
            try edgePanelController.openDocument(at: urls[0])
            appMenuController?.refreshMenuState()
            onboardingWindowController?.close()
            onboardingWindowController = nil
            return true
        } catch {
            return false
        }
    }

    private func registerHotkeys() {
        let hotkeys = HotkeyManager()
        let registered = hotkeys.register(
            toggleRibbonKeyCode: UInt32(AppSettings.toggleRibbonKeyCode),
            toggleRibbonModifiers: UInt32(AppSettings.toggleRibbonModifiers),
            replayKeyCode: UInt32(AppSettings.replayKeyCode),
            replayModifiers: UInt32(AppSettings.replayModifiers),
            toggleRibbon: { [weak self] in
                self?.edgePanelController?.toggleVisibility()
                self?.appMenuController?.refreshMenuState()
            },
            replay: { [weak self] in
                self?.edgePanelController?.replay()
            }
        )
        if registered {
            hotkeyManager = hotkeys
        }
    }
}

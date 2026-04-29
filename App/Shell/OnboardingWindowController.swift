import AppKit
import SwiftUI

@MainActor
final class OnboardingWindowController: NSWindowController {
    init() {
        let hostingController = NSHostingController(rootView: OnboardingView())
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Welcome"
        window.styleMask = [.titled, .closable]
        window.setContentSize(NSSize(width: 520, height: 380))
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(sender)
        }
    }
}

private struct OnboardingView: View {
    @State private var showOnLaunch = !AppSettings.hasShownOnboarding

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Welcome to Edge Danmaku")
                    .font(.system(size: 20, weight: .semibold))
                Text("Three things to get started")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                OnboardingStep(
                    number: 1,
                    title: "Drop a file",
                    detail: "Drag one \(SupportedDocumentKind.supportedFormatsSentenceList) file onto the bottom ribbon. Playback starts immediately."
                )
                OnboardingStep(
                    number: 2,
                    title: "Control from the menu bar",
                    detail: "Click the 幕 icon to change speed, ribbon height, and preferences."
                )
                OnboardingStep(
                    number: 3,
                    title: "Grant Accessibility for compact mode",
                    detail: "With permission, the ribbon shrinks automatically when your active window reaches the screen edge."
                )
            }

            Spacer()

            HStack {
                Toggle("Show this window on launch", isOn: $showOnLaunch)
                    .toggleStyle(.checkbox)
                    .onChange(of: showOnLaunch) { _, newValue in
                        AppSettings.hasShownOnboarding = !newValue
                    }
                Spacer()
                Button("Get Started") {
                    NSApp.keyWindow?.close()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520, height: 380)
    }
}

private struct OnboardingStep: View {
    let number: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(Color.secondary.opacity(0.12))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

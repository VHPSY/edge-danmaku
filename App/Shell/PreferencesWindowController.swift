import AppKit
import Carbon
import SwiftUI
import ApplicationServices

@MainActor
final class PreferencesWindowController: NSWindowController {
    private let onRequestAccessibility: () -> Void

    init(onRequestAccessibility: @escaping () -> Void) {
        self.onRequestAccessibility = onRequestAccessibility

        let hostingController = NSHostingController(
            rootView: PreferencesView(onRequestAccessibility: onRequestAccessibility)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Preferences"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.setContentSize(NSSize(width: 480, height: 560))
        window.isReleasedWhenClosed = false
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        if let window {
            window.contentViewController = NSHostingController(
                rootView: PreferencesView(onRequestAccessibility: onRequestAccessibility)
            )
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(sender)
        }
    }
}

private enum HotkeyPreset: Int, CaseIterable, Identifiable {
    case commandShift = 0
    case commandOption = 1
    case controlOption = 2

    var id: Int { rawValue }

    var carbonModifiers: Int {
        switch self {
        case .commandShift:
            return Int(cmdKey | shiftKey)
        case .commandOption:
            return Int(cmdKey | optionKey)
        case .controlOption:
            return Int(controlKey | optionKey)
        }
    }

    var displayName: String {
        switch self {
        case .commandShift: return "⌘⇧"
        case .commandOption: return "⌘⌥"
        case .controlOption: return "⌃⌥"
        }
    }

    init(modifiers: Int) {
        let value = UInt32(modifiers)
        if value == (cmdKey | optionKey) {
            self = .commandOption
        } else if value == (controlKey | optionKey) {
            self = .controlOption
        } else {
            self = .commandShift
        }
    }
}

private struct SelectableKey: Identifiable, Hashable {
    let id: Int
    let name: String
}

private let selectableKeys: [SelectableKey] = [
    SelectableKey(id: kVK_ANSI_A, name: "A"),
    SelectableKey(id: kVK_ANSI_B, name: "B"),
    SelectableKey(id: kVK_ANSI_C, name: "C"),
    SelectableKey(id: kVK_ANSI_D, name: "D"),
    SelectableKey(id: kVK_ANSI_E, name: "E"),
    SelectableKey(id: kVK_ANSI_F, name: "F"),
    SelectableKey(id: kVK_ANSI_G, name: "G"),
    SelectableKey(id: kVK_ANSI_H, name: "H"),
    SelectableKey(id: kVK_ANSI_I, name: "I"),
    SelectableKey(id: kVK_ANSI_J, name: "J"),
    SelectableKey(id: kVK_ANSI_K, name: "K"),
    SelectableKey(id: kVK_ANSI_L, name: "L"),
    SelectableKey(id: kVK_ANSI_M, name: "M"),
    SelectableKey(id: kVK_ANSI_N, name: "N"),
    SelectableKey(id: kVK_ANSI_O, name: "O"),
    SelectableKey(id: kVK_ANSI_P, name: "P"),
    SelectableKey(id: kVK_ANSI_Q, name: "Q"),
    SelectableKey(id: kVK_ANSI_R, name: "R"),
    SelectableKey(id: kVK_ANSI_S, name: "S"),
    SelectableKey(id: kVK_ANSI_T, name: "T"),
    SelectableKey(id: kVK_ANSI_U, name: "U"),
    SelectableKey(id: kVK_ANSI_V, name: "V"),
    SelectableKey(id: kVK_ANSI_W, name: "W"),
    SelectableKey(id: kVK_ANSI_X, name: "X"),
    SelectableKey(id: kVK_ANSI_Y, name: "Y"),
    SelectableKey(id: kVK_ANSI_Z, name: "Z"),
    SelectableKey(id: kVK_ANSI_0, name: "0"),
    SelectableKey(id: kVK_ANSI_1, name: "1"),
    SelectableKey(id: kVK_ANSI_2, name: "2"),
    SelectableKey(id: kVK_ANSI_3, name: "3"),
    SelectableKey(id: kVK_ANSI_4, name: "4"),
    SelectableKey(id: kVK_ANSI_5, name: "5"),
    SelectableKey(id: kVK_ANSI_6, name: "6"),
    SelectableKey(id: kVK_ANSI_7, name: "7"),
    SelectableKey(id: kVK_ANSI_8, name: "8"),
    SelectableKey(id: kVK_ANSI_9, name: "9"),
    SelectableKey(id: kVK_Space, name: "Space"),
    SelectableKey(id: kVK_Return, name: "Return"),
    SelectableKey(id: kVK_Escape, name: "Esc"),
    SelectableKey(id: kVK_Tab, name: "Tab"),
    SelectableKey(id: kVK_LeftArrow, name: "←"),
    SelectableKey(id: kVK_RightArrow, name: "→"),
    SelectableKey(id: kVK_UpArrow, name: "↑"),
    SelectableKey(id: kVK_DownArrow, name: "↓"),
]

private struct PreferencesView: View {
    let onRequestAccessibility: () -> Void

    @State private var usesAutomaticHeight = AppSettings.preferredRibbonHeight == nil
    @State private var ribbonHeight = AppSettings.preferredRibbonHeight ?? Double(RibbonMetrics.defaultHeight)
    @State private var playbackRate = AppSettings.playbackRate
    @State private var showOnboarding = !AppSettings.hasShownOnboarding
    @State private var accessibilityGranted = AXIsProcessTrustedWithOptions(nil)
    @State private var toggleRibbonKeyCode = AppSettings.toggleRibbonKeyCode
    @State private var replayKeyCode = AppSettings.replayKeyCode
    @State private var toggleRibbonModifierPreset = HotkeyPreset(modifiers: AppSettings.toggleRibbonModifiers)
    @State private var replayModifierPreset = HotkeyPreset(modifiers: AppSettings.replayModifiers)
    @State private var automaticWindowAvoidanceEnabled = AppSettings.automaticWindowAvoidanceEnabled

    private var accessibilityStatusText: String {
        accessibilityGranted ? "Granted" : "Not granted"
    }

    private var hasCollision: Bool {
        ShortcutValidator.wouldCollide(
            firstKeyCode: toggleRibbonKeyCode,
            firstModifiers: toggleRibbonModifierPreset.carbonModifiers,
            secondKeyCode: replayKeyCode,
            secondModifiers: replayModifierPreset.carbonModifiers
        )
    }

    private func applyToggleKeyCode(_ newValue: Int) {
        if ShortcutValidator.wouldCollide(
            firstKeyCode: newValue,
            firstModifiers: toggleRibbonModifierPreset.carbonModifiers,
            secondKeyCode: replayKeyCode,
            secondModifiers: replayModifierPreset.carbonModifiers
        ) {
            toggleRibbonKeyCode = AppSettings.toggleRibbonKeyCode
        } else {
            AppSettings.toggleRibbonKeyCode = newValue
        }
    }

    private func applyToggleModifiers(_ newValue: HotkeyPreset) {
        if ShortcutValidator.wouldCollide(
            firstKeyCode: toggleRibbonKeyCode,
            firstModifiers: newValue.carbonModifiers,
            secondKeyCode: replayKeyCode,
            secondModifiers: replayModifierPreset.carbonModifiers
        ) {
            toggleRibbonModifierPreset = HotkeyPreset(modifiers: AppSettings.toggleRibbonModifiers)
        } else {
            AppSettings.toggleRibbonModifiers = newValue.carbonModifiers
        }
    }

    private func applyReplayKeyCode(_ newValue: Int) {
        if ShortcutValidator.wouldCollide(
            firstKeyCode: toggleRibbonKeyCode,
            firstModifiers: toggleRibbonModifierPreset.carbonModifiers,
            secondKeyCode: newValue,
            secondModifiers: replayModifierPreset.carbonModifiers
        ) {
            replayKeyCode = AppSettings.replayKeyCode
        } else {
            AppSettings.replayKeyCode = newValue
        }
    }

    private func applyReplayModifiers(_ newValue: HotkeyPreset) {
        if ShortcutValidator.wouldCollide(
            firstKeyCode: toggleRibbonKeyCode,
            firstModifiers: toggleRibbonModifierPreset.carbonModifiers,
            secondKeyCode: replayKeyCode,
            secondModifiers: newValue.carbonModifiers
        ) {
            replayModifierPreset = HotkeyPreset(modifiers: AppSettings.replayModifiers)
        } else {
            AppSettings.replayModifiers = newValue.carbonModifiers
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Edge Danmaku")
                    .font(.system(size: 20, weight: .semibold))
                Text("Ambient text reader. Drop a file to begin.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            GroupBox("General") {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show onboarding on launch")
                                .font(.system(size: 13))
                            Text("Display the welcome guide when the app starts")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle("", isOn: $showOnboarding)
                            .toggleStyle(.switch)
                            .labelsHidden()
                    }

                    HStack(spacing: 12) {
                        Text("Accessibility")
                            .frame(width: 90, alignment: .leading)
                            .font(.system(size: 13))
                        Text(accessibilityStatusText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(accessibilityGranted ? .green : .secondary)
                        Spacer()
                        Button("Request…") {
                            onRequestAccessibility()
                            accessibilityGranted = AXIsProcessTrustedWithOptions(nil)
                        }
                        .controlSize(.small)
                    }

                    Text("Accessibility permission lets the ribbon shrink when the active window touches the screen edge.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            GroupBox("Ribbon") {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Use adaptive ribbon height", isOn: $usesAutomaticHeight)

                    HStack(spacing: 12) {
                        Text("Height")
                            .frame(width: 56, alignment: .leading)
                        Picker("Height", selection: $ribbonHeight) {
                            ForEach(AppSettings.quickRibbonHeights, id: \.self) { height in
                                Text("\(Int(height)) pt").tag(height)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(usesAutomaticHeight)
                        Text("\(Int(ribbonHeight.rounded())) pt")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(usesAutomaticHeight ? .secondary : .primary)
                            .frame(width: 56, alignment: .trailing)
                    }

                    Text("Adaptive height keeps the ribbon compact when a primary-display window snaps to the bottom edge.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            GroupBox("Window Avoidance") {
                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Automatically correct windows that overlap the ribbon", isOn: $automaticWindowAvoidanceEnabled)
                        .disabled(!accessibilityGranted)

                    Text("Accessibility permission is required for window correction.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text("This is Dock-like correction, not true system Dock reservation.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text("Some windows may ignore the resize request.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            GroupBox("Playback") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text("Speed")
                            .frame(width: 56, alignment: .leading)
                        Slider(
                            value: $playbackRate,
                            in: AppSettings.minimumPlaybackRate...AppSettings.maximumPlaybackRate,
                            step: AppSettings.playbackRateStep
                        )
                        Text(AppSettings.playbackRateText(for: playbackRate))
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 56, alignment: .trailing)
                    }

                    Text("Playback speed applies immediately to the active danmaku stream.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            GroupBox("Shortcuts") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Text("Toggle Ribbon")
                            .frame(width: 110, alignment: .leading)
                        Picker("Key", selection: $toggleRibbonKeyCode) {
                            ForEach(selectableKeys) { key in
                                Text(key.name).tag(key.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 90)
                        Picker("Modifiers", selection: $toggleRibbonModifierPreset) {
                            ForEach(HotkeyPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    HStack(spacing: 12) {
                        Text("Replay")
                            .frame(width: 110, alignment: .leading)
                        Picker("Key", selection: $replayKeyCode) {
                            ForEach(selectableKeys) { key in
                                Text(key.name).tag(key.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(width: 90)
                        Picker("Modifiers", selection: $replayModifierPreset) {
                            ForEach(HotkeyPreset.allCases) { preset in
                                Text(preset.displayName).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    if hasCollision {
                        Text("Both shortcuts cannot use the same key and modifiers.")
                            .font(.system(size: 11))
                            .foregroundStyle(.red)
                    }

                    Text("Global shortcuts work even when the ribbon is not focused. Changes apply immediately.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            HStack {
                Button("Reset All Preferences") {
                    AppSettings.resetAll()
                    loadCurrentSettings()
                }
                Spacer()
            }
        }
        .padding(20)
        .frame(width: 480)
        .onAppear(perform: loadCurrentSettings)
        .onChange(of: usesAutomaticHeight) { _, newValue in
            if newValue {
                AppSettings.preferredRibbonHeight = nil
            } else {
                AppSettings.preferredRibbonHeight = ribbonHeight
            }
        }
        .onChange(of: ribbonHeight) { _, newValue in
            let normalizedValue = AppSettings.normalizedRibbonHeight(newValue)
            if ribbonHeight != normalizedValue {
                ribbonHeight = normalizedValue
                return
            }

            if !usesAutomaticHeight {
                AppSettings.preferredRibbonHeight = normalizedValue
            }
        }
        .onChange(of: playbackRate) { _, newValue in
            let normalizedValue = AppSettings.normalizedPlaybackRate(newValue)
            if playbackRate != normalizedValue {
                playbackRate = normalizedValue
                return
            }

            AppSettings.playbackRate = normalizedValue
        }
        .onChange(of: showOnboarding) { _, newValue in
            AppSettings.hasShownOnboarding = !newValue
        }
        .onChange(of: toggleRibbonKeyCode) { _, newValue in
            applyToggleKeyCode(newValue)
        }
        .onChange(of: toggleRibbonModifierPreset) { _, newValue in
            applyToggleModifiers(newValue)
        }
        .onChange(of: replayKeyCode) { _, newValue in
            applyReplayKeyCode(newValue)
        }
        .onChange(of: replayModifierPreset) { _, newValue in
            applyReplayModifiers(newValue)
        }
        .onChange(of: automaticWindowAvoidanceEnabled) { _, newValue in
            AppSettings.automaticWindowAvoidanceEnabled = newValue
        }
    }

    private func loadCurrentSettings() {
        let preferredRibbonHeight = AppSettings.preferredRibbonHeight
        usesAutomaticHeight = preferredRibbonHeight == nil
        ribbonHeight = preferredRibbonHeight ?? Double(RibbonMetrics.defaultHeight)
        playbackRate = AppSettings.playbackRate
        showOnboarding = !AppSettings.hasShownOnboarding
        accessibilityGranted = AXIsProcessTrustedWithOptions(nil)
        toggleRibbonKeyCode = AppSettings.toggleRibbonKeyCode
        replayKeyCode = AppSettings.replayKeyCode
        toggleRibbonModifierPreset = HotkeyPreset(modifiers: AppSettings.toggleRibbonModifiers)
        replayModifierPreset = HotkeyPreset(modifiers: AppSettings.replayModifiers)
        automaticWindowAvoidanceEnabled = AppSettings.automaticWindowAvoidanceEnabled
    }
}

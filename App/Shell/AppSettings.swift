import Foundation

extension Notification.Name {
    static let ribbonHeightPreferenceDidChange = Notification.Name("AppSettings.ribbonHeightPreferenceDidChange")
    static let playbackRatePreferenceDidChange = Notification.Name("AppSettings.playbackRatePreferenceDidChange")
    static let hotkeyPreferenceDidChange = Notification.Name("AppSettings.hotkeyPreferenceDidChange")
    static let windowAvoidancePreferenceDidChange = Notification.Name("AppSettings.windowAvoidancePreferenceDidChange")
    static let tickerFontSizePreferenceDidChange = Notification.Name("AppSettings.tickerFontSizePreferenceDidChange")
}

@MainActor
enum AppSettings {
    private static let defaults = UserDefaults.standard

    static let fallbackAppVersion = "0.1.0"
    static let fallbackAppBuild = "1"
    static let copyrightText = "Edge Danmaku"

    static var appVersion: String {
        bundleInfoString("CFBundleShortVersionString", fallback: fallbackAppVersion)
    }

    static var appBuild: String {
        bundleInfoString("CFBundleVersion", fallback: fallbackAppBuild)
    }

    static func bundleInfoString(_ key: String, fallback: String, bundle: Bundle = .main) -> String {
        guard let value = bundle.object(forInfoDictionaryKey: key) as? String,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return fallback
        }
        return value
    }

    static let minimumRibbonHeight = 50.0
    static let maximumRibbonHeight = 100.0
    static let minimumPlaybackRate = 0.75
    static let maximumPlaybackRate = 1.50
    static let playbackRateStep = 0.05
    static let minimumTickerFontSize = 10.0
    static let maximumTickerFontSize = 20.0
    static let defaultTickerFontSize = 12.0
    static let tickerFontSizeStep = 2.0
    static let quickRibbonHeights = [50.0, 64.0, 80.0, 100.0]
    static let quickPlaybackRates = [0.75, 1.00, 1.25, 1.50]

    enum Keys {
        static let ribbonHeight = "ribbonHeight"
        static let playbackRate = "playbackRate"
        static let tickerFontSize = "tickerFontSize"
        static let hasShownOnboarding = "hasShownOnboarding"
        static let toggleRibbonKeyCode = "toggleRibbonKeyCode"
        static let toggleRibbonModifiers = "toggleRibbonModifiers"
        static let replayKeyCode = "replayKeyCode"
        static let replayModifiers = "replayModifiers"
        static let automaticWindowAvoidanceEnabled = "automaticWindowAvoidanceEnabled"
    }

    // Carbon kVK_ANSI_E = 14, kVK_ANSI_R = 15
    // Carbon cmdKey = 0x0100 (256), shiftKey = 0x0200 (512)
    static let defaultToggleRibbonKeyCode = 14
    static let defaultReplayKeyCode = 15
    static let defaultToggleRibbonModifiers = 768 // cmdKey | shiftKey
    static let defaultReplayModifiers = 768 // cmdKey | shiftKey

    static let defaultAutomaticWindowAvoidanceEnabled = false

    static func normalizedRibbonHeight(_ value: Double) -> Double {
        let clamped = min(max(value.rounded(), minimumRibbonHeight), maximumRibbonHeight)
        return quickRibbonHeights.min { lhs, rhs in
            abs(lhs - clamped) < abs(rhs - clamped)
        } ?? Double(RibbonMetrics.defaultHeight)
    }

    static func normalizedPlaybackRate(_ value: Double) -> Double {
        let clamped = min(max(value, minimumPlaybackRate), maximumPlaybackRate)
        let stepped = (clamped / playbackRateStep).rounded() * playbackRateStep
        return Double(round(stepped * 100) / 100)
    }

    static func normalizedTickerFontSize(_ value: Double) -> Double {
        let clamped = min(max(value, minimumTickerFontSize), maximumTickerFontSize)
        let stepped = minimumTickerFontSize + ((clamped - minimumTickerFontSize) / tickerFontSizeStep).rounded() * tickerFontSizeStep
        return Double(round(stepped * 100) / 100)
    }

    static var canDecreaseTickerFontSize: Bool {
        tickerFontSize > minimumTickerFontSize
    }

    static var canIncreaseTickerFontSize: Bool {
        tickerFontSize < maximumTickerFontSize
    }

    static func playbackRateText(for value: Double) -> String {
        String(format: "%.2fx", normalizedPlaybackRate(value))
    }

    static var preferredRibbonHeight: Double? {
        get {
            let value = defaults.double(forKey: Keys.ribbonHeight)
            return value > 0 ? normalizedRibbonHeight(value) : nil
        }
        set {
            let normalizedValue = newValue.map(normalizedRibbonHeight)
            let oldValue = preferredRibbonHeight
            guard oldValue != normalizedValue else {
                return
            }

            if let normalizedValue {
                defaults.set(normalizedValue, forKey: Keys.ribbonHeight)
            } else {
                defaults.removeObject(forKey: Keys.ribbonHeight)
            }

            NotificationCenter.default.post(name: .ribbonHeightPreferenceDidChange, object: nil)
        }
    }

    static var playbackRate: Double {
        get {
            let value = defaults.double(forKey: Keys.playbackRate)
            return value > 0 ? normalizedPlaybackRate(value) : 1.0
        }
        set {
            let normalizedValue = normalizedPlaybackRate(newValue)
            guard playbackRate != normalizedValue else {
                return
            }

            defaults.set(normalizedValue, forKey: Keys.playbackRate)
            NotificationCenter.default.post(name: .playbackRatePreferenceDidChange, object: nil)
        }
    }

    static var tickerFontSize: Double {
        get {
            let value = defaults.double(forKey: Keys.tickerFontSize)
            return value > 0 ? normalizedTickerFontSize(value) : defaultTickerFontSize
        }
        set {
            let normalizedValue = normalizedTickerFontSize(newValue)
            guard tickerFontSize != normalizedValue else {
                return
            }

            defaults.set(normalizedValue, forKey: Keys.tickerFontSize)
            NotificationCenter.default.post(name: .tickerFontSizePreferenceDidChange, object: nil)
        }
    }

    static var hasShownOnboarding: Bool {
        get { defaults.bool(forKey: Keys.hasShownOnboarding) }
        set { defaults.set(newValue, forKey: Keys.hasShownOnboarding) }
    }

    static var toggleRibbonKeyCode: Int {
        get {
            let value = defaults.integer(forKey: Keys.toggleRibbonKeyCode)
            return value > 0 ? value : defaultToggleRibbonKeyCode
        }
        set {
            let normalized = max(0, newValue)
            guard toggleRibbonKeyCode != normalized else { return }
            defaults.set(normalized, forKey: Keys.toggleRibbonKeyCode)
            NotificationCenter.default.post(name: .hotkeyPreferenceDidChange, object: nil)
        }
    }

    static var toggleRibbonModifiers: Int {
        get {
            let value = defaults.integer(forKey: Keys.toggleRibbonModifiers)
            return value > 0 ? value : defaultToggleRibbonModifiers
        }
        set {
            let normalized = max(0, newValue)
            guard toggleRibbonModifiers != normalized else { return }
            defaults.set(normalized, forKey: Keys.toggleRibbonModifiers)
            NotificationCenter.default.post(name: .hotkeyPreferenceDidChange, object: nil)
        }
    }

    static var replayKeyCode: Int {
        get {
            let value = defaults.integer(forKey: Keys.replayKeyCode)
            return value > 0 ? value : defaultReplayKeyCode
        }
        set {
            let normalized = max(0, newValue)
            guard replayKeyCode != normalized else { return }
            defaults.set(normalized, forKey: Keys.replayKeyCode)
            NotificationCenter.default.post(name: .hotkeyPreferenceDidChange, object: nil)
        }
    }

    static var replayModifiers: Int {
        get {
            let value = defaults.integer(forKey: Keys.replayModifiers)
            return value > 0 ? value : defaultReplayModifiers
        }
        set {
            let normalized = max(0, newValue)
            guard replayModifiers != normalized else { return }
            defaults.set(normalized, forKey: Keys.replayModifiers)
            NotificationCenter.default.post(name: .hotkeyPreferenceDidChange, object: nil)
        }
    }

    static var automaticWindowAvoidanceEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.automaticWindowAvoidanceEnabled) == nil {
                return defaultAutomaticWindowAvoidanceEnabled
            }
            return defaults.bool(forKey: Keys.automaticWindowAvoidanceEnabled)
        }
        set {
            guard automaticWindowAvoidanceEnabled != newValue else { return }
            defaults.set(newValue, forKey: Keys.automaticWindowAvoidanceEnabled)
            NotificationCenter.default.post(name: .windowAvoidancePreferenceDidChange, object: nil)
        }
    }

    static func resetAll() {
        defaults.removeObject(forKey: Keys.ribbonHeight)
        defaults.removeObject(forKey: Keys.playbackRate)
        defaults.removeObject(forKey: Keys.tickerFontSize)
        defaults.removeObject(forKey: Keys.hasShownOnboarding)
        defaults.removeObject(forKey: Keys.toggleRibbonKeyCode)
        defaults.removeObject(forKey: Keys.toggleRibbonModifiers)
        defaults.removeObject(forKey: Keys.replayKeyCode)
        defaults.removeObject(forKey: Keys.replayModifiers)
        defaults.removeObject(forKey: Keys.automaticWindowAvoidanceEnabled)
        NotificationCenter.default.post(name: .ribbonHeightPreferenceDidChange, object: nil)
        NotificationCenter.default.post(name: .playbackRatePreferenceDidChange, object: nil)
        NotificationCenter.default.post(name: .tickerFontSizePreferenceDidChange, object: nil)
        NotificationCenter.default.post(name: .hotkeyPreferenceDidChange, object: nil)
        NotificationCenter.default.post(name: .windowAvoidancePreferenceDidChange, object: nil)
    }
}

import Cocoa
import Carbon

private func hotkeyCallback(
    _ handlerCallRef: EventHandlerCallRef?,
    _ eventRef: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let eventRef, let userData else { return noErr }

    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        eventRef,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return noErr }

    let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
    manager.handleHotkey(id: Int(hotKeyID.id))
    return noErr
}

final class HotkeyManager {
    enum Command: Int {
        case toggleRibbon = 1
        case replay = 2
    }

    private var eventHandler: EventHandlerRef?
    private var hotkeys: [EventHotKeyRef] = []
    private var onToggleRibbon: (@MainActor () -> Void)?
    private var onReplay: (@MainActor () -> Void)?

    deinit {
        unregisterAll()
    }

    func register(
        toggleRibbonKeyCode: UInt32 = UInt32(kVK_ANSI_E),
        toggleRibbonModifiers: UInt32 = UInt32(cmdKey | shiftKey),
        replayKeyCode: UInt32 = UInt32(kVK_ANSI_R),
        replayModifiers: UInt32 = UInt32(cmdKey | shiftKey),
        toggleRibbon: @escaping @MainActor () -> Void,
        replay: @escaping @MainActor () -> Void
    ) -> Bool {
        unregisterAll()

        onToggleRibbon = toggleRibbon
        onReplay = replay

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        var handler: EventHandlerRef?
        let installStatus = InstallEventHandler(
            GetEventDispatcherTarget(),
            hotkeyCallback,
            1,
            &eventType,
            userData,
            &handler
        )

        guard installStatus == noErr, let handler else {
            return false
        }
        eventHandler = handler

        let toggleOK = registerHotkey(
            command: .toggleRibbon,
            keyCode: toggleRibbonKeyCode,
            modifiers: toggleRibbonModifiers
        )
        let replayOK = registerHotkey(
            command: .replay,
            keyCode: replayKeyCode,
            modifiers: replayModifiers
        )

        let success = toggleOK && replayOK
        if !success {
            unregisterAll()
        }
        return success
    }

    func unregisterAll() {
        for hotkey in hotkeys {
            UnregisterEventHotKey(hotkey)
        }
        hotkeys.removeAll()

        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
    }

    fileprivate func handleHotkey(id: Int) {
        guard let command = Command(rawValue: id) else { return }
        let action: (@MainActor () -> Void)?
        switch command {
        case .toggleRibbon:
            action = onToggleRibbon
        case .replay:
            action = onReplay
        }
        guard let action else { return }
        Task { @MainActor in
            action()
        }
    }

    private func registerHotkey(
        command: Command,
        keyCode: UInt32,
        modifiers: UInt32
    ) -> Bool {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(
            signature: OSType(0x4544_414D), // "EDAM"
            id: UInt32(command.rawValue)
        )
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &hotKeyRef
        )
        guard status == noErr, let ref = hotKeyRef else {
            return false
        }
        hotkeys.append(ref)
        return true
    }
}

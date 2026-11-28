import AppKit
import Carbon.HIToolbox

struct Shortcut: Equatable {
    let keyCode: Int
    let modifiers: Int
    let key: String

    static let hyper = cmdKey | optionKey | controlKey | shiftKey
    static let hyperL = Self(keyCode: kVK_ANSI_L, modifiers: hyper, key: "L")
    private static let storeKey = "shortcut"

    var label: String {
        if modifiers == Self.hyper { return "Hyper \(key)" }
        let symbols = [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
        return symbols.filter { modifiers & $0.0 != 0 }.map(\.1).joined() + key
    }

    init(keyCode: Int, modifiers: Int, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    init?(keyCode: Int, flags: NSEvent.ModifierFlags, characters: String?) {
        let pairs: [(NSEvent.ModifierFlags, Int)] = [(.command, cmdKey), (.option, optionKey), (.control, controlKey), (.shift, shiftKey)]
        let modifiers = pairs.filter { flags.contains($0.0) }.reduce(0) { $0 | $1.1 }
        let onlyShift = modifiers == 0 || modifiers == shiftKey
        guard !onlyShift else { return nil }
        let key = keyCode == kVK_Space ? "Space" : (characters ?? "").uppercased()
        guard !key.isEmpty, !key.contains(where: \.isNewline) else { return nil }
        self.init(keyCode: keyCode, modifiers: modifiers, key: key)
    }

    init?(event: NSEvent) {
        self.init(keyCode: Int(event.keyCode), flags: event.modifierFlags, characters: event.charactersIgnoringModifiers)
    }

    static func load(_ defaults: UserDefaults) -> Self {
        guard let saved = defaults.dictionary(forKey: storeKey),
              let code = saved["keyCode"] as? Int, let modifiers = saved["modifiers"] as? Int, let key = saved["key"] as? String
        else { return .hyperL }
        return Self(keyCode: code, modifiers: modifiers, key: key)
    }

    func save(_ defaults: UserDefaults) {
        defaults.set(["keyCode": keyCode, "modifiers": modifiers, "key": key], forKey: Self.storeKey)
    }
}

private let hotkeyPressed: EventHandlerUPP = { _, _, _ in
    MainActor.assumeIsolated { GlobalHotkey.shared.action() }
    return noErr
}

@MainActor
final class GlobalHotkey {
    static let shared = GlobalHotkey()
    var action: () -> Void = {}
    private var ref: EventHotKeyRef?

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), hotkeyPressed, 1, &spec, nil, nil)
    }

    @discardableResult
    func register(_ shortcut: Shortcut?) -> Bool {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        guard let shortcut else { return true }
        let id = EventHotKeyID(signature: OSType(0x4E4C_4D54), id: 1)
        return RegisterEventHotKey(UInt32(shortcut.keyCode), UInt32(shortcut.modifiers), id, GetApplicationEventTarget(), 0, &ref) == noErr
    }
}

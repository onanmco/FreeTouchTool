import AppKit
import ApplicationServices

struct Shortcut: Codable, Hashable {
    let code: CGKeyCode
    let flags: UInt64
    let label: String

    static let minimize = Shortcut(code: 46, flags: CGEventFlags.maskCommand.rawValue, label: "⌘ M")
}

enum Action: Codable, Hashable {
    case shortcut(Shortcut)
    case minimize, close, zoom

    var label: String {
        switch self {
        case .shortcut(let shortcut): shortcut.label
        case .minimize: "Minimize window"
        case .close: "Close window"
        case .zoom: "Zoom window"
        }
    }
}

struct Mapping: Codable, Equatable, Identifiable {
    var gesture: Gesture
    var action: Action
    var enabled = true
    var id: Gesture { gesture }
}

struct Preferences: Codable, Equatable {
    var mappings = [Mapping(gesture: .tap3, action: .shortcut(.minimize))]
    var sensitivity = 1.0
    var paused = false

    static func load() -> Preferences {
        guard let data = UserDefaults.standard.data(forKey: "preferences"),
              let saved = try? JSONDecoder().decode(Preferences.self, from: data) else {
            return Preferences()
        }
        return saved
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults.standard.set(data, forKey: "preferences")
    }
}

private func keyName(_ event: NSEvent) -> String {
    let special: [UInt16: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Esc", 76: "Enter",
        114: "Help", 115: "Home", 116: "Page Up", 117: "Forward Delete", 119: "End",
        121: "Page Down", 123: "←", 124: "→", 125: "↓", 126: "↑"
    ]
    if let name = special[event.keyCode] { return name }
    if let text = event.charactersIgnoringModifiers, let scalar = text.unicodeScalars.first {
        if (0xf704...0xf726).contains(scalar.value) { return "F\(scalar.value - 0xf703)" }
        if scalar.value >= 32 && scalar.value < 0xf700 { return text.uppercased() }
    }
    return "Key \(event.keyCode)"
}

func shortcut(from event: NSEvent) -> Shortcut {
    let keys: [(NSEvent.ModifierFlags, String)] = [
        (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"), (.function, "fn")
    ]
    var flags = NSEvent.ModifierFlags()
    var labels = [String]()
    for (flag, label) in keys where event.modifierFlags.contains(flag) {
        flags.insert(flag)
        if flag != .function || !(115...126).contains(event.keyCode) { labels.append(label) }
    }
    labels.append(keyName(event))
    return Shortcut(code: event.keyCode, flags: UInt64(flags.rawValue), label: labels.joined(separator: " "))
}

private func send(_ shortcut: Shortcut) -> Bool {
    let source = CGEventSource(stateID: .privateState)
    guard let down = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: false)
    else { return false }
    for event in [down, up] {
        event.flags = CGEventFlags(rawValue: shortcut.flags)
        event.post(tap: .cghidEventTap)
    }
    return true
}

private func element(_ parent: AXUIElement, _ attribute: String) -> AXUIElement? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(parent, attribute as CFString, &value) == .success,
          let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
    return (value as! AXUIElement)
}

private func windowAction(_ action: Action, pid: pid_t) -> Bool {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.5)
    guard let window = element(app, kAXFocusedWindowAttribute) else { return false }
    switch action {
    case .minimize:
        return AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString,
                                            kCFBooleanTrue) == .success
    case .close, .zoom:
        let key = action == .close ? kAXCloseButtonAttribute : kAXZoomButtonAttribute
        guard let button = element(window, key) else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    case .shortcut: return false
    }
}

private let actionQueue = DispatchQueue(label: "FreeTouchTool.actions")

@MainActor
func perform(_ action: Action, report: @escaping @MainActor (String) -> Void) {
    guard AXIsProcessTrusted() else {
        report("Allow Accessibility to run actions.")
        return
    }
    if case .shortcut(let shortcut) = action {
        report(send(shortcut) ? "Sent \(action.label)" : "Could not send shortcut.")
        return
    }
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else {
        report("No active application.")
        return
    }
    actionQueue.async {
        let ok = windowAction(action, pid: pid)
        DispatchQueue.main.async {
            report(ok ? action.label : "This window did not accept the action.")
        }
    }
}

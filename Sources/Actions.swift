import AppKit
import ApplicationServices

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
    guard let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier else {
        report("No active application.")
        return
    }
    // Accessibility calls targeting this process can enter AppKit directly
    // on the calling thread. Keep our own UI preview-only for every action.
    guard pid != ProcessInfo.processInfo.processIdentifier, !NSApp.isActive else {
        report("Preview only while Settings is active.")
        return
    }
    if case .shortcut(let shortcut) = action {
        guard CGPreflightPostEventAccess() else {
            report("Allow Accessibility to send shortcuts.")
            return
        }
        report(send(shortcut) ? "Sent \(action.label)" : "Could not send shortcut.")
        return
    }
    guard AXIsProcessTrusted() else {
        report("Allow Accessibility to control windows.")
        return
    }
    actionQueue.async {
        let ok = windowAction(action, pid: pid)
        DispatchQueue.main.async {
            report(ok ? action.label : "This window did not accept the action.")
        }
    }
}

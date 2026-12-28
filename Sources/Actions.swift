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

func keyboardEvents(_ shortcut: Shortcut) -> [CGEvent] {
    let source = CGEventSource(stateID: .privateState)
    guard let down = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: false)
    else { return [] }
    for event in [down, up] {
        event.flags = CGEventFlags(rawValue: shortcut.flags)
    }
    return [down, up]
}

@MainActor
func hasWindowAccess(_ app: NSRunningApplication) -> Bool {
    guard let id = app.bundleIdentifier else { return false }
    return windowAccess(for: id)
}

func windowAccess(for id: String) -> Bool {
    if #available(macOS 27.3, *) {
        guard !id.isEmpty else { return false }
        // A general trust check can succeed for a different app. Never prompt
        // on a gesture or assume that the last permission check is still valid.
        let key = kAXTrustedCheckOptionTargetBundleIdentifier as String
        return AXIsProcessTrustedWithOptions([key: id] as CFDictionary)
    }
    return AXIsProcessTrusted()
}

private enum WindowIssue: Error {
    case access(AXError)
    case focusChanged
}

private func element(_ parent: AXUIElement, _ attribute: String) throws(WindowIssue) -> AXUIElement {
    var value: CFTypeRef?
    let error = AXUIElementCopyAttributeValue(parent, attribute as CFString, &value)
    guard error == .success else { throw .access(error) }
    guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { throw .access(.noValue) }
    let result = value as! AXUIElement
    // The messaging timeout is specific to each element, including buttons.
    AXUIElementSetMessagingTimeout(result, 0.5)
    return result
}

private func describe(_ issue: WindowIssue, target: String) -> String {
    switch issue {
    case .focusChanged: return "Focus changed. Action cancelled."
    case .access(.apiDisabled): return "Window access denied for \(target)."
    case .access(.cannotComplete): return "\(target) did not respond. Result unknown."
    case .access(.invalidUIElement), .access(.noValue): return "No active window or control in \(target)."
    case .access(.attributeUnsupported), .access(.actionUnsupported), .access(.notImplemented):
        return "\(target) does not support this action."
    case .access(let error): return "\(target) window error (\(error.rawValue))."
    }
}

func focusMatches(_ pid: pid_t, front: pid_t?, sameWindow: Bool) -> Bool {
    pid == front && sameWindow
}

private func windowAction(_ action: Action, pid: pid_t) throws(WindowIssue) -> String {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.5)
    let window = try element(app, kAXFocusedWindowAttribute)
    let button: AXUIElement?
    switch action {
    case .minimize: button = nil
    case .close: button = try element(window, kAXCloseButtonAttribute)
    case .zoom: button = try element(window, kAXZoomButtonAttribute)
    case .shortcut: throw .access(.actionUnsupported)
    }

    // Don't act on another window if focus changed while resolving controls.
    let current = try element(app, kAXFocusedWindowAttribute)
    guard focusMatches(pid, front: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                       sameWindow: CFEqual(current, window))
    else { throw .focusChanged }

    // A timeout may mean the request already took effect. Never retry a press.
    if let button {
        let error = AXUIElementPerformAction(button, kAXPressAction as CFString)
        guard error == .success else { throw .access(error) }
    } else {
        let attribute = kAXMinimizedAttribute as CFString
        let error = AXUIElementSetAttributeValue(window, attribute, kCFBooleanTrue)
        guard error == .success else { throw .access(error) }
        var state: CFTypeRef?
        if AXUIElementCopyAttributeValue(window, attribute, &state) == .success,
           state as? Bool == true { return "Window minimized." }
    }
    return "\(action.label) requested."
}

private let actionQueue = DispatchQueue(label: "FreeTouchTool.actions")

func actionBlock(_ action: Action, settingsActive: Bool, targetActive: Bool,
                 access: () -> Bool, name: String) -> String? {
    if settingsActive { return "Preview only while Settings is active." }
    if !targetActive { return "Focus changed. Action cancelled." }
    guard !access() else { return nil }
    if case .shortcut = action { return "Shortcut access unavailable for \(name)." }
    return "No window access for \(name)."
}

@MainActor
func perform(_ action: Action, report: @escaping @MainActor (String) -> Void) {
    guard let target = NSWorkspace.shared.frontmostApplication else {
        report("No active application.")
        return
    }
    let pid = target.processIdentifier
    let name = target.localizedName ?? "this app"
    if let reason = actionBlock(action, settingsActive: pid == getpid() || NSApp.isActive,
                                targetActive: target.isActive && !target.isTerminated, access: {
        if case .shortcut = action { return CGPreflightPostEventAccess() }
        return hasWindowAccess(target)
    }, name: name) {
        report(reason)
        return
    }
    if case .shortcut(let shortcut) = action {
        let events = keyboardEvents(shortcut)
        guard target.isActive, !target.isTerminated else {
            report("Focus changed. Action cancelled.")
            return
        }
        for event in events { event.postToPid(pid) }
        report(events.isEmpty ? "Could not send shortcut." : "\(action.label) requested in \(name).")
        return
    }
    actionQueue.async {
        let message: String
        do throws(WindowIssue) {
            message = try windowAction(action, pid: pid)
        } catch {
            message = describe(error, target: name)
        }
        DispatchQueue.main.async { report(message) }
    }
}

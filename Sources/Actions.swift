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

private func send(_ shortcut: Shortcut, to pid: pid_t) -> Bool {
    let source = CGEventSource(stateID: .privateState)
    guard let down = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: true),
          let up = CGEvent(keyboardEventSource: source, virtualKey: shortcut.code, keyDown: false)
    else { return false }
    for event in [down, up] {
        event.flags = CGEventFlags(rawValue: shortcut.flags)
        event.postToPid(pid)
    }
    return true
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

// Capture the selected window for a countdown. Never borrow another
// application's permission if this target is unavailable.
@MainActor
func trialWindow(_ app: NSRunningApplication) -> AXUIElement? {
    guard app.processIdentifier != getpid(), hasWindowAccess(app) else { return nil }
    let source = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(source, 0.3)
    return try? element(source, kAXFocusedWindowAttribute)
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

// AXUIElement is a Core Foundation handle. Only the serial action queue
// uses this captured reference after the main thread hands it off.
private struct WindowLock: @unchecked Sendable {
    let element: AXUIElement?
}

private func windowAction(_ action: Action, pid: pid_t, lock: WindowLock) throws(WindowIssue) -> String {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.5)
    let window = try element(app, kAXFocusedWindowAttribute)
    if let locked = lock.element, !CFEqual(locked, window) { throw .focusChanged }
    let button: AXUIElement?
    switch action {
    case .minimize: button = nil
    case .close: button = try element(window, kAXCloseButtonAttribute)
    case .zoom: button = try element(window, kAXZoomButtonAttribute)
    case .shortcut: throw .access(.actionUnsupported)
    }

    // Don't act on another window if focus changed while resolving controls.
    let current = try element(app, kAXFocusedWindowAttribute)
    guard CFEqual(current, window), NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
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

@MainActor
func perform(_ action: Action, expectedTarget: NSRunningApplication? = nil,
             expectedWindow: AXUIElement? = nil,
             report: @escaping @MainActor (String) -> Void) {
    guard let target = NSWorkspace.shared.frontmostApplication else {
        report("No active application.")
        return
    }
    if let expectedTarget, expectedTarget != target || !expectedTarget.isActive {
        report("Focus changed. Action cancelled.")
        return
    }
    let pid = target.processIdentifier
    // Calls targeting our process can enter AppKit on the calling thread.
    // A test sheet can still appear active while the chosen app is in front.
    // Only the locked target may run during an explicit trial.
    guard pid != getpid(), expectedTarget != nil || !NSApp.isActive else {
        report("Preview only while Settings is active.")
        return
    }
    let name = target.localizedName ?? "this app"
    if case .shortcut(let shortcut) = action {
        guard CGPreflightPostEventAccess() else {
            report("Shortcut access unavailable for \(name).")
            return
        }
        guard target.isActive, !target.isTerminated else {
            report("Focus changed. Action cancelled.")
            return
        }
        report(send(shortcut, to: pid) ? "\(action.label) requested in \(name)." : "Could not send shortcut.")
        return
    }
    guard hasWindowAccess(target) else {
        report("No window access for \(name).")
        return
    }
    let lock = WindowLock(element: expectedWindow)
    actionQueue.async {
        let message: String
        do throws(WindowIssue) {
            message = try windowAction(action, pid: pid, lock: lock)
        } catch {
            message = describe(error, target: name)
        }
        DispatchQueue.main.async { report(message) }
    }
}

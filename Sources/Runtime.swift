import AppKit
import Combine

enum DeviceStatus: Equatable {
    case connecting, listening, paused, error(String)

    var label: String {
        switch self {
        case .connecting: "Connecting"
        case .listening: "Listening"
        case .paused: "Paused"
        case .error: "Disconnected"
        }
    }
}

struct Preview {
    var fingers: [Contact] = []
    var lastGesture: Gesture?
    var outcome = ""
    var count = 0
}

@MainActor let preferences = CurrentValueSubject<Preferences, Never>(.load())
@MainActor let status = CurrentValueSubject<DeviceStatus, Never>(.connecting)
@MainActor let preview = CurrentValueSubject<Preview, Never>(Preview())
@MainActor private var recognition = Recognition()
@MainActor private var expiry: DispatchWorkItem?
@MainActor private var disconnect: (() -> Void)?
@MainActor private var retry: DispatchWorkItem?
@MainActor private var lastUpdate = -Double.infinity
@MainActor private var observers: [NSObjectProtocol] = []
@MainActor private var editing = false

@MainActor
private func resetRecognition() {
    expiry?.cancel()
    expiry = nil
    recognition = Recognition()
    preview.value.fingers = []
    lastUpdate = -.infinity
}

@MainActor
func setEditing(_ active: Bool) {
    editing = active
    resetRecognition()
}

@MainActor
func updatePreferences(_ change: (inout Preferences) -> Void) {
    var value = preferences.value
    change(&value)
    let changedPause = value.paused != preferences.value.paused
    preferences.send(value)
    value.save()
    resetRecognition()
    if changedPause { reconnect() }
}

@MainActor
private func handle(_ gesture: Gesture) {
    guard !editing, !preferences.value.paused else { return }
    var info = preview.value
    info.lastGesture = gesture
    info.count += 1
    let mapping = preferences.value.mappings.first { $0.gesture == gesture }
    info.outcome = mapping == nil ? "No action assigned" : (mapping?.enabled == true ? "Checking action…" : "Disabled")
    preview.send(info)
    guard let mapping, mapping.enabled else { return }
    let count = info.count
    perform(mapping.action) { result in
        if preview.value.count == count { preview.value.outcome = result }
    }
}

@MainActor
func receive(_ frame: Frame) {
    guard !editing, status.value == .listening else { return }
    if !preview.value.fingers.isEmpty && frame.contacts.isEmpty {
        preview.value.fingers = []
    } else if settingsVisible(), frame.contacts.count != preview.value.fingers.count ||
                frame.time - lastUpdate >= 1.0 / 30 {
        preview.value.fingers = frame.contacts
        lastUpdate = frame.time
    }
    let oldTime = recognition.pending?.time
    let prefs = preferences.value
    let events = recognize(frame, state: &recognition, sensitivity: prefs.sensitivity,
                           enabled: Set(prefs.mappings.filter(\.enabled).map(\.gesture)))
    for gesture in events { handle(gesture) }
    if oldTime != recognition.pending?.time {
        expiry?.cancel()
        if recognition.pending != nil {
            let original = NSWorkspace.shared.frontmostApplication
            let task = DispatchWorkItem {
                if let single = expireTap(&recognition),
                   original == NSWorkspace.shared.frontmostApplication { handle(single) }
            }
            expiry = task
            DispatchQueue.main.asyncAfter(deadline: .now() + doubleInterval, execute: task)
        }
    }
}

@MainActor
private func suspendInput() {
    retry?.cancel()
    disconnect?()
    disconnect = nil
    resetRecognition()
    status.send(preferences.value.paused ? .paused : .connecting)
}

@MainActor
func reconnect() {
    suspendInput()
    guard !preferences.value.paused else { return }
    do {
        disconnect = try startTrackpad(receive)
        status.send(.listening)
    } catch {
        status.send(.error(error.localizedDescription))
        let task = DispatchWorkItem { reconnect() }
        retry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: task)
    }
}

@MainActor
func launch() {
    let center = NSWorkspace.shared.notificationCenter
    // A delayed single tap must not run in a newly activated application.
    observers.append(center.addObserver(forName: NSWorkspace.didActivateApplicationNotification,
                                        object: nil, queue: .main) { _ in
        MainActor.assumeIsolated {
            expiry?.cancel()
            expiry = nil
            recognition.pending = nil
            if recognition.sequence != nil { recognition.consumed = true }
        }
    })
    observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil,
                                        queue: .main) { _ in
        MainActor.assumeIsolated { suspendInput() }
    })
    observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                        queue: .main) { _ in
        MainActor.assumeIsolated {
            let task = DispatchWorkItem { reconnect() }
            retry = task
            DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: task)
        }
    })
    observers.append(NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
    ) { _ in MainActor.assumeIsolated { suspendInput() } })
    observers.append(NotificationCenter.default.addObserver(
        forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { _ in
        MainActor.assumeIsolated {
            if !settingsVisible() { showSettings() }
        }
    })
    reconnect()
    if !Preferences.storage.bool(forKey: "openedSettings") || CommandLine.arguments.contains("--settings") {
        showSettings()
    }
}

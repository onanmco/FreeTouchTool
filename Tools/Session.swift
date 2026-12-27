import AppKit

// The command-line session uses the app's runtime with a log in place of
// event delivery. Its private notification center cannot put the Mac to sleep.
@MainActor func settingsVisible() -> Bool { true }
@MainActor func showSettings() {}
@MainActor func perform(_ action: Action, report: @escaping @MainActor (String) -> Void) {
    print("Requested \(action.label)")
    report("Simulated")
}

@MainActor
private func tap(_ time: Double, count: Int = 3) {
    let fingers = (1...count).map { Contact(id: Int32($0), x: Double($0) * 0.2, y: 0.6) }
    receive(Frame(time: time, contacts: fingers))
    print("Preview: \(preview.value.fingers.count) contacts")
    receive(Frame(time: time + 0.08, contacts: []))
}

@MainActor
private func wake() {
    let center = NSWorkspace.shared.notificationCenter
    center.post(name: NSWorkspace.willSleepNotification, object: nil)
    print("Simulated sleep: \(status.value.label)")
    center.post(name: NSWorkspace.didWakeNotification, object: nil)
    RunLoop.main.run(until: Date().addingTimeInterval(1.25))
    print("Simulated wake: \(status.value.label)")
}

@main
struct Session {
    @MainActor static func main() {
        preferences.send(Preferences())
        launch()
        print("Default: \(status.value.label)")
        tap(1)
        print("Disabled four-finger tap")
        updatePreferences { $0.mappings.append(Mapping(gesture: .tap4, action: .close, enabled: false)) }
        tap(2, count: 4)
        print(preview.value.outcome)
        updatePreferences { $0.paused = true }
        print(status.value.label)
        tap(3)
        wake()
        updatePreferences { $0.paused = false }
        print("Resumed: \(status.value.label)")
        wake()
        tap(4)
        updatePreferences { $0.mappings.append(Mapping(gesture: .double3, action: .zoom)) }
        print("Double tap")
        tap(5)
        tap(5.20)
        print("Single tap")
        tap(6)
        print("Waiting for double tap interval")
        RunLoop.main.run(until: Date().addingTimeInterval(0.45))
        print("Switch apps before expiry")
        tap(7)
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didActivateApplicationNotification,
                                                   object: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.45))
        print("End switch")
        NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: nil)
    }
}

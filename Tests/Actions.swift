import AppKit
import Testing
@testable import GestureCore

@Test func isolatedPreferences() throws {
    let name = "local.freetouchtool.tests." + UUID().uuidString
    let store = try #require(UserDefaults(suiteName: name))
    defer { store.removePersistentDomain(forName: name) }
    var prefs = Preferences.load(from: store)
    #expect(prefs.mappings == [Mapping(gesture: .tap3, action: .shortcut(.minimize))])
    #expect(!prefs.paused && prefs.sensitivity == 1)
    prefs.put(Mapping(gesture: .down3, action: .minimize))
    prefs.put(Mapping(gesture: .down3, action: .zoom))
    prefs.put(Mapping(gesture: .tap3, action: .close), replacing: .down3)
    #expect(prefs.mappings.count == 2)
    #expect(prefs.action(for: .down3) == .minimize)
    prefs.put(Mapping(gesture: .up4, action: .close, enabled: false), replacing: .down3)
    #expect(prefs.action(for: .down3) == nil)
    #expect(prefs.action(for: .up4) == nil)
    #expect(prefs.mappings.last?.action == .close)
    prefs.sensitivity = 1.2
    prefs.paused = true
    prefs.save(to: store)
    #expect(Preferences.load(from: store) == prefs)
    store.set(Data([0]), forKey: "preferences")
    #expect(Preferences.load(from: store) == Preferences())
}

@Test func focusAndAccess() {
    for action in [Action.close, .minimize, .zoom, .shortcut(.minimize)] {
        func blocked(settings: Bool = false, active: Bool = true, allowed: Bool = true) -> Bool {
            actionBlock(action, settingsActive: settings, targetActive: active,
                        access: { allowed }, name: "TextEdit") != nil
        }
        #expect(!blocked())
        #expect(blocked(settings: true))
        #expect(blocked(active: false))
        #expect(blocked(allowed: false))
    }
    #expect(focusMatches(1, front: 1, sameWindow: true))
    #expect(!focusMatches(1, front: 2, sameWindow: true))
    #expect(!focusMatches(1, front: 1, sameWindow: false))
    var state = Recognition(sequence: TouchSequence(start: 1), pending: (.tap3, 1, true))
    cancelOnFocusChange(&state)
    #expect(state.consumed)
    #expect(expireTap(&state) == nil)
}

@MainActor @Test func recordingAndPlayback() throws {
    let flags: NSEvent.ModifierFlags = [.command, .control, .shift, .option]
    let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero,
        modifierFlags: flags.union(.capsLock), timestamp: 1, windowNumber: 0, context: nil,
        characters: "F", charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3))
    let key = shortcut(from: event)
    #expect(key == Shortcut(code: 3, flags: UInt64(flags.rawValue), label: "⌃ ⌥ ⇧ ⌘ F"))
    let events = keyboardEvents(key)
    #expect(events.map(\.type) == [.keyDown, .keyUp])
    for event in events {
        #expect(event.flags.rawValue == key.flags)
        #expect(event.getIntegerValueField(.keyboardEventKeycode) == 3)
    }
}

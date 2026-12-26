import ServiceManagement
import SwiftUI

@MainActor private var settingsWindow: NSWindow?

@MainActor
func settingsVisible() -> Bool {
    settingsWindow?.isVisible == true && settingsWindow?.isMiniaturized == false
}

@MainActor
func showSettings() {
    if settingsWindow == nil {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView()))
        window.title = "FreeTouchTool"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 820, height: 530))
        window.center()
        window.setFrameAutosaveName("FreeTouchToolSettings")
        settingsWindow = window
    }
    NSApp.activate(ignoringOtherApps: true)
    settingsWindow?.makeKeyAndOrderFront(nil)
    UserDefaults.standard.set(true, forKey: "openedSettings")
}

@MainActor
private func setLogin(_ enabled: Bool) {
    do {
        if enabled {
            try SMAppService.mainApp.register()
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } else {
            try SMAppService.mainApp.unregister()
        }
    } catch {
        let alert = NSAlert(error: error)
        alert.informativeText += "\nMove FreeTouchTool to Applications and check Login Items in System Settings."
        alert.runModal()
    }
}

@main
struct FreeTouchTool: App {
    @ViewState private var paused = preferences.value.paused

    init() {
        DispatchQueue.main.async { launch() }
    }

    var body: some Scene {
        MenuBarExtra {
            Button("Settings…") { showSettings() }.keyboardShortcut(",")
            Divider()
            Button(paused ? "Resume Gestures" : "Pause Gestures") {
                updatePreferences { $0.paused.toggle() }
                paused = preferences.value.paused
            }
            Toggle("Launch at Login", isOn: Binding(
                get: { [.enabled, .requiresApproval].contains(SMAppService.mainApp.status) },
                set: setLogin
            ))
            Divider()
            Button("Quit FreeTouchTool") { NSApp.terminate(nil) }.keyboardShortcut("q")
        } label: {
            Label("FreeTouchTool", systemImage: paused ? "pause.circle" : "hand.tap")
                .onReceive(preferences) { paused = $0.paused }
        }
    }
}

// Use the property wrapper when building with Command Line Tools, which
// may ship the State macro declaration without SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

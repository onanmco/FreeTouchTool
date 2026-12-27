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
        if Preferences.storage === UserDefaults.standard {
            window.setFrameAutosaveName("FreeTouchToolSettings")
        }
        settingsWindow = window
    }
    settingsWindow?.deminiaturize(nil)
    NSApp.activate(ignoringOtherApps: true)
    settingsWindow?.makeKeyAndOrderFront(nil)
    Preferences.storage.set(true, forKey: "openedSettings")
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

struct GestureControls: View {
    @ViewState private var paused = preferences.value.paused
    @ViewState private var login = false

    private static func loginEnabled() -> Bool {
        [.enabled, .requiresApproval].contains(SMAppService.mainApp.status)
    }

    var body: some View {
        Button(paused ? "Resume Gestures" : "Pause Gestures") {
            updatePreferences { $0.paused.toggle() }
        }
        .onReceive(preferences) { paused = $0.paused }
        Toggle("Launch at Login", isOn: Binding(
            get: { login },
            set: { enabled in
                setLogin(enabled)
                login = Self.loginEnabled()
            }
        ))
        .onAppear { login = Self.loginEnabled() }
        Divider()
        Button("Quit FreeTouchTool") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}

// Reopening an already active menu bar app does not change activation.
// Route the system reopen event to the same window as the Settings menu.
extension NSApplication {
    @objc fileprivate func freeTouchToolReopen(_ event: NSAppleEventDescriptor,
                                               reply: NSAppleEventDescriptor) {
        showSettings()
    }
}

@MainActor
private func registerReopen() {
    NSAppleEventManager.shared().setEventHandler(
        NSApplication.shared, andSelector: #selector(NSApplication.freeTouchToolReopen(_:reply:)),
        forEventClass: AEEventClass(kCoreEventClass), andEventID: AEEventID(kAEReopenApplication)
    )
}

@main
struct FreeTouchTool: App {
    @ViewState private var paused = preferences.value.paused

    init() {
        #if PREVIEW_CHECK
        DispatchQueue.main.async { runPreviewCheck() }
        #else
        DispatchQueue.main.async { registerReopen(); launch() }
        #endif
    }

    var body: some Scene {
        MenuBarExtra {
            Button("Settings…") { showSettings() }.keyboardShortcut(",")
            Divider()
            GestureControls()
        } label: {
            Label("FreeTouchTool", systemImage: paused ? "pause.circle" : "hand.tap")
                .onReceive(preferences) { paused = $0.paused }
        }
    }
}

// Use the property wrapper when building with Command Line Tools, which
// may ship the State macro declaration without SwiftUIMacros.
typealias ViewState<Value> = SwiftUI.State<Value>

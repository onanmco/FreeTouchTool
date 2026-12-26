import AppKit

// This build has a separate bundle ID and does not start the physical trackpad.
// Each space press replays the reported swipe against the focused Settings window.
@MainActor
func runPreviewCheck() {
    preferences.send(Preferences(mappings: [Mapping(gesture: .down3, action: .minimize)]))
    status.send(.listening)
    showSettings()
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
        guard event.keyCode == 49, !event.isARepeat, NSApp.keyWindow?.title == "FreeTouchTool",
              NSWorkspace.shared.frontmostApplication?.processIdentifier == getpid() else {
            return event
        }
        for step in 0...6 {
            let fingers = (1...3).map {
                Contact(id: Int32($0), x: Double($0) * 0.2, y: 0.75 - Double(step) * 0.05)
            }
            receive(Frame(time: event.timestamp + Double(step) * 0.015, contacts: fingers))
        }
        receive(Frame(time: event.timestamp + 0.11, contacts: []))
        print("Swipe \(preview.value.count): \(preview.value.lastGesture?.rawValue ?? "none") — \(preview.value.outcome)")
        fflush(nil)
        return nil
    }
}

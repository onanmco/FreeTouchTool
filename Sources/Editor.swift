import SwiftUI

struct Draft: Identifiable {
    let id = UUID()
    let original: Gesture?
    var mapping: Mapping
}

struct Editor: View {
    let original: Gesture?
    @ViewState var mapping: Mapping
    @ViewState private var recording = false
    @ViewState private var monitor: Any?
    @ViewState private var recorded: Shortcut?
    #if DEVELOPMENT
    @ViewState private var selectedPID: pid_t = 0
    @ViewState private var selectedWindow: AXUIElement?
    @ViewState private var remaining = 0
    @ViewState private var target: NSRunningApplication?
    @ViewState private var result = ""
    @ViewState private var trial: Task<Void, Never>?
    #endif
    @Environment(\.dismiss) private var dismiss
    private var choices: [Gesture] {
        Gesture.allCases.filter { item in
            original == item || !preferences.value.mappings.contains { $0.gesture == item }
        }
    }

    private var isShortcut: Bool {
        if case .shortcut = mapping.action { return true }
        return false
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recording = false
    }

    private func record() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard !event.isARepeat else { return nil }
            let key = shortcut(from: event)
            recorded = key
            mapping.action = .shortcut(key)
            stopRecording()
            return nil
        }
    }

    #if DEVELOPMENT
    private func cancelTrial() {
        trial?.cancel()
        trial = nil
        remaining = 0
        target = nil
        selectedWindow = nil
        result = "Test cancelled."
    }

    private func lockTarget(_ app: NSRunningApplication) {
        if let target {
            if target != app { cancelTrial() }
        } else if app.processIdentifier != getpid() {
            guard selectedPID == 0 || selectedPID == app.processIdentifier else {
                cancelTrial()
                return
            }
            target = app
            selectedWindow = trialWindow(app)
        }
    }

    private func startTrial() {
        let action = mapping.action
        result = ""
        remaining = 12
        target = nil
        selectedWindow = nil
        trial = Task { @MainActor in
            if selectedPID != 0 {
                guard let chosen = NSRunningApplication(processIdentifier: selectedPID) else {
                    cancelTrial()
                    return
                }
                NSApp.yieldActivation(to: chosen)
                chosen.activate()
            }
            for second in (1...12).reversed() {
                remaining = second
                // An accessory sheet can have keyboard focus while another
                // process is still frontmost. Manual selection requires a
                // new activation notification after Test Action was pressed.
                if selectedPID != 0, target == nil,
                   let front = NSWorkspace.shared.frontmostApplication,
                   front.processIdentifier == selectedPID {
                    lockTarget(front)
                }
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            guard !Task.isCancelled else { return }
            guard let target else {
                cancelTrial()
                result = "No target selected."
                return
            }
            guard !preferences.value.paused,
                  !target.isTerminated, target.isActive,
                  NSWorkspace.shared.frontmostApplication == target else {
                cancelTrial()
                return
            }
            if hasWindowAccess(target) {
                guard let selectedWindow, let current = trialWindow(target),
                      CFEqual(selectedWindow, current) else {
                    cancelTrial()
                    result = "Window changed or unavailable. Test cancelled."
                    return
                }
            } else if case .shortcut = action, CGPreflightPostEventAccess() {
                cancelTrial()
                result = "Cannot verify the target window. Test cancelled."
                return
            }
            let lockedWindow = selectedWindow
            remaining = 0
            self.target = nil
            selectedWindow = nil
            result = "Checking action…"
            perform(action, expectedTarget: target, expectedWindow: lockedWindow) { message in
                result = message
                trial = nil
            }
        }
    }
    #endif
    private func save() {
        updatePreferences { value in
            if let index = value.mappings.firstIndex(where: { $0.gesture == original }) {
                value.mappings[index] = mapping
            } else {
                value.mappings.append(mapping)
            }
        }
        dismiss()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(original == nil ? "Add gesture" : "Edit gesture").font(.title2.bold())
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 14) {
                GridRow {
                    Text("Gesture")
                    Picker("Gesture", selection: $mapping.gesture) {
                        ForEach(choices) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().disabled(recording)
                }
                GridRow {
                    Text("Action")
                    Picker("Action", selection: $mapping.action) {
                        Text("Keyboard shortcut").tag(Action.shortcut(recorded ?? .minimize))
                        Text("Minimize window").tag(Action.minimize)
                        Text("Close window").tag(Action.close)
                        Text("Zoom window").tag(Action.zoom)
                    }.labelsHidden().disabled(recording)
                }
                if isShortcut {
                    GridRow {
                        Text("Shortcut")
                        HStack {
                            Text(recording ? "Press keys…" : mapping.action.label)
                                .font(.system(.body, design: .rounded).weight(.medium))
                                .lineLimit(1)
                            Spacer()
                            Button(recording ? "Stop" : "Record") {
                                if recording { stopRecording() } else { record() }
                            }
                        }
                    }
                }
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    Toggle("Enabled", isOn: $mapping.enabled)
                }
            }
            #if DEVELOPMENT
            .disabled(trial != nil)
            #endif
            #if DEVELOPMENT
            Picker("Test in", selection: $selectedPID) {
                Text("Switch manually").tag(pid_t(0))
                ForEach(NSWorkspace.shared.runningApplications.filter {
                    $0.activationPolicy == .regular && $0.processIdentifier != getpid()
                }, id: \.processIdentifier) { app in
                    Text(app.localizedName ?? "Application").tag(app.processIdentifier)
                }
            }.disabled(recording || trial != nil)
            HStack {
                Button(remaining > 0 ? "Stop Test" : "Test Action") {
                    if remaining > 0 { cancelTrial() } else { startTrial() }
                }
                .disabled(recording || !mapping.enabled || preferences.value.paused ||
                          (trial != nil && remaining == 0))
                if remaining > 0 {
                    Text("\(remaining)s · " + (target?.localizedName ?? "Switch to the target window now."))
                } else {
                    Text(result.isEmpty ? "Runs the selected action after 12 seconds." : result)
                }
            }.font(.callout).fixedSize(horizontal: false, vertical: true)
            #endif
            Label("May conflict with \(mapping.gesture.conflict). Check Trackpad in System Settings.",
                  systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
                    .disabled(recording)
                    #if DEVELOPMENT
                    .disabled(trial != nil)
                    #endif
            }
        }
        .padding(24).frame(width: 420)
        .onAppear {
            setEditing(true)
            if case .shortcut(let key) = mapping.action { recorded = key }
        }
        #if DEVELOPMENT
        .onChange(of: selectedPID) { result = "" }
        .onChange(of: mapping) { result = "" }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { note in
            guard remaining > 0,
                  let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            lockTarget(app)
        }
        #endif
        .onDisappear {
            #if DEVELOPMENT
            cancelTrial()
            #endif
            stopRecording()
            setEditing(false)
        }
    }
}

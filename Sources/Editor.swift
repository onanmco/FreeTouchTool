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
            Label("May conflict with \(mapping.gesture.conflict). Check Trackpad in System Settings.",
                  systemImage: "exclamationmark.triangle")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction).disabled(recording)
            }
        }
        .padding(24).frame(width: 420)
        .onAppear {
            setEditing(true)
            if case .shortcut(let key) = mapping.action { recorded = key }
        }
        .onDisappear { stopRecording(); setEditing(false) }
    }
}

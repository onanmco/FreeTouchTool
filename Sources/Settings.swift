import SwiftUI

private struct TrackpadView: View {
    @ViewState private var info = preview.value
    @ViewState private var device = status.value

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Live preview").font(.headline)
                Spacer()
                Circle().fill(device == .listening ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Menu(device.label) { GestureControls() }
                    .menuStyle(.borderlessButton).fixedSize().font(.callout)
                    .help("Pause or resume gestures, launch at login, or quit")
            }
            ZStack {
                RoundedRectangle(cornerRadius: 15)
                    .fill(.quaternary.opacity(0.6))
                    .overlay(RoundedRectangle(cornerRadius: 15).stroke(.tertiary, lineWidth: 1))
                if info.fingers.isEmpty {
                    if case .error(let message) = device {
                        VStack {
                            Text(message).multilineTextAlignment(.center).font(.callout)
                            Button("Retry", action: reconnect)
                        }.padding()
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: device == .paused ? "pause.circle" : "hand.tap")
                                .font(.system(size: 28, weight: .light))
                            Text(device == .paused ? "Gestures paused" : "Touch your trackpad")
                                .font(.callout)
                        }.foregroundStyle(.secondary)
                    }
                }
                GeometryReader { proxy in
                    ForEach(info.fingers, id: \.id) { finger in
                        Circle().fill(Color.accentColor.gradient)
                            .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 2))
                            .frame(width: 19, height: 19)
                            .position(x: finger.x * proxy.size.width, y: (1 - finger.y) * proxy.size.height)
                    }
                }.padding(10)
            }.aspectRatio(1.52, contentMode: .fit)
            VStack(alignment: .leading, spacing: 4) {
                Text(info.lastGesture?.rawValue ?? "No gesture yet").fontWeight(.medium)
                Text(info.count == 0 ? "Preview only while Settings is active." : info.outcome)
                    .help(info.outcome)
                    .foregroundStyle(.secondary).font(.callout).lineLimit(2)
            }
            .frame(minHeight: 48, alignment: .top)
        }
        .onReceive(preview) { info = $0 }
        .onReceive(status) { device = $0 }
    }
}

struct SettingsView: View {
    @ViewState private var prefs = preferences.value
    @ViewState private var trusted = false
    @ViewState private var keyboard = false
    @ViewState private var textEdit = false

    private func refreshAccess() {
        textEdit = windowAccess(for: "com.apple.TextEdit")
        trusted = AXIsProcessTrusted() || textEdit
        keyboard = CGPreflightPostEventAccess()
    }
    @ViewState private var draft: Draft?
    @ViewState private var removing: Mapping?

    private var accessWarning: String? {
        let actions = prefs.mappings.filter(\.enabled).map(\.action)
        let needsKeys = actions.contains { if case .shortcut = $0 { true } else { false } }
        let needsWindows = actions.contains { if case .shortcut = $0 { false } else { true } }
        switch (needsWindows && !trusted, needsKeys && !keyboard) {
        case (true, true): return "Window and shortcut access unavailable"
        case (true, false): return "Window access unavailable"
        case (false, true): return "Shortcut access unavailable"
        default: return nil
        }
    }

    private var unused: Gesture? {
        Gesture.allCases.first { gesture in !prefs.mappings.contains { $0.gesture == gesture } }
    }

    private func requestAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func row(_ item: Mapping) -> some View {
        HStack(spacing: 8) {
            Text(item.gesture.rawValue).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            Text(item.action.label).lineLimit(1).help(item.action.label)
                .frame(width: 134, alignment: .leading)
            Toggle("Enable \(item.gesture.rawValue)", isOn: Binding(
                get: { item.enabled },
                set: { enabled in
                    updatePreferences { value in
                        if let i = value.mappings.firstIndex(where: { $0.id == item.id }) {
                            value.mappings[i].enabled = enabled
                        }
                    }
                }
            )).labelsHidden().toggleStyle(.switch).controlSize(.small).frame(width: 54)
            Menu {
                Button("Edit…") { draft = Draft(original: item.gesture, mapping: item) }
                Button("Remove…", role: .destructive) { removing = item }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3)
            }
            .menuStyle(.borderlessButton).menuIndicator(.hidden)
            .frame(width: 24).help("Edit or remove \(item.gesture.rawValue)")
        }
        .padding(.horizontal, 12).frame(height: 44)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { draft = Draft(original: item.gesture, mapping: item) }
    }

    private var list: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Gesture").frame(maxWidth: .infinity, alignment: .leading)
                Text("Action").frame(width: 134, alignment: .leading)
                Text("Enabled").frame(width: 54)
                Spacer().frame(width: 24)
            }.padding(.horizontal, 12).frame(height: 32)
                .font(.callout.weight(.medium)).foregroundStyle(.secondary)
                .background(.quaternary.opacity(0.5))
            Divider()
            if prefs.mappings.isEmpty {
                ContentUnavailableView("No gestures", systemImage: "hand.tap",
                                       description: Text("Add a gesture to get started."))
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(prefs.mappings) { item in
                            row(item)
                            Divider().padding(.horizontal, 12)
                        }
                    }
                }
            }
        }
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.separator))
    }

    var body: some View {
        VStack(spacing: 0) {
            if Preferences.storage !== UserDefaults.standard {
                Text("Test profile   •   TextEdit windows: \(textEdit ? "allowed" : "unavailable")   •   Shortcuts: \(keyboard ? "allowed" : "unavailable")")
                    .font(.callout).padding(8)
                Divider()
            } else if let accessWarning {
                HStack(spacing: 12) {
                    Image(systemName: "lock.shield").font(.title2).foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(accessWarning).fontWeight(.medium)
                        Text("If you just allowed access, quit and reopen FreeTouchTool.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Open System Settings…", action: requestAccess)
                }.padding(.horizontal, 22).padding(.vertical, 12)
                    .background(.orange.opacity(0.08))
                Divider()
            }
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Gestures").font(.title2.bold())
                        Spacer()
                        Button {
                            if let unused {
                                draft = Draft(original: nil, mapping: Mapping(gesture: unused, action: .minimize))
                            }
                        } label: { Label("Add Gesture", systemImage: "plus") }
                        .buttonStyle(.borderedProminent).disabled(unused == nil)
                    }
                    list
                    Label("If macOS also uses a gesture, check System Settings → Trackpad.",
                          systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
                }.padding(22)
                Divider()
                VStack(alignment: .leading, spacing: 16) {
                    TrackpadView()
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Sensitivity").font(.headline)
                        Slider(value: Binding(get: { prefs.sensitivity },
                                              set: { value in updatePreferences { $0.sensitivity = value } }),
                               in: 0.7...1.3, step: 0.05)
                            .accessibilityLabel("Gesture sensitivity")
                        HStack {
                            Text("Low")
                            Spacer()
                            Button("Reset") { updatePreferences { $0.sensitivity = 1 } }
                                .buttonStyle(.link).disabled(abs(prefs.sensitivity - 1) < 0.001)
                            Spacer()
                            Text("High")
                        }.font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }.frame(width: 228).padding(22)
            }
        }
        .frame(minWidth: 790, minHeight: 500)
        .onAppear(perform: refreshAccess)
        .onReceive(preferences) { prefs = $0 }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshAccess()
        }
        .sheet(item: $draft) { Editor(original: $0.original, mapping: $0.mapping) }
        .alert("Remove gesture?", isPresented: Binding(get: { removing != nil },
                                                     set: { if !$0 { removing = nil } }),
               presenting: removing) { item in
            Button("Remove", role: .destructive) {
                updatePreferences { value in value.mappings.removeAll { $0.id == item.id } }
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in Text("Remove \(item.gesture.rawValue.lowercased()) from your mappings?") }
    }
}

import SwiftUI

typealias ViewState<Value> = SwiftUI.State<Value>

@main
struct ManualTests: App {
    var body: some Scene {
        Window("FreeTouchTool — Manual Tests", id: "guide") {
            Guide().frame(width: 530, height: 490)
        }
        .windowResizability(.contentSize)
    }
}

private struct Guide: View {
    @ViewState private var run: Run?
    @ViewState private var issue = ""
    @ViewState private var candidate: NSRunningApplication?
    @ViewState private var opening = false

    private func start() {
        do {
            let build = try release(in: Bundle.main.bundleURL.deletingLastPathComponent())
            let saved = try resume(build)
            try saved.save()
            run = saved
            openTestApp(saved)
        } catch { issue = error.localizedDescription }
    }

    private func openTestApp(_ saved: Run) {
        guard !opening else { return }
        issue = ""
        if let candidate, !candidate.isTerminated {
            candidate.activate()
            return
        }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else {
            issue = "Quit FreeTouchTool from the hand menu, then click Open test app."
            return
        }
        opening = true
        Task { @MainActor in
            defer { opening = false }
            do {
                let url = URL(filePath: saved.build.path)
                guard try inspect(url) == saved.build else {
                    throw GuideError(message: "The app changed. Quit this guide and run make manual again.")
                }
                let config = NSWorkspace.OpenConfiguration()
                config.environment = ["FREETOUCH_PROFILE": saved.id.uuidString]
                config.arguments = ["--settings"]
                config.createsNewApplicationInstance = true
                config.activates = false
                candidate = try await NSWorkspace.shared.openApplication(at: url, configuration: config)
            } catch { issue = error.localizedDescription }
        }
    }

    private func record(_ index: Int, notes: String? = nil, result: String? = nil) {
        guard var saved = run, index == saved.index else { return }
        if let notes { saved.steps[index].notes = notes }
        saved.steps[index].result = result
        saved.steps[index].updated = Date()
        do {
            try saved.save()
            run = saved
            issue = ""
            if saved.index == nil { candidate?.terminate() }
        } catch { issue = error.localizedDescription }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let run {
                if let i = run.index {
                    let step = run.steps[i]
                    HStack {
                        Text("STEP \(i + 1) OF \(run.steps.count)").font(.caption.bold())
                        Spacer()
                        Text("v\(run.build.version)  •  \(run.build.fingerprint.prefix(10))")
                            .font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                    ProgressView(value: Double(i), total: Double(run.steps.count))
                    Text(step.title).font(.title2.bold())
                    Text(step.instructions).fixedSize(horizontal: false, vertical: true)
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Expected result", systemImage: "eye").font(.headline)
                        Text(step.expected).fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12).background(.blue.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    Text("Notes").font(.headline)
                    TextEditor(text: Binding(get: { run.steps[i].notes },
                                             set: { record(i, notes: $0) }))
                        .id(i).font(.body).padding(4).background(.background)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.separator))
                    HStack {
                        ForEach(["Pass", "Fail", "Blocked"], id: \.self) { result in
                            Button(result) { record(i, result: result) }
                                .disabled(opening || (result == "Pass" && (candidate?.isTerminated != false || !issue.isEmpty)))
                        }
                        Spacer()
                        Button("Open test app") { openTestApp(run) }.disabled(opening)
                        Button("Pause") { NSApp.terminate(nil) }.disabled(opening)
                    }
                } else {
                    Text("Manual tests — \(run.status)").font(.title.bold())
                    Text("Your test profile is closed. Reopen FreeTouchTool normally for your personal settings.")
                    Button("Show report") { NSWorkspace.shared.open(run.folder) }
                    Button("Done") { NSApp.terminate(nil) }
                }
            }
            if !issue.isEmpty { Text(issue).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true) }
            if run == nil { Button("Retry", action: start) }
        }
        .padding(24)
        .onAppear(perform: start)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            candidate?.terminate()
        }
        .onDisappear { NSApp.terminate(nil) }
    }
}

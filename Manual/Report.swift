import Foundation

let support = URL.applicationSupportDirectory.appending(path: "FreeTouchTool")
let reports = support.appending(path: "Manual Tests")

struct Step: Codable {
    let title: String
    let instructions: String
    let expected: String
    var notes = ""
    var result: String?
    var updated: Date?

    init(_ title: String, _ instructions: String, _ expected: String) {
        self.title = title
        self.instructions = instructions
        self.expected = expected
    }
}

let steps = [
    Step("Check access after the update",
         "Compare with the previous signed build before changing permissions. Check TextEdit window control and keyboard access separately. Record both in Notes. Use Blocked if you have no earlier result.",
         "Both permissions remain available without another grant. Confirm delivery in the later steps."),
    Step("Set up a gesture",
         "In FreeTouchTool Settings, disable the default three-finger tap. Add a three-finger swipe down for Zoom. Save, then double-click the row and change it to Minimize window. Disable and re-enable it.",
         "One swipe row shows Minimize window. The tap stays disabled. Add Gesture excludes assigned gestures."),
    Step("Restart with the same settings",
         "Quit FreeTouchTool from the hand menu. Click Open test app below. Check both rows, then close Settings and reopen it from the hand menu.",
         "Both actions and switches are unchanged. Settings reopens in a single window."),
    Step("Pause and resume",
         "Pause Gestures from the hand menu. Touch the trackpad, then resume and touch it again.",
         "Paused shows no moving dots. Listening returns and dots follow your fingers."),
    Step("Preview safely",
         "Open two blank TextEdit windows. Bring FreeTouchTool Settings forward. Swipe down once with three fingers.",
         "Live preview names the swipe once. Settings and both documents stay open and visible."),
    Step("Minimize only the front window",
         "Bring the first blank TextEdit window forward. Swipe down with three fingers. Check the second window and restore the first from the Dock.",
         "Only the first window minimizes. No new access request appears."),
    Step("Zoom the other window",
         "Edit the swipe to Zoom window. Make the second blank document small and bring it forward. Swipe down once.",
         "Only the second window changes size."),
    Step("Close a disposable window",
         "Edit the swipe to Close window. Confirm the second blank document is in front. Swipe down once, then disable the swipe in Settings.",
         "Only the second blank document closes. The first remains open."),
    Step("Record and send Command F",
         "Add four-finger tap for Keyboard shortcut. Click Record, press Command F and save. Reopen the row and check the keys. Close the editor, focus the first blank document with Find hidden and tap with four fingers.",
         "The saved shortcut is ⌘ F. Find opens in the document without a new access request."),
    Step("Cancel a tap when focus changes",
         "Also map four-finger double tap to Zoom. Hide Find. Tap once with four fingers in TextEdit and immediately switch to Finder with Command Tab within 310 milliseconds. Use Blocked if timing is uncertain.",
         "Neither app opens Find. No window zooms. Close the blank documents when done.")
]

struct Build: Codable, Equatable {
    let version: String
    let fingerprint: String
    let certificate: String
    let path: String
}

struct Run: Codable {
    let id: UUID
    let build: Build
    let started: Date
    let system: String
    var steps: [Step]

    var folder: URL { reports.appending(path: id.uuidString) }
    var index: Int? { steps.firstIndex { $0.result == nil } }
    var status: String {
        if steps.contains(where: { $0.result == "Fail" }) { return "Failed" }
        if steps.contains(where: { $0.result == "Blocked" }) { return "Blocked" }
        return index == nil && !steps.isEmpty && steps.allSatisfy { $0.result == "Pass" } ? "Passed" : "Incomplete"
    }

    func save() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: folder.appending(path: "report.json"), options: .atomic)
        var summary = """
        # FreeTouchTool manual tests

        Status: \(status)
        - Run \(id) • \(started.ISO8601Format()) • \(system)
        - Version \(build.version) • \(build.path)
        - SHA-256 \(build.fingerprint)
        - Signing certificate \(build.certificate)

        """
        for (i, step) in steps.enumerated() {
            summary += """

            ## \(i + 1). \(step.title) — \(step.result ?? "Pending")

            \(step.instructions)

            Expected — \(step.expected)

            Notes — \(step.notes)

            Last update — \(step.updated?.ISO8601Format() ?? "Pending")

            """
        }
        try summary.write(to: folder.appending(path: "report.md"), atomically: true, encoding: .utf8)
    }
}

func resume(_ build: Build) throws -> Run {
    let files = FileManager.default
    try files.createDirectory(at: reports, withIntermediateDirectories: true)
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    for dir in try files.contentsOfDirectory(at: reports, includingPropertiesForKeys: nil)
        where UUID(uuidString: dir.lastPathComponent) != nil {
        let file = dir.appending(path: "report.json")
        guard files.fileExists(atPath: file.path) else { continue }
        let saved = try decoder.decode(Run.self, from: Data(contentsOf: file))
        if saved.build == build && saved.index != nil { return saved }
    }
    return Run(id: UUID(), build: build, started: Date(),
               system: ProcessInfo.processInfo.operatingSystemVersionString, steps: steps)
}

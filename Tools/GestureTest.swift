import AppKit

private func report(_ message: String) {
    print(message)
    fflush(nil)
}

private func fail(_ message: String, _ status: Int32) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(status)
}

private func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

@MainActor private func capture(_ scenario: Scenario) throws -> Capture {
    func appRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "local.freetouchtool.FreeTouchTool").isEmpty
    }
    guard !appRunning() else { fail("Quit FreeTouchTool before recording.", 3) }
    report("Keep fingers off the trackpad until Ready. Expected \(scenario.expected).")
    var capture = Capture(start: now(), scenario: scenario)
    observePacket = { sequence, packet, frame in
        capture.receive(sequence, packet, frame, at: now())
    }
    defer { observePacket = nil }
    let stop = try startTrackpad { _ in }
    defer { stop() }
    while now() - capture.start < 10_000_000_000 {
        if capture.arm(at: now()) {
            report("Ready — \(scenario.instruction)")
        }
        if capture.finished(at: now()) { break }
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        guard !appRunning() else { throw RecordingError("FreeTouchTool opened during recording") }
    }
    capture.live.advance(to: now() - capture.start)
    return capture
}

@MainActor private func record(_ scenario: Scenario, saveTo directory: URL? = nil) throws -> Bool {
    let capture = try capture(scenario)
    let fixture = try capture.fixture(for: scenario, at: now())
    let folder = URL(filePath: "build/Recordings").appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(fixture.id + ".json")
    try fixture.encoded().write(to: url, options: .withoutOverwriting)
    report("Staged \(url.path)\nLive \(capture.live.outcome)")
    let decoded = try Fixture.decode(Data(contentsOf: url))
    let result = try replay(decoded, repetitions: 100)
    report("Replay ×100 \(result.outcome)")
    guard fixture == decoded, capture.live.trace == result.trace else {
        throw RecordingError("Live input and saved replay differ")
    }
    guard result.outcome == fixture.expected else { return false }
    if let directory {
        try FileManager.default.copyItem(at: url, to: directory.appendingPathComponent(url.lastPathComponent))
    }
    return true
}

private func run(_ path: String, count: Int, trace: Bool) throws -> Bool {
    let file = path.hasSuffix(".json") ? path : "Tests/Fixtures/\(path).json"
    let fixture = try Fixture.decode(Data(contentsOf: URL(filePath: file)))
    let result = try replay(fixture, repetitions: count)
    report("\(fixture.id) (\(fixture.source)) ×\(count)\nExpected \(fixture.expected)\nReplay \(result.outcome)")
    if trace {
        for decision in result.trace {
            report(String(describing: decision))
        }
    }
    return result.outcome == fixture.expected
}

private let recordings = URL(filePath: "Tests/Fixtures")

@MainActor private func collectMissing() throws {
    let missing = try missingRecordings(in: recordings)
    let total = Scenario.allCases.count
    for scenario in Scenario.allCases where !missing.contains(scenario) {
        let fixture = try physicalRecording(scenario, in: recordings)
        guard try replay(fixture).outcome == scenario.expected else {
            throw RecordingError("Existing recording failed: \(scenario.id)")
        }
    }
    for (index, scenario) in missing.enumerated() {
        while true {
            report("[\(total - missing.count + index + 1)/\(total)] \(scenario.instruction)")
            report("Press Return to record, or type q to save progress and quit.")
            guard readLine() == "" else { fail("Progress saved. Reopen to resume.", 3) }
            do {
                if try record(scenario, saveTo: recordings) {
                    report("Saved \(scenario.id)")
                    break
                }
                report("Unexpected gesture. Please retry.")
            } catch let error as RecordingError {
                report("\(error). Please retry.")
            }
        }
    }
    report("All \(total) recordings collected.")
}

@main
struct GestureTest {
    @MainActor static func main() {
        var args = Array(CommandLine.arguments.dropFirst())
        do {
            switch args.first {
            case "record" where args.count == 1:
                try collectMissing()
            case "record" where args.count == 3 && args[1] == "--gesture":
                guard let scenario = Scenario(rawValue: args[2]) else { fail("Unknown gesture", 2) }
                if try !record(scenario) { fail("Unexpected result", 1) }
            case "replay" where args.count >= 2:
                let trace = args.contains("--trace")
                args.removeAll { $0 == "--trace" }
                var count = 1
                if args.count == 4 && args[2] == "--repeat" {
                    count = Int(args[3]) ?? 0
                } else if args.count != 2 { fail("Invalid replay arguments", 2) }
                if try !run(args[1], count: count, trace: trace) { fail("Unexpected result", 1) }
            case "run-all" where args.count == 1:
                let missing = try missingRecordings(in: recordings)
                var passed = true
                for scenario in Scenario.allCases where !missing.contains(scenario) {
                    let fixture = try physicalRecording(scenario, in: recordings)
                    let result = try replay(fixture, repetitions: 100)
                    report("\(scenario.id) ×100 expected \(fixture.expected), observed \(result.outcome)")
                    if result.outcome != fixture.expected { passed = false }
                }
                if !missing.isEmpty { fail("Missing recordings: \(missing.map(\.rawValue))", 2) }
                if !passed { fail("Unexpected result", 1) }
            default:
                fail("Use record [--gesture ID], replay ID|FILE [--repeat N] [--trace], or run-all", 2)
            }
        } catch let error as TrackpadError {
            fail(error.message, 3)
        } catch let error as RecordingError {
            fail(error.description, args.first == "record" ? 3 : 2)
        } catch {
            fail(String(describing: error), 2)
        }
    }
}

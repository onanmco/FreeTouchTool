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
    var capture = Capture(start: now())
    observePacket = { sequence, packet, frame in
        capture.receive(sequence, packet, frame, at: now())
    }
    defer { observePacket = nil }
    let stop = try startTrackpad { _ in }
    defer { stop() }
    while now() - capture.start < 10_000_000_000 {
        if capture.arm(at: now()) {
            report(scenario == .down3 ? "Ready — swipe down once with three fingers." :
                                        "Ready — scroll once with two fingers.")
        }
        if capture.finished(at: now()) { break }
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        guard !appRunning() else { throw RecordingError("FreeTouchTool opened during recording") }
    }
    return capture
}

@MainActor private func record(_ scenario: Scenario) throws -> Bool {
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
        fail("Live input and saved replay differ. Keep this file for review.", 1)
    }
    return result.outcome == fixture.expected
}

private func run(_ path: String, count: Int, trace: Bool) throws -> Bool {
    let file = path.hasSuffix(".json") ? path : "Tests/Fixtures/\(path).json"
    let fixture = try Fixture.decode(Data(contentsOf: URL(filePath: file)))
    let result = try replay(fixture, repetitions: count)
    report("\(fixture.id) (\(fixture.source)) ×\(count)\nExpected \(fixture.expected)\nReplay \(result.outcome)")
    if trace {
        for (event, decision) in zip(fixture.events, result.trace) {
            report("#\(event.seq) \(event.atNs) ns, contact time \(event.contactTime), \(decision)")
        }
    }
    return result.outcome == fixture.expected
}

@main
struct GestureTest {
    @MainActor static func main() {
        var args = Array(CommandLine.arguments.dropFirst())
        do {
            switch args.first {
            case "record" where args.count == 1:
                var passed = true
                for scenario in Scenario.allCases {
                    report("Press Return to record \(scenario.rawValue), or type q to stop.")
                    guard readLine() == "" else { fail("Recording cancelled", 3) }
                    if try !record(scenario) { passed = false }
                }
                if !passed { fail("Unexpected result", 1) }
            case "record" where args.count == 3 && args[1] == "--gesture":
                guard let scenario = Scenario(rawValue: args[2]) else { fail("Use down3 or scroll", 2) }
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
                var passed = true
                for scenario in Scenario.allCases {
                    if try !run(scenario.id, count: 100, trace: false) { passed = false }
                }
                if !passed { fail("Unexpected result", 1) }
            default:
                fail("Use record [--gesture down3|scroll], replay ID|FILE [--repeat N] [--trace], or run-all", 2)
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

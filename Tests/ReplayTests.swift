import Foundation
import Testing
@testable import GestureCore

private func synthetic(_ scenario: Scenario) -> Fixture {
    let events = [Float(0.7), 0.4, 0].enumerated().map { index, y in
        let contacts = (0..<scenario.fingers).map {
            ContactSample(id: Int32($0), state: 4, x: 0.2 * Float($0 + 1), y: y)
        }
        return RecordingEvent(seq: index, callbackSeq: index + 1,
                              atNs: UInt64(index) * 100_000_000,
                              contactTime: Double(index) * 0.1, sourceFrame: -1,
                              contacts: index == 2 ? [] : contacts)
    }
    return Fixture(id: scenario.id, source: .synthetic, scenario: scenario,
                   durationNs: 700_000_000, events: events, expected: scenario.expected)
}

@Test(arguments: Scenario.allCases)
func repeatPlayback(_ scenario: Scenario) throws {
    let input = synthetic(scenario)
    let decoded = try Fixture.decode(input.encoded())
    #expect(input == decoded)
    let result = try replay(decoded, repetitions: 100)
    #expect(result.outcome == input.expected)
    #expect(result.trace == (try replay(input)).trace)
}

@Test func rejectInvalidRecordings() throws {
    let original = synthetic(.down3)
    let changes: [(inout Fixture) -> Void] = [
        { $0.schemaVersion += 1 }, { $0.events = [] }, { $0.events.removeLast() },
        { $0.events[1].seq = 0 }, { $0.events[1].callbackSeq += 1 },
        { $0.events[2].atNs = 1 }, { $0.durationNs -= 1 }, { $0.interrupted = true },
        { $0.configuration.action = "close" }, { $0.expected = Outcome() }
    ]
    for change in changes {
        var bad = original
        change(&bad)
        #expect(throws: RecordingError.self) { try bad.validate() }
    }
    var stationary = original
    stationary.events[1].contacts = stationary.events[0].contacts
    let result = try replay(stationary)
    #expect(result.outcome != stationary.expected)
    #expect(result.outcome.gestures == ["tap3"])
    #expect(result.outcome.actions.isEmpty)
}

@Test(.enabled(if: Bundle.module.url(forResource: "Fixtures", withExtension: nil).map {
    ((try? FileManager.default.contentsOfDirectory(atPath: $0.path)) ?? []).contains { $0.hasSuffix(".json") }
} ?? true, "Waiting for the first reviewed physical recordings"))
func reviewedRecordings() throws {
    let directory = try #require(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
    let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "json" }
    #expect(files.count == Scenario.allCases.count)
    for scenario in Scenario.allCases {
        let url = directory.appendingPathComponent(scenario.id + ".json")
        let fixture = try Fixture.decode(Data(contentsOf: url))
        #expect(fixture.source == .physical)
        #expect(fixture.scenario == scenario)
        #expect(try replay(fixture, repetitions: 100).outcome == scenario.expected)
    }
}

@Test(arguments: Scenario.allCases)
func captureAndReplay(_ scenario: Scenario) throws {
    var capture = Capture(start: 0)
    let frames = synthetic(scenario).events
    func deliver(_ index: Int, _ seq: Int, _ ns: UInt64) {
        let event = frames[index]
        let packet = ContactPacket(time: 123456 + event.contactTime, sourceFrame: event.sourceFrame,
                                   samples: event.contacts)
        capture.receive(seq, packet, makeFrame(packet), at: ns)
    }
    deliver(0, 0, 0)
    let held = capture.arm(at: quietNs)
    #expect(!held)
    deliver(2, 1, quietNs)
    let early = capture.arm(at: 2 * quietNs - 1)
    #expect(!early)
    let ready = capture.arm(at: 2 * quietNs)
    #expect(ready)
    deliver(0, 2, 2 * quietNs)
    let interrupted = try capture.fixture(for: scenario, at: 2 * quietNs)
    #expect(interrupted.interrupted)
    #expect(throws: RecordingError.self) { try interrupted.validate() }
    deliver(1, 3, 2 * quietNs + 100_000_000)
    deliver(2, 4, 2 * quietNs + 200_000_000)
    let end = 3 * quietNs + 200_000_000
    #expect(!capture.finished(at: end - 1))
    #expect(capture.finished(at: end))
    let saved = try capture.fixture(for: scenario, at: end)
    #expect(saved.events.count == 3)
    let decoded = try Fixture.decode(saved.encoded())
    #expect(decoded == saved)
    #expect(try replay(decoded).trace == capture.live.trace)
    #expect(capture.live.outcome == scenario.expected)
    deliver(0, packetLimit, end)
    #expect(throws: RecordingError.self) { try capture.fixture(for: scenario, at: end) }
}

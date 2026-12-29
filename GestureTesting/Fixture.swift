import Foundation

struct RecordingError: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) { description = message }
}

extension ContactSample: Codable {
    init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        self.init(id: try row.decode(Int32.self), state: try row.decode(Int32.self),
                  x: try row.decode(Float.self), y: try row.decode(Float.self))
        guard row.isAtEnd else { throw RecordingError("Extra contact field") }
    }

    func encode(to encoder: Encoder) throws {
        var row = encoder.unkeyedContainer()
        try row.encode(id)
        try row.encode(state)
        try row.encode(x)
        try row.encode(y)
    }
}

enum Scenario: String, Codable, CaseIterable {
    case tap3, tap4, tap5, double3, double4
    case left3, right3, up3, down3, left4, right4, up4, down4
    case pinchIn, pinchOut, clockwise, counterclockwise, scroll

    var id: String { rawValue + "-typical-001" }
    var gesture: Gesture? { Gesture.allCases.first { String(describing: $0) == rawValue } }
    var instruction: String { gesture?.rawValue ?? "Scroll with two fingers" }
    var fingers: Int {
        switch self {
        case .tap3, .double3, .left3, .right3, .up3, .down3: 3
        case .tap4, .double4, .left4, .right4, .up4, .down4: 4
        case .tap5: 5
        default: 2
        }
    }
    var expected: Outcome {
        self == .scroll ? Outcome() : Outcome(gestures: [rawValue], actions: ["minimize"])
    }
    var configuration: RecordingConfiguration {
        RecordingConfiguration(gesture: self == .scroll ? "down3" : rawValue)
    }

}

struct Outcome: Codable, Equatable, CustomStringConvertible {
    var gestures: [String] = []
    var actions: [String] = []
    var description: String { "gestures \(gestures), actions \(actions)" }
}

struct RecordingEvent: Codable, Equatable {
    var seq: Int
    var callbackSeq: Int
    var atNs: UInt64
    var contactTime: Double
    var sourceFrame: Int32
    var contacts: [ContactSample]

    var packet: ContactPacket {
        ContactPacket(time: contactTime, sourceFrame: sourceFrame, samples: contacts)
    }
}

struct RecordingConfiguration: Codable, Equatable {
    var sensitivity = 1.0
    var paused = false
    var gesture = "down3"
    var action = "minimize"
    var enabled = true

    var preferences: Preferences {
        // Enable both members of a tap pair so a stray single is observable.
        var gestures = Gesture.allCases.filter { String(describing: $0) == gesture }
        if let target = gestures.first {
            gestures += Gesture.allCases.filter { $0.doubleTap == target || target.doubleTap == $0 }
        }
        let mappings = gestures.map { Mapping(gesture: $0, action: .minimize, enabled: enabled) }
        return Preferences(mappings: mappings, sensitivity: sensitivity, paused: paused)
    }
}

let quietNs: UInt64 = 500_000_000
let packetLimit = 4096

struct Fixture: Codable, Equatable {
    var schemaVersion = 1
    var id: String
    var source: Source
    var scenario: Scenario
    var configuration = RecordingConfiguration()
    var durationNs: UInt64
    var interrupted = false
    var events: [RecordingEvent]
    var expected: Outcome

    enum Source: String, Codable { case physical, synthetic }

    func validate() throws {
        guard schemaVersion == 1, id == scenario.id, configuration == scenario.configuration,
              expected == scenario.expected else { throw RecordingError("Unsupported fixture or expectation") }
        guard !interrupted, durationNs <= 30_000_000_000, (1...packetLimit).contains(events.count),
              events.first?.contactTime == 0 else { throw RecordingError("Incomplete recording") }
        var previousNs: UInt64 = 0
        var previousTime = 0.0
        var lastActive: UInt64?
        var release: UInt64?
        var peak = 0
        for (index, event) in events.enumerated() {
            guard event.seq == index, event.callbackSeq == events[0].callbackSeq + index,
                  event.callbackSeq >= 0, event.callbackSeq < packetLimit,
                  event.atNs >= previousNs, event.atNs <= durationNs,
                  event.contactTime >= previousTime, event.contactTime <= 30,
                  event.contacts.count <= 32, event.contacts.allSatisfy({ $0.x.isFinite && $0.y.isFinite })
            else { throw RecordingError("Invalid event \(index)") }
            previousNs = event.atNs
            previousTime = event.contactTime
            guard let frame = makeFrame(event.packet) else { throw RecordingError("Rejected frame \(index)") }
            if !frame.contacts.isEmpty {
                lastActive = event.atNs
                release = nil
                peak = max(peak, frame.contacts.count)
            } else if lastActive != nil && release == nil {
                release = event.atNs
            }
        }
        guard peak == scenario.fingers, let release, durationNs - release >= quietNs else {
            throw RecordingError("Expected \(scenario.fingers) fingers, release and 500 ms of quiet")
        }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= 16_777_216 else { throw RecordingError("Recording too large") }
        let fixture = try JSONDecoder().decode(Self.self, from: data)
        try fixture.validate()
        return fixture
    }
}

func physicalRecording(_ scenario: Scenario, in directory: URL) throws -> Fixture {
    let url = directory.appendingPathComponent(scenario.id + ".json")
    let fixture = try Fixture.decode(Data(contentsOf: url))
    guard fixture.source == .physical, fixture.scenario == scenario else {
        throw RecordingError("Wrong recording for " + scenario.id)
    }
    return fixture
}

func missingRecordings(in directory: URL) throws -> [Scenario] {
    let files = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".json") }
    let expected = Scenario.allCases.map { $0.id + ".json" }
    guard Set(files).isSubset(of: Set(expected)) else { throw RecordingError("Unexpected recording file") }
    return Scenario.allCases.filter { !files.contains($0.id + ".json") }
}

import Foundation

struct Decision: Equatable {
    let atNs: UInt64
    let fingers: Int? // A timer has no contact frame.
    let decisions: [GestureDecision]
}

struct Playback {
    var session = GestureSession()
    var trace: [Decision] = []
    let preferences: Preferences
    private(set) var deadline: UInt64?

    // A timer wins ties with a frame delivered at the same instant.
    mutating func advance(to now: UInt64) {
        guard let due = deadline, due <= now, let token = session.timer else { return }
        deadline = nil
        let decision = session.expire(token, preferences: preferences)
        trace.append(Decision(atNs: due, fingers: nil, decisions: [decision].compactMap { $0 }))
    }

    mutating func receive(_ frame: Frame?, at now: UInt64) {
        advance(to: now)
        guard let frame else { return }
        let previous = session.timer
        let decisions = session.receive(frame, preferences: preferences)
        trace.append(Decision(atNs: now, fingers: frame.contacts.count, decisions: decisions))
        if session.timer != previous {
            deadline = session.timer == nil ? nil : now + UInt64(doubleInterval * 1_000_000_000)
        }
    }

    var decisions: [GestureDecision] { trace.flatMap(\.decisions) }
    var outcome: Outcome {
        Outcome(gestures: decisions.map { String(describing: $0.gesture) },
                actions: decisions.compactMap(\.action).map { String(describing: $0) })
    }
}

func playRecording(_ fixture: Fixture, preferences: Preferences) -> Playback {
    var playback = Playback(preferences: preferences)
    for event in fixture.events { playback.receive(makeFrame(event.packet), at: event.atNs) }
    playback.advance(to: fixture.durationNs)
    return playback
}

func replay(_ fixture: Fixture, repetitions: Int = 1) throws -> Playback {
    try fixture.validate()
    guard repetitions > 0 else { throw RecordingError("Repeat count must be positive") }
    let prefs = fixture.configuration.preferences
    let first = playRecording(fixture, preferences: prefs)
    guard first.deadline == nil else { throw RecordingError("Unresolved tap") }
    for index in 1..<repetitions {
        guard playRecording(fixture, preferences: prefs).trace == first.trace else {
            throw RecordingError("Trace changed on run \(index + 1)")
        }
    }
    return first
}

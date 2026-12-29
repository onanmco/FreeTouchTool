import Foundation

struct Decision: Equatable {
    let fingers: Int?
    let gestures: [Gesture]
    let actions: [Action]
}

// The first two scenarios enable only down3. No single tap can be deferred.
struct Playback {
    var recognition = Recognition()
    var trace: [Decision] = []
    let preferences: Preferences

    mutating func receive(_ frame: Frame?) {
        let gestures = frame.map {
            recognize($0, state: &recognition, sensitivity: preferences.sensitivity,
                      enabled: Set(preferences.mappings.filter(\.enabled).map(\.gesture)))
        } ?? []
        trace.append(Decision(fingers: frame?.contacts.count, gestures: gestures,
                              actions: gestures.compactMap(preferences.action)))
    }

    var outcome: Outcome {
        Outcome(gestures: trace.flatMap(\.gestures).map { String(describing: $0) },
                actions: trace.flatMap(\.actions).map { String(describing: $0) })
    }
}

func replay(_ fixture: Fixture, repetitions: Int = 1) throws -> Playback {
    try fixture.validate()
    guard repetitions > 0 else { throw RecordingError("Repeat count must be positive") }
    func run() -> Playback {
        var playback = Playback(preferences: fixture.configuration.preferences)
        for event in fixture.events { playback.receive(makeFrame(event.packet)) }
        return playback
    }
    let first = run()
    for index in 1..<repetitions {
        guard run().trace == first.trace else { throw RecordingError("Trace changed on run \(index + 1)") }
    }
    return first
}

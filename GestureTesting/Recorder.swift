import Foundation

struct Capture {
    var start: UInt64
    var idleSince: UInt64?
    var ready = false
    var firstTime: Double?
    var release: UInt64?
    var events: [RecordingEvent] = []
    var live: Playback
    var overflow = false

    init(start: UInt64, scenario: Scenario) {
        live = Playback(preferences: scenario.configuration.preferences)
        self.start = start
        idleSince = start
    }

    mutating func arm(at now: UInt64) -> Bool {
        guard !ready, let idleSince, now - idleSince >= quietNs else { return false }
        ready = true
        return true
    }

    mutating func receive(_ sequence: Int, _ packet: ContactPacket, _ frame: Frame?, at now: UInt64) {
        guard sequence < packetLimit else { overflow = true; return }
        let empty = frame?.contacts.isEmpty == true
        if !ready {
            if !empty { idleSince = nil }
            else if idleSince == nil { idleSince = now }
            return
        }
        if firstTime == nil { firstTime = packet.time }
        events.append(RecordingEvent(seq: events.count, callbackSeq: sequence, atNs: now - start,
                                     contactTime: packet.time - (firstTime ?? packet.time),
                                     sourceFrame: packet.sourceFrame, contacts: packet.samples))
        live.receive(frame, at: now - start)
        if !empty { release = nil }
        else if release == nil && live.session.lastRelease.isFinite { release = now }
    }

    func finished(at now: UInt64) -> Bool {
        overflow || (release.map { now - $0 >= quietNs } ?? false)
    }

    func fixture(for scenario: Scenario, at now: UInt64) throws -> Fixture {
        guard !overflow else { throw RecordingError("Recording buffer full") }
        guard firstTime != nil else { throw RecordingError("No contacts received") }
        return Fixture(id: scenario.id, source: .physical, scenario: scenario,
                       configuration: scenario.configuration, durationNs: now - start,
                       interrupted: !finished(at: now), events: events, expected: scenario.expected)
    }
}

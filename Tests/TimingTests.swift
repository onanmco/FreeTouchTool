import Testing
@testable import GestureCore

private let taps = Preferences(mappings: [Mapping(gesture: .tap3, action: .close),
                                          Mapping(gesture: .double3, action: .zoom)])

private func tap(_ playback: inout Playback, at time: Double, delivery: UInt64) {
    let points = (1...3).map { Contact(id: Int32($0), x: Double($0) / 5, y: 0.5) }
    playback.receive(Frame(time: time, contacts: points), at: delivery)
    playback.receive(Frame(time: time + 0.05, contacts: []), at: delivery + 50_000_000)
}

@Test func virtualTapDeadline() {
    var playback = Playback(preferences: taps)
    tap(&playback, at: 0, delivery: 0)
    playback.advance(to: 359_999_999)
    #expect(playback.decisions.isEmpty)
    playback.advance(to: 360_000_000)
    playback.advance(to: 360_000_001)
    #expect(playback.decisions == [GestureDecision(.tap3, taps)])
}

@Test func cancelDelayedAction() throws {
    var playback = Playback(preferences: taps)
    tap(&playback, at: 0, delivery: 0)
    let token = try #require(playback.session.timer)
    var changed = playback.session
    changed.focusChanged()
    let stale = changed.expire(token, preferences: taps)
    #expect(stale == nil)
    var lost = playback.session
    let ignored = lost.expire(token, preferences: taps, sameFocus: false)
    #expect(ignored == nil)
    var reset = playback
    reset.session.reset()
    tap(&reset, at: 0.15, delivery: 150_000_000)
    let cancelled = reset.session.expire(token, preferences: taps)
    #expect(cancelled == nil)
    reset.advance(to: 510_000_000)
    #expect(reset.decisions == [GestureDecision(.tap3, taps)])
    tap(&playback, at: 0.15, delivery: 150_000_000)
    playback.advance(to: 510_000_000)
    #expect(playback.decisions == [GestureDecision(.double3, taps)])
}

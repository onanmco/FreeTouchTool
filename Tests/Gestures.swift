import Testing
@testable import GestureCore
import Foundation

// A short, synthetic user session. No recorded finger data is needed.
private func movement(_ count: Int, dx: Double = 0, dy: Double = 0,
                      spread: Double = 0, turn: Double = 0, duration: Double = 0.13) -> [Frame] {
    var frames = [Frame]()
    for step in 0...12 {
        let fraction = Double(step) / 12
        let points = (0..<count).map { index -> Contact in
            let radius = (Double(index) - Double(count - 1) / 2) * (0.18 + fraction * spread)
            return Contact(id: Int32(index), x: 0.5 + dx * fraction + radius * cos(turn * fraction),
                           y: 0.5 + dy * fraction + radius * sin(turn * fraction) / 0.68)
        }
        frames.append(Frame(time: duration * fraction, contacts: points))
    }
    frames.append(Frame(time: duration + 0.005, contacts: []))
    return frames
}

private func feed(_ frames: [Frame], into state: inout Recognition, start: Double = 0,
                  sensitivity: Double = 1, enabled: Set<Gesture> = Set(Gesture.allCases)) -> [Gesture] {
    frames.flatMap {
        recognize(Frame(time: start + $0.time, contacts: $0.contacts), state: &state,
                  sensitivity: sensitivity, enabled: enabled)
    }
}

private func play(_ moves: [[Frame]], sensitivity: Double = 1,
                  enabled: Set<Gesture> = Set(Gesture.allCases)) -> [Gesture] {
    var state = Recognition(), time = 0.0
    var output = [Gesture]()
    for frames in moves {
        output += feed(frames, into: &state, start: time, sensitivity: sensitivity, enabled: enabled)
        time += frames.last!.time + 0.10
    }
    if let pending = expireTap(&state) { output.append(pending) }
    return output
}

private func moves(for gesture: Gesture) -> [[Frame]] {
    switch gesture {
    case .tap3: [movement(3)]
    case .tap4: [movement(4)]
    case .tap5: [movement(5)]
    case .double3: [movement(3), movement(3)]
    case .double4: [movement(4), movement(4)]
    case .left3, .left4: [movement(gesture == .left3 ? 3 : 4, dx: -0.18)]
    case .right3, .right4: [movement(gesture == .right3 ? 3 : 4, dx: 0.18)]
    case .up3, .up4: [movement(gesture == .up3 ? 3 : 4, dy: 0.25)]
    case .down3, .down4: [movement(gesture == .down3 ? 3 : 4, dy: -0.25, duration: 0.9)]
    case .pinchIn: [movement(2, spread: -0.11)]
    case .pinchOut: [movement(2, spread: 0.11)]
    case .clockwise: [movement(2, turn: -0.65)]
    case .counterclockwise: [movement(2, turn: 0.65)]
    }
}

@Test(arguments: Gesture.allCases)
func recognitionAndSelection(_ gesture: Gesture) {
    let output = play(moves(for: gesture))
    #expect(output == [gesture])
    for action in [Action.minimize, .close, .zoom, .shortcut(.minimize)] {
        var prefs = Preferences(mappings: Gesture.allCases.map {
            Mapping(gesture: $0, action: $0 == gesture ? action : .zoom)
        })
        #expect(output.compactMap { prefs.action(for: $0) } == [action])
        prefs.paused = true
        #expect(prefs.action(for: gesture) == nil)
    }
}

@Test func disabledThenEnabled() {
    let prefs = Preferences()
    #expect(play([movement(3)], enabled: [.tap3]) == [.tap3])
    let output = play([movement(4), movement(3)], enabled: [.tap3])
    #expect(output == [.tap4, .tap3])
    #expect(output.compactMap { prefs.action(for: $0) } == [.shortcut(.minimize)])
}

@Test func invalidMovementAndSensitivity() {
    #expect(play([movement(2, dy: 0.32), movement(1, dx: 0.3),
                  movement(3, duration: 1.2), movement(3, duration: 0.01)]).isEmpty)
    #expect(play([movement(4, dx: 0.18, dy: 0.26)]).isEmpty)
    #expect(play([movement(3, dx: 0.10)], sensitivity: 0.7).isEmpty)
    #expect(play([movement(3, dx: 0.10)], sensitivity: 1.3) == [.right3])
}

@Test func expiryAndBounce() {
    var state = Recognition()
    let tap = movement(3)
    #expect(feed(tap, into: &state).isEmpty)
    #expect(feed(tap, into: &state, start: 0.15).isEmpty)
    #expect(expireTap(&state) == .tap3)
    #expect(expireTap(&state) == nil)
    #expect(feed(tap, into: &state, start: 1).isEmpty)
    #expect(feed(tap, into: &state, start: 1.5) == [.tap3])
    #expect(expireTap(&state) == .tap3)
    #expect(feed(tap, into: &state, start: 2, enabled: [.tap3]) == [.tap3])
    #expect(expireTap(&state) == nil)
}

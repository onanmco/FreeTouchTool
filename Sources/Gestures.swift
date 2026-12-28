import Foundation

enum Gesture: String, Codable, CaseIterable, Identifiable {
    case tap3 = "Three-finger tap"
    case tap4 = "Four-finger tap"
    case tap5 = "Five-finger tap"
    case double3 = "Three-finger double tap"
    case double4 = "Four-finger double tap"
    case left3 = "Three-finger swipe left"
    case right3 = "Three-finger swipe right"
    case up3 = "Three-finger swipe up"
    case down3 = "Three-finger swipe down"
    case left4 = "Four-finger swipe left"
    case right4 = "Four-finger swipe right"
    case up4 = "Four-finger swipe up"
    case down4 = "Four-finger swipe down"
    case pinchIn = "Pinch in"
    case pinchOut = "Pinch out"
    case clockwise = "Rotate clockwise"
    case counterclockwise = "Rotate counterclockwise"

    var id: String { rawValue }
    var doubleTap: Gesture? {
        switch self {
        case .tap3: .double3
        case .tap4: .double4
        default: nil
        }
    }

    var conflict: String {
        switch self {
        case .tap3, .double3: "Look up & data detectors or three-finger drag"
        case .tap4, .tap5, .double4: "other trackpad shortcuts"
        case .left3, .right3, .left4, .right4: "Swipe between full-screen applications"
        case .up3, .up4: "Mission Control"
        case .down3, .down4: "App Exposé"
        case .pinchIn, .pinchOut: "Zoom in or out"
        case .clockwise, .counterclockwise: "Rotate"
        }
    }
}

private typealias Vector = SIMD2<Double>
private func position(_ contact: Contact) -> Vector {
    // Account for the wider horizontal axis of a MacBook trackpad.
    Vector(contact.x, contact.y * 0.68)
}

private func twoFingerMotion(_ before: [Vector], _ after: [Vector], scale: Double) -> Gesture? {
    let a = before[1] - before[0], b = after[1] - after[0]
    let initial = hypot(a.x, a.y), final = hypot(b.x, b.y)
    guard initial > 0.07, final > 0.035 else { return nil }
    let drift = (after[0] + after[1] - before[0] - before[1]) / 2
    // In a scroll both fingers travel together. A pinch can have one fixed finger.
    guard hypot(drift.x, drift.y) < 0.8 * hypot(b.x - a.x, b.y - a.y) else { return nil }
    let turn = atan2(a.x * b.y - a.y * b.x, a.x * b.x + a.y * b.y)
    if abs(final - initial) > max(0.073, initial * 0.26) / scale, abs(turn) < 0.39 {
        return final < initial ? .pinchIn : .pinchOut
    }
    if abs(turn) > 0.45 / scale, abs(final - initial) < initial * 0.33 {
        return turn < 0 ? .clockwise : .counterclockwise
    }
    return nil
}

private func swipe(_ deltas: [Vector], scale: Double) -> Gesture? {
    let mean = deltas.reduce(.zero, +) / Double(deltas.count)
    let horizontal = abs(mean.x) > abs(mean.y)
    let primary = horizontal ? mean.x : mean.y
    let cross = horizontal ? mean.y : mean.x
    guard abs(primary) > 0.105 / scale, abs(primary) > abs(cross) * 1.5,
          deltas.allSatisfy({ (horizontal ? $0.x : $0.y) / primary > 0.55 }) else { return nil }
    let three = deltas.count == 3
    if horizontal {
        return primary < 0 ? (three ? .left3 : .left4) : (three ? .right3 : .right4)
    }
    return primary < 0 ? (three ? .down3 : .down4) : (three ? .up3 : .up4)
}

private func motion(_ sequence: TouchSequence, _ frame: Frame, scale: Double) -> Gesture? {
    let count = frame.contacts.count
    guard (2...4).contains(count), sequence.peak == count, sequence.origins.count == count,
          sequence.together < 0.16, frame.time - sequence.start - sequence.together >= 0.04,
          frame.time - sequence.start < 1.4 else { return nil }
    let before = frame.contacts.compactMap { sequence.origins[$0.id].map(position) }
    let after = frame.contacts.map(position)
    if count == 2 { return twoFingerMotion(before, after, scale: scale) }
    return swipe(zip(after, before).map(-), scale: scale)
}

struct Recognition {
    var sequence: TouchSequence?
    var consumed = false
    var lastRelease = -Double.infinity
    var pending: (tap: Gesture, time: Double, deferred: Bool)?
}

let doubleInterval = 0.31

// The caller schedules expiry on the main queue, including when no more frames arrive.
func expireTap(_ state: inout Recognition) -> Gesture? {
    defer { state.pending = nil }
    guard let pending = state.pending, pending.deferred else { return nil }
    return pending.tap
}

func recognize(_ frame: Frame, state: inout Recognition, sensitivity: Double,
               enabled: Set<Gesture>) -> [Gesture] {
    var events: [Gesture] = []
    if let pending = state.pending, frame.time - pending.time > doubleInterval,
       let single = expireTap(&state) { events.append(single) }

    if !frame.contacts.isEmpty {
        if state.sequence == nil {
            state.sequence = TouchSequence(start: frame.time)
            state.consumed = frame.time - state.lastRelease < 0.045
        }
        guard !state.consumed, var sequence = state.sequence else { return events }
        sequence.measure(frame)
        state.sequence = sequence
        if let gesture = motion(sequence, frame, scale: sensitivity) {
            state.consumed = true
            events.append(gesture)
        }
        return events
    }

    guard let sequence = state.sequence else { return events }
    state.sequence = nil
    state.lastRelease = frame.time
    guard !state.consumed, sequence.isTap(at: frame.time, sensitivity: sensitivity) else {
        return events
    }
    let tap: Gesture = sequence.peak == 3 ? .tap3 : sequence.peak == 4 ? .tap4 : .tap5
    if let pending = state.pending {
        state.pending = nil
        if tap == pending.tap {
            if let double = tap.doubleTap { events.append(double) }
            return events
        }
        if pending.deferred { events.append(pending.tap) }
    }
    let deferred = tap.doubleTap.map(enabled.contains) ?? false
    state.pending = (tap, frame.time, deferred)
    if !deferred { events.append(tap) }
    return events
}

func cancelOnFocusChange(_ state: inout Recognition) {
    state.pending = nil
    if state.sequence != nil { state.consumed = true }
}

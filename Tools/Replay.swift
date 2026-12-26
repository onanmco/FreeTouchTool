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

private func play(_ name: String, _ moves: [[Frame]], sensitivity: Double = 1,
                  enabled: Set<Gesture> = Set(Gesture.allCases)) {
    var time = 0.0, state = Recognition()
    var output: [Gesture] = []
    for move in moves {
        for frame in move {
            output += recognize(Frame(time: time + frame.time, contacts: frame.contacts),
                                state: &state, sensitivity: sensitivity, enabled: enabled)
        }
        time += (move.last?.time ?? 0) + 0.10
    }
    if let pending = expireTap(&state) { output.append(pending) }
    let actions = output.filter(enabled.contains)
    print("\(name) → \(output.map(\.rawValue).joined(separator: ", ")) [\(actions.count) enabled matches]")
}

@main
struct Replay {
    static func main() {
        print("Simulated sessions")
        play("Default", [movement(3)], enabled: [.tap3])
        for count in 3...5 {
            play("Tap \(count)", [movement(count)])
            guard count < 5 else { continue }
            play("Double \(count)", [movement(count), movement(count)])
            play("Left \(count)", [movement(count, dx: -0.18)])
            play("Right \(count)", [movement(count, dx: 0.18)])
            play("Up \(count)", [movement(count, dy: 0.25)])
            play("Down \(count)", [movement(count, dy: -0.25, duration: 0.9)])
        }
        play("In", [movement(2, spread: -0.11)])
        play("Out", [movement(2, spread: 0.11)])
        play("Clockwise", [movement(2, turn: -0.65)])
        play("Counterclockwise", [movement(2, turn: 0.65)])
        play("Four disabled then three", [movement(4), movement(3)], enabled: [.tap3])
        play("Quiet", [movement(2, dy: 0.32), movement(1, dx: 0.3),
                        movement(3, duration: 1.2), movement(3, duration: 0.01)])
        play("Low", [movement(3, dx: 0.10)], sensitivity: 0.7)
        play("High", [movement(3, dx: 0.10)], sensitivity: 1.3)
    }
}

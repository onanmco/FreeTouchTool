import Foundation

struct TouchSequence {
    var start: Double
    var origins: [Int32: Contact] = [:]
    var peak = 0
    var movement = 0.0
    var together = 0.0

    mutating func measure(_ frame: Frame) {
        if frame.contacts.count > peak {
            peak = frame.contacts.count
            together = frame.time - start
        }
        for point in frame.contacts {
            let origin = origins[point.id, default: point]
            origins[point.id] = origin
            movement = max(movement, hypot(point.x - origin.x, point.y - origin.y))
        }
    }

    func isTap(at time: Double, sensitivity: Double = 1) -> Bool {
        (3...5).contains(peak) && peak == origins.count && together <= 0.11
            && (0.025...0.24 * sensitivity).contains(time - start)
            && movement < 0.045 * sensitivity
    }
}

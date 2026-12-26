import Foundation

@main
struct Probe {
    @MainActor static func main() throws {
        var current: TouchSequence?
        var frames = 0, moving = 0, taps = 0, peak = 0
        let receive: (Frame) -> Void = { frame in
            frames += 1
            if frame.contacts.isEmpty {
                if current?.isTap(at: frame.time) == true, current?.peak == 3 {
                    taps += 1
                    print("Three-finger tap #\(taps)")
                    fflush(stdout)
                }
                current = nil
            } else {
                if current == nil { current = TouchSequence(start: frame.time) }
                current?.measure(frame)
                peak = max(peak, frame.contacts.count)
                if let current, current.movement > 0.005 { moving += 1 }
            }
        }
        if CommandLine.arguments.contains("--example") {
            print("Simulated input")
            let points = (1...3).map { Contact(id: Int32($0), x: 0.2 * Double($0), y: 0.5) }
            for (index, count) in [1, 3, 3, 3, 2, 0, 0].enumerated() {
                receive(Frame(time: Double(index) * 0.015, contacts: Array(points.prefix(count))))
            }
            return
        }
        let stop = try startTrackpad(receive)
        print("Default trackpad running. Move a finger and tap with three fingers in any app.")
        fflush(stdout)
        let duration = CommandLine.arguments.dropFirst().first.flatMap(Double.init) ?? 30
        RunLoop.main.run(until: Date().addingTimeInterval(duration))
        stop()
        print("Frames: \(frames), peak contacts: \(peak), moving frames: \(moving), three-finger taps: \(taps)")
    }
}

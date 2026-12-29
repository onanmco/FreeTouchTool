struct GestureDecision: Equatable {
    let gesture: Gesture
    let action: Action?

    init(_ gesture: Gesture, _ preferences: Preferences) {
        self.gesture = gesture
        action = preferences.action(for: gesture)
    }
}

struct GestureSession {
    private var recognition = Recognition()
    private var generation: UInt64 = 0
    private(set) var timer: UInt64?
    var lastRelease: Double { recognition.lastRelease }

    mutating func reset() {
        timer = nil
        recognition = Recognition()
    }

    mutating func focusChanged() {
        timer = nil
        cancelOnFocusChange(&recognition)
    }

    mutating func receive(_ frame: Frame, preferences: Preferences) -> [GestureDecision] {
        guard !preferences.paused else {
            reset()
            return []
        }
        let previous = recognition.pending?.time
        let gestures = recognize(frame, state: &recognition, sensitivity: preferences.sensitivity,
                                 enabled: Set(preferences.mappings.filter(\.enabled).map(\.gesture)))
        if previous != recognition.pending?.time {
            generation += 1
            timer = recognition.pending == nil ? nil : generation
        }
        return gestures.map { GestureDecision($0, preferences) }
    }

    mutating func expire(_ token: UInt64, preferences: Preferences,
                         sameFocus: Bool = true) -> GestureDecision? {
        guard timer == token else { return nil }
        timer = nil
        guard let gesture = expireTap(&recognition), sameFocus, !preferences.paused else { return nil }
        return GestureDecision(gesture, preferences)
    }
}

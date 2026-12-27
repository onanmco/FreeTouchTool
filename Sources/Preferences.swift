import Foundation
import CoreGraphics

struct Shortcut: Codable, Hashable {
    let code: CGKeyCode
    let flags: UInt64
    let label: String

    static let minimize = Shortcut(code: 46, flags: CGEventFlags.maskCommand.rawValue, label: "⌘ M")
}

enum Action: Codable, Hashable {
    case shortcut(Shortcut)
    case minimize, close, zoom

    var label: String {
        switch self {
        case .shortcut(let shortcut): shortcut.label
        case .minimize: "Minimize window"
        case .close: "Close window"
        case .zoom: "Zoom window"
        }
    }
}

struct Mapping: Codable, Equatable, Identifiable {
    var gesture: Gesture
    var action: Action
    var enabled = true
    var id: Gesture { gesture }
}

struct Preferences: Codable, Equatable {
    var mappings = [Mapping(gesture: .tap3, action: .shortcut(.minimize))]
    var sensitivity = 1.0
    var paused = false

    // A separate profile keeps unattended editing away from the user's mappings.
    static var storage: UserDefaults {
        if let id = ProcessInfo.processInfo.environment["FREETOUCH_PROFILE"],
           let uuid = UUID(uuidString: id),
           let isolated = UserDefaults(suiteName: "local.freetouchtool.profile." + uuid.uuidString) {
            return isolated
        }
        return .standard
    }

    static func load() -> Preferences {
        guard let data = storage.data(forKey: "preferences"),
              let saved = try? JSONDecoder().decode(Preferences.self, from: data) else {
            return Preferences()
        }
        return saved
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.storage.set(data, forKey: "preferences")
    }
}

import Foundation

struct Contact: Equatable {
    let id: Int32
    let x: Double
    let y: Double
}

struct Frame {
    let time: Double
    let contacts: [Contact]
}

// All private symbols and assumptions about Apple's contact records stay here.
private typealias Device = UnsafeMutableRawPointer
private typealias Callback = @convention(c) (Device, UnsafeRawPointer?, Int32, Double, Int32) -> Void
private typealias Register = @convention(c) (Device, Callback) -> Void
@MainActor private let framework = dlopen(
    "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
    RTLD_NOW | RTLD_LOCAL
)

struct TrackpadError: LocalizedError {
    var message: String
    var errorDescription: String? { message }
}

@MainActor private func symbol<T>(_ name: String, _ type: T.Type) throws -> T {
    guard let framework, let pointer = dlsym(framework, name) else {
        throw TrackpadError(message: "MultitouchSupport could not load \(name).")
    }
    return unsafeBitCast(pointer, to: type)
}

@MainActor private var listener: (address: Int, receive: (Frame) -> Void)?
private let callback: Callback = { device, records, count, time, _ in
    guard (0...32).contains(count), time.isFinite, count == 0 || records != nil else { return }
    var contacts = [Contact]()
    for index in 0..<Int(count) {
        guard let record = records?.advanced(by: index * 96) else { return }
        let state = record.load(fromByteOffset: 20, as: Int32.self)
        guard state == 3 || state == 4 else { continue } // make contact or touching
        let id = record.load(fromByteOffset: 16, as: Int32.self)
        let x = Double(record.load(fromByteOffset: 32, as: Float.self))
        let y = Double(record.load(fromByteOffset: 36, as: Float.self))
        guard (-0.1...1.1).contains(x), (-0.1...1.1).contains(y) else { return }
        contacts.append(Contact(id: id, x: x, y: y))
    }
    let frame = Frame(time: time, contacts: contacts.sorted { $0.id < $1.id })
    let address = Int(bitPattern: device)
    DispatchQueue.main.async {
        if listener?.address == address { listener?.receive(frame) }
    }
}

@MainActor
func startTrackpad(_ receive: @escaping (Frame) -> Void) throws -> () -> Void {
    let create = try symbol("MTDeviceCreateDefault", (@convention(c) () -> Device?).self)
    let register = try symbol("MTRegisterContactFrameCallback", Register.self)
    let unregister = try symbol("MTUnregisterContactFrameCallback", Register.self)
    let start = try symbol("MTDeviceStart", (@convention(c) (Device, Int32) -> Int32).self)
    let running = try symbol("MTDeviceIsRunning", (@convention(c) (Device) -> Bool).self)
    let stop = try symbol("MTDeviceStop", (@convention(c) (Device) -> Void).self)
    let release = try symbol("MTDeviceRelease", (@convention(c) (Device) -> Void).self)
    guard let device = create() else { throw TrackpadError(message: "No default trackpad found.") }
    listener = (Int(bitPattern: device), receive)
    register(device, callback)
    let status = start(device, 0)
    let disconnect = {
        listener = nil
        unregister(device, callback)
        stop(device)
        release(device)
    }
    guard running(device) else {
        disconnect()
        throw TrackpadError(message: "Trackpad did not start (status \(status)).")
    }
    return disconnect
}

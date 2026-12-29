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
private func sample(_ record: UnsafeRawPointer) -> ContactSample {
    ContactSample(id: record.load(fromByteOffset: 16, as: Int32.self),
                  state: record.load(fromByteOffset: 20, as: Int32.self),
                  x: record.load(fromByteOffset: 32, as: Float.self),
                  y: record.load(fromByteOffset: 36, as: Float.self))
}

#if RECORD_CONTACTS
import os
private let callbackIndex = OSAllocatedUnfairLock(initialState: 0)
@MainActor var observePacket: ((Int, ContactPacket, Frame?) -> Void)?
#endif

private let callback: Callback = { device, records, count, time, source in
    guard (0...32).contains(count), time.isFinite, count == 0 || records != nil else { return }
    let samples = (0..<Int(count)).lazy.map { sample(records!.advanced(by: $0 * 96)) }
    let address = Int(bitPattern: device)
    #if RECORD_CONTACTS
    let packet = ContactPacket(time: time, sourceFrame: source, samples: Array(samples))
    callbackIndex.withLock { index in
        guard index <= packetLimit else { return }
        let sequence = index
        index += 1
        let frame = makeFrame(packet)
        DispatchQueue.main.async {
            guard listener?.address == address else { return }
            observePacket?(sequence, packet, frame)
            if let frame { listener?.receive(frame) }
        }
    }
    #else
    guard let frame = makeFrame(time: time, samples: samples) else { return }
    DispatchQueue.main.async {
        if listener?.address == address { listener?.receive(frame) }
    }
    #endif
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
    #if RECORD_CONTACTS
    callbackIndex.withLock { $0 = 0 }
    #endif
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

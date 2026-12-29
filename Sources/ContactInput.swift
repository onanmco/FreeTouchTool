struct ContactSample: Equatable {
    let id: Int32
    let state: Int32
    let x: Float
    let y: Float
}

struct ContactPacket: Equatable {
    let time: Double
    let sourceFrame: Int32 // Opaque fifth callback argument.
    let samples: [ContactSample]
}

func makeFrame(_ packet: ContactPacket) -> Frame? {
    makeFrame(time: packet.time, samples: packet.samples)
}

func makeFrame(time: Double, samples: some Collection<ContactSample>) -> Frame? {
    guard time.isFinite, samples.count <= 32 else { return nil }
    var contacts = [Contact]()
    for sample in samples where sample.state == 3 || sample.state == 4 {
        let x = Double(sample.x), y = Double(sample.y)
        guard (-0.1...1.1).contains(x), (-0.1...1.1).contains(y) else { return nil }
        contacts.append(Contact(id: sample.id, x: x, y: y))
    }
    contacts.sort { $0.id < $1.id }
    return Frame(time: time, contacts: contacts)
}

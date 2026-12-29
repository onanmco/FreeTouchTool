import Testing
@testable import GestureCore

@Test func callbackFiltering() {
    func convert(_ samples: [ContactSample], time: Double = 1) -> Frame? {
        makeFrame(ContactPacket(time: time, sourceFrame: -1, samples: samples))
    }
    let touching = ContactSample(id: 9, state: 4, x: 0.3, y: 1.09)
    let landing = ContactSample(id: -2, state: 3, x: -0.09, y: 0.5)
    let ignored = ContactSample(id: 2, state: 5, x: .nan, y: 2)
    let frame = convert([touching, ignored, landing])
    #expect(frame?.time == 1)
    #expect(frame?.contacts == [
        Contact(id: -2, x: Double(landing.x), y: 0.5),
        Contact(id: 9, x: Double(touching.x), y: Double(touching.y))
    ])
    #expect(convert([])?.contacts == [])
    #expect(convert([ignored])?.contacts == [])
    #expect(convert([], time: .infinity) == nil)
    #expect(convert(Array(repeating: ignored, count: 32)) != nil)
    #expect(convert(Array(repeating: ignored, count: 33)) == nil)
    for bad in [Float.nan, .infinity, -0.11, 1.11] {
        #expect(convert([touching, ContactSample(id: 1, state: 3, x: bad, y: 0)]) == nil)
        #expect(convert([ContactSample(id: 1, state: 4, x: 0, y: bad), landing]) == nil)
    }
}

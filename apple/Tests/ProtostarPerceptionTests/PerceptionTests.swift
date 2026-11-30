import ProtostarPerception
import ProtostarSimulation
import Testing

@Test func mockUsesWrappedDistancesAndVehicleBodyAxes() throws {
    var world = World()
    world.distance = 710
    world.speed = 2
    let provider = SimulatedPerceptionProvider()
    let frame = provider.frame(for: world, gear: .reverse)
    #expect(frame.source == "Simulated")
    let car = try #require(frame.detections.first { $0.id == "traffic-0" })
    #expect(car.position.forward == 40)
    #expect(car.position.left == 3.7)
    #expect(car.relativeVelocity.forward == 14)
    #expect(!frame.detections.contains { $0.id == "traffic-2" })

    world.distance = 245
    world.signal = .red
    world.pedestrianX = 2
    let detection = try #require(provider.frame(for: world, gear: .drive).detections.first { $0.kind == .pedestrian })
    #expect(detection.position.forward == 5)
    #expect(detection.position.left == -2)
}

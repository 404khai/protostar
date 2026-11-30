@testable import ProtostarSimulation
import Testing

private func drive(_ gear: Gear = .drive, mode: DriveMode = .touring) -> Controls {
    var controls = Controls()
    controls.selectGear(gear, speed: 0)
    controls.throttle = 1
    controls.mode = mode
    return controls
}

private func advance(_ seconds: Int, _ controls: Controls, from initial: World = World()) -> World {
    (0..<(seconds * 30)).reduce(initial) { world, _ in Simulation.step(world, controls: controls) }
}

@Test func fixedClockAndDeterminism() {
    var clock = FixedStepClock()
    #expect(clock.consume(1.0 / 60) == 0)
    #expect(clock.consume(1.0 / 60) == 1)
    #expect(clock.consume(10) == 3)
    let input = World()
    let first = advance(15, drive(), from: input)
    #expect(first == advance(15, drive(), from: input))
    #expect(input == World())
    #expect(first.traffic != input.traffic)
}

@Test func parkPauseAndManualDriving() {
    #expect(advance(3, drive(.park)).speed == 0)
    var controls = drive()
    controls.paused = true
    #expect(Simulation.step(World(), controls: controls) == World())
    controls.paused = false
    let moving = advance(2, controls)
    #expect(moving.speed > 5)
    #expect(moving.distance > 0)
    #expect(moving.battery < 82)
    controls.steering = 1
    let steered = advance(1, controls, from: moving)
    #expect(steered.x > 0)
    #expect(abs(advance(20, controls).x) <= Road.halfWidth)
    controls.manual(throttle: 0, brake: 1, steering: 0)
    #expect(Simulation.step(steered, controls: controls).power < 0)
    #expect(advance(3, controls, from: steered).speed == 0)
}

@Test func modesGearInterlockAndCruise() {
    #expect(advance(2, drive(mode: .sport)).speed > advance(2, drive(mode: .range)).speed)
    let reverse = advance(10, drive(.reverse))
    #expect(reverse.speed <= 3)
    #expect(reverse.distance > 600)
    #expect(reverse.tripDistance > 0)
    var controls = drive(.reverse)
    controls.selectGear(.park, speed: reverse.speed)
    controls.toggleCruise(speed: reverse.speed)
    #expect(controls.gear == .reverse)
    #expect(!controls.cruise)
    controls.toggleCruise(speed: 0)
    #expect(controls.gear == .drive)
    #expect(controls.cruise)
    controls.manual(throttle: 0, brake: 1, steering: 0)
    #expect(!controls.cruise)
}

@Test func trafficAndPedestrianSafety() {
    var world = World()
    world.speed = 15
    world.traffic = [TrafficVehicle(id: 0, x: 0, distance: 4, speed: 0, van: false)]
    let stopped = Simulation.step(world, controls: drive())
    #expect(stopped.speed == 0)
    #expect(stopped.warning == "Safe distance hold")

    world = World()
    for _ in 0..<(90 * 30) {
        world = Simulation.step(world, controls: Controls())
        for vehicle in world.traffic where vehicle.x == 0 {
            #expect(abs(Road.relativeDistance(vehicle.distance, from: world.distance)) >= 5.99)
        }
    }

    world = World()
    world.elapsed = 25
    world.distance = 243
    var held = Simulation.step(world, controls: drive())
    #expect(held.signal == .red)
    #expect(held.speed == 0)
    #expect(held.warning == "Pedestrian crossing")
    held.elapsed = 32
    #expect(Simulation.step(held, controls: drive()).speed > 0)
}

@Test func navigationAndTripCrossWrapInBothDirections() {
    #expect(Road.relativeDistance(5, from: 715) == 10)
    #expect(Road.relativeDistance(715, from: 5) == -10)
    var world = World()
    #expect(RouteGuidance(world: world, gear: .drive).distance == 250)
    #expect(RouteGuidance(world: world, gear: .reverse).distance == 0)
    world.distance = 249
    world.signal = .red
    #expect(RouteGuidance(world: world, gear: .drive).instruction == "Stop for crossing")
    world.distance = 251
    #expect(RouteGuidance(world: world, gear: .reverse).distance == 1)
    #expect(RouteGuidance(world: world, gear: .drive).distance == 469)
    world.distance = 719
    world.tripDistance = 719
    world.speed = 10
    world.traffic = []
    let wrapped = advance(1, drive(), from: world)
    #expect(wrapped.distance < 20)
    #expect(wrapped.tripDistance > 720)
    #expect(RouteGuidance(world: wrapped, gear: .drive).instruction == "Crossing ahead")
}

import Foundation

public enum Gear: String, CaseIterable, Sendable {
    case park = "P", reverse = "R", neutral = "N", drive = "D"

    var direction: Double { self == .reverse ? -1 : 1 }
    var powered: Bool { self == .drive || self == .reverse }
}

public enum DriveMode: String, CaseIterable, Sendable {
    case range = "Range", touring = "Touring", sport = "Sport"

    var acceleration: Double {
        switch self {
        case .range: 2.2
        case .touring: 3.3
        case .sport: 5.4
        }
    }
}

public enum CrossingSignal: Sendable { case green, red }

public struct Controls: Equatable, Sendable {
    public var throttle = 0.0
    public var brake = 0.0
    public var steering = 0.0
    public private(set) var gear = Gear.park
    public var mode = DriveMode.touring
    public private(set) var cruise = false
    public var paused = false

    public init() {}

    public mutating func selectGear(_ gear: Gear, speed: Double) {
        guard speed <= 0.5 else { return }
        self.gear = gear
        throttle = 0
        cruise = false
    }

    public mutating func toggleCruise(speed: Double) {
        guard gear == .drive || speed <= 0.5 else { return }
        gear = .drive
        throttle = 0
        cruise.toggle()
        paused = false
    }

    public mutating func manual(throttle: Double, brake: Double, steering: Double) {
        if throttle != 0 || brake != 0 || steering != 0 { cruise = false }
        self.throttle = throttle
        self.brake = brake
        self.steering = steering
    }
}

public struct TrafficVehicle: Equatable, Identifiable, Sendable {
    public let id: Int
    public let x: Double
    public var distance: Double
    public var speed: Double
    public let van: Bool
}

public struct World: Equatable, Sendable {
    public var speed = 0.0
    public var distance = 0.0
    public var tripDistance = 0.0
    public var x = 0.0
    public var heading = 0.0
    public var battery = 82.0
    public var elapsed = 0.0
    public var power = 0.0
    public var warning: String?
    public var signal = CrossingSignal.green
    public var pedestrianX = -10.0
    public var traffic = [
        TrafficVehicle(id: 0, x: -3.7, distance: 30, speed: 12, van: false),
        TrafficVehicle(id: 1, x: 0, distance: 68, speed: 14, van: false),
        TrafficVehicle(id: 2, x: 3.7, distance: 115, speed: 10, van: true),
        TrafficVehicle(id: 3, x: -3.7, distance: 210, speed: 15, van: false),
        TrafficVehicle(id: 4, x: 3.7, distance: 310, speed: 13, van: false),
        TrafficVehicle(id: 5, x: 0, distance: 430, speed: 12, van: true),
        TrafficVehicle(id: 6, x: -3.7, distance: 530, speed: 16, van: false),
    ]

    public init() {}

    public var speedKmh: Int { Int((speed * 3.6).rounded()) }
    public var rangeKm: Int { Int((battery * 4.35).rounded()) }
    public var crossingDistance: Double { Road.relativeDistance(Road.crossing, from: distance) }
}

public enum Road {
    public static let halfWidth = 5.65
    public static let length = 720.0
    public static let crossing = 250.0

    public static func wrap(_ distance: Double) -> Double {
        let remainder = distance.truncatingRemainder(dividingBy: length)
        return remainder < 0 ? remainder + length : remainder
    }

    public static func relativeDistance(_ distance: Double, from origin: Double) -> Double {
        wrap(distance - origin + length / 2) - length / 2
    }
}

public struct RouteGuidance: Equatable, Sendable {
    public let position: Double
    public let reverse: Bool
    public let distance: Int
    public let instruction: String

    public init(world: World, gear: Gear) {
        position = Road.wrap(world.distance)
        reverse = gear == .reverse
        let crossing = (Road.crossing - position) * gear.direction
        let restart = reverse ? position : Road.length - position
        if crossing >= 0 && crossing < restart {
            distance = Int(ceil(crossing))
            instruction = reverse ? "Reverse · crossing" : world.signal == .red ? "Stop for crossing" : "Crossing ahead"
        } else {
            distance = Int(ceil(restart))
            instruction = reverse ? "Reverse · loop restart" : "Loop restart ahead"
        }
    }
}

public struct FixedStepClock: Sendable {
    private var accumulator = 0.0

    public init() {}

    public mutating func consume(_ elapsed: Double) -> Int {
        accumulator += min(max(elapsed, 0), 0.1)
        let steps = Int((accumulator / Simulation.stepDuration).rounded(.down))
        accumulator -= Double(steps) * Simulation.stepDuration
        return steps
    }
}

public enum Simulation {
    public static let stepDuration = 1.0 / 30

    public static func step(_ previous: World, controls: Controls) -> World {
        guard !controls.paused else { return previous }
        let dt = stepDuration
        var world = previous
        world.elapsed += dt
        world.warning = nil
        let phase = world.elapsed.truncatingRemainder(dividingBy: 32)
        world.signal = phase < 23 ? .green : .red
        world.pedestrianX = world.signal == .red ? -8 + (phase - 23) / 9 * 16 : -10
        world.traffic = previous.traffic.map { vehicle in
            advanceTraffic(vehicle, in: previous, signal: world.signal)
        }

        let throttle = controls.cruise && controls.brake == 0
            ? min(max((50 / 3.6 - world.speed) * 0.8, 0), 1)
            : min(max(controls.throttle, 0), 1)
        let brake = min(max(controls.brake, 0), 1)
        let direction = controls.gear.direction
        let acceleration = controls.mode.acceleration
        let maxSpeed = controls.gear == .reverse ? 3.0 : controls.mode == .sport ? 38.0 : 30.0
        var force = controls.gear.powered && world.battery > 0 ? throttle * acceleration : 0
        if world.speed > 0 { force -= 0.24 + world.speed * 0.014 }
        force -= brake * 8
        if controls.gear == .park { force -= 12 }

        let trafficGap = world.traffic.reduce(Double.infinity) { nearest, vehicle in
            let distance = Road.relativeDistance(vehicle.distance, from: world.distance) * direction
            return abs(vehicle.x - world.x) < 1.9 && distance > 0 ? min(nearest, distance) : nearest
        } - 5
        let crossingGap = world.signal == .red && world.crossingDistance > 0 && direction > 0
            ? world.crossingDistance - 8 : .infinity
        let stoppingGap = min(trafficGap, crossingGap)
        if stoppingGap < world.speed * world.speed / 10 + 8 && world.speed > 0 {
            force = min(force, -6)
            world.warning = crossingGap < trafficGap ? "Stopping for crossing" : "Traffic ahead · braking"
        }
        world.speed = min(max(world.speed + force * dt, 0), maxSpeed)
        if stoppingGap < 0.5 {
            world.speed = 0
            world.warning = crossingGap < trafficGap ? "Pedestrian crossing" : "Safe distance hold"
        }
        world.heading += (min(max(controls.steering, -1), 1) * 0.34 - world.heading * 2) * dt
        world.x += sin(world.heading) * world.speed * dt * direction
        if abs(world.x) > Road.halfWidth {
            world.x = min(max(world.x, -Road.halfWidth), Road.halfWidth)
            world.heading = 0
            world.speed = max(0, world.speed - 8 * dt)
            world.warning = "Road edge · steer to centre"
        }

        let travelled = world.speed * dt
        world.tripDistance += travelled
        world.distance = Road.wrap(world.distance + travelled * direction)
        let recovered = brake > 0 && world.speed > 0 ? dt * 0.0009 : 0
        world.battery = min(max(world.battery - travelled * (0.00036 + throttle * 0.00012) + recovered, 0), 100)
        world.power = world.speed == 0 ? 0 : force < -0.5
            ? max(-65, force * world.speed * 1.8) : throttle * acceleration * world.speed * 2 + 2
        return world
    }

    private static func advanceTraffic(_ vehicle: TrafficVehicle, in world: World, signal: CrossingSignal) -> TrafficVehicle {
        let dt = stepDuration
        var gap = world.traffic.reduce(Double.infinity) { nearest, other in
            let distance = Road.relativeDistance(other.distance, from: vehicle.distance)
            return other.id != vehicle.id && abs(other.x - vehicle.x) < 2 && distance > 0
                ? min(nearest, distance) : nearest
        }
        let ego = Road.relativeDistance(world.distance, from: vehicle.distance)
        if abs(world.x - vehicle.x) < 2 && ego > 0 { gap = min(gap, ego) }
        let crossing = Road.relativeDistance(Road.crossing - 4, from: vehicle.distance)
        if signal == .red && crossing > 0 { gap = min(gap, crossing) }
        let stopping = gap < vehicle.speed * vehicle.speed / 10 + 8
        let target = stopping ? 0 : Double(10 + vehicle.id % 4 * 2)
        var next = vehicle
        next.speed = max(0, vehicle.speed + max(-5 * dt, min(1.6 * dt, target - vehicle.speed)))
        let travel = min(next.speed * dt, max(0, gap - 6))
        if travel < next.speed * dt { next.speed = travel / dt }
        next.distance = Road.wrap(vehicle.distance + travel)
        return next
    }
}

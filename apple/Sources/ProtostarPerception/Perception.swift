import Foundation
import ProtostarSimulation

public enum DetectionKind: String, Equatable, Sendable {
    case car, van, pedestrian
}

public struct BodyPosition: Equatable, Sendable {
    public let forward: Double
    public let left: Double
    public let up: Double

    public init(forward: Double, left: Double, up: Double) {
        self.forward = forward
        self.left = left
        self.up = up
    }
}

public struct Detection: Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: DetectionKind
    public let position: BodyPosition
    public let dimensions: BodyPosition
    public let relativeVelocity: BodyPosition
    public let confidence: Double

    public init(id: String, kind: DetectionKind, position: BodyPosition, dimensions: BodyPosition,
                relativeVelocity: BodyPosition, confidence: Double) {
        self.id = id
        self.kind = kind
        self.position = position
        self.dimensions = dimensions
        self.relativeVelocity = relativeVelocity
        self.confidence = confidence
    }
}

public struct PerceptionFrame: Equatable, Sendable {
    public let source: String
    public let detections: [Detection]

    public init(source: String, detections: [Detection]) {
        self.source = source
        self.detections = detections
    }
}

public protocol PerceptionProvider: Sendable {
    func frame(for world: World, gear: Gear) -> PerceptionFrame
}

public struct SimulatedPerceptionProvider: PerceptionProvider {
    public init() {}

    public func frame(for world: World, gear: Gear) -> PerceptionFrame {
        let yaw = world.heading
        let c = cos(yaw)
        let s = sin(yaw)
        let direction = gear == .reverse ? -1.0 : 1.0
        func body(forward: Double, right: Double, up: Double) -> BodyPosition {
            BodyPosition(forward: c * forward + s * right, left: s * forward - c * right, up: up)
        }
        func velocity(forward: Double, right: Double) -> BodyPosition {
            body(forward: forward - c * world.speed * direction, right: right - s * world.speed * direction, up: 0)
        }

        var detections = world.traffic.compactMap { vehicle -> Detection? in
            let ahead = Road.relativeDistance(vehicle.distance, from: world.distance)
            guard (-30...100).contains(ahead) else { return nil }
            let height = vehicle.van ? 2.05 : 1.53
            return Detection(
                id: "traffic-\(vehicle.id)", kind: vehicle.van ? .van : .car,
                position: body(forward: ahead, right: vehicle.x - world.x, up: height / 2),
                dimensions: BodyPosition(forward: vehicle.van ? 5.2 : 4.55, left: 1.9, up: height),
                relativeVelocity: velocity(forward: vehicle.speed, right: 0), confidence: 1
            )
        }
        if world.signal == .red && (-30...100).contains(world.crossingDistance) {
            detections.append(Detection(
                id: "crossing-01", kind: .pedestrian,
                position: body(forward: world.crossingDistance, right: world.pedestrianX - world.x, up: 0.85),
                dimensions: BodyPosition(forward: 0.55, left: 0.55, up: 1.7),
                relativeVelocity: velocity(forward: 0, right: 16.0 / 9), confidence: 1
            ))
        }
        return PerceptionFrame(source: "Simulated", detections: detections)
    }
}

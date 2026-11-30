import AppKit
import ProtostarPerception
import ProtostarSimulation
import RealityKit
import SwiftUI

struct RoadScene: View {
    var model: CockpitModel

    @StateObject private var scene = RoadEntities()

    var body: some View {
        GeometryReader { geometry in
            sceneView(aspectRatio: geometry.size.width / max(geometry.size.height, 1))
        }
    }

    private func sceneView(aspectRatio: CGFloat) -> some View {
        let world = model.world
        let perception = model.perception ? model.perceptionFrame : nil
        let instruments = InstrumentReadings(model)
        let navigation = NavigationReadings(model, tracks: perception?.detections.count)
        let settings = CabinSettings(model)
        return RealityView { content in
            content.camera = .virtual
            content.add(scene.root)
            scene.frameCabin(aspectRatio: aspectRatio)
            scene.apply(world, perception: perception, instruments: instruments, navigation: navigation, settings: settings)
        } update: { _ in
            scene.frameCabin(aspectRatio: aspectRatio)
            scene.apply(world, perception: perception, instruments: instruments, navigation: navigation, settings: settings)
        }
        .realityViewCameraControls(.none)
        .gesture(SpatialTapGesture().targetedToAnyEntity().onEnded { hit in
            guard let control = CabinControl(rawValue: hit.entity.name) else { return }
            control.activate(model)
        })
    }
}

@MainActor
private final class RoadEntities: ObservableObject {
    private let driverFieldOfView: Float = 55
    private let minimumDriverAspect: Float = 1.62
    let root = Entity()
    private let camera = PerspectiveCamera()
    private let cabin = CabinInterior()
    private var lastInstruments: InstrumentReadings?
    private var lastNavigation: NavigationReadings?
    private var lastSettings: CabinSettings?
    private var lastProjection: ProjectionReadings?
    private var traffic: [Int: Entity] = [:]
    private let detectionRoot = Entity()
    private var detections: [String: Entity] = [:]
    private let markings = Entity()
    private let scenery = Entity()
    private let crossing = Entity()
    private let green = Entity()
    private let red = Entity()
    private let pedestrian = Entity()
    private let unitBox = MeshResource.generateBox(size: 1)

    init() {
        root.addChild(camera)
        camera.camera.fieldOfViewInDegrees = driverFieldOfView
        camera.camera.near = 0.025
        camera.camera.far = 290
        root.addChild(cabin.root)
        let keyLight = DirectionalLight()
        keyLight.light.intensity = 1600
        keyLight.look(at: .zero, from: [-5, 9, 6], relativeTo: nil)
        root.addChild(keyLight)

        root.addChild(flat([110, 0.14, 480], at: [0, -0.19, -95], color: 0xc8ceca))
        root.addChild(flat([11.5, 0.12, 480], at: [0, -0.07, -95], color: 0x565f64))
        for side: Float in [-1, 1] {
            root.addChild(flat([1.8, 0.18, 480], at: [side * 6.65, -0.04, -95], color: 0xaeb6b3))
            root.addChild(flat([0.08, 0.015, 480], at: [side * 5.48, 0, -95], color: 0xbac3be))
        }

        root.addChild(markings)
        for index in -9...26 {
            for x: Float in [-1.85, 1.85] {
                markings.addChild(flat([0.09, 0.014, 3.1], at: [x, 0, -Float(index) * 10], color: 0xe1e7e2))
            }
        }
        root.addChild(scenery)
        for index in -3...8 {
            let z = -Float(index) * 24
            for side: Float in [-1, 1] {
                let height = Float(5 + abs(index * 17 + Int(side) * 9) % 16)
                let setback = Float(19 + abs(index * 7 + Int(side) * 3) % 12)
                let blockX = side * setback
                let blockZ = z - side * 5
                let depth = index.isMultiple(of: 3) ? Float(10) : Float(7.8)
                let stone: UInt32 = index.isMultiple(of: 2) ? 0xb3bebd : 0xaab6b9
                scenery.addChild(flat([8, height, depth], at: [blockX, height / 2, blockZ], color: stone))
                scenery.addChild(flat([8.21, 0.22, depth + 0.21], at: [blockX, height, blockZ], color: 0x909ea1))
                for level in 1...Int(height / 2) {
                    let y = Float(level) * 1.9 - 0.42
                    let facade = blockX - side * 4.01
                    scenery.addChild(flat([0.025, 0.68, depth - 1.55], at: [facade, y, blockZ], color: 0x8a9da3))
                    scenery.addChild(flat([6.55, 0.68, 0.026], at: [blockX, y, blockZ + depth / 2 + 0.01], color: 0x8c9da4))
                    for bay: Float in [-1, 0, 1] {
                        scenery.addChild(flat([0.043, 0.71, 0.14], at: [facade, y, blockZ + bay * 1.76], color: stone))
                    }
                }
                scenery.addChild(flat([0.24, 2.5, 0.23], at: [side * 9.3, 1.25, z], color: 0x646e62))
                let foliage = ModelEntity(mesh: .generateSphere(radius: 1.05), materials: [
                    UnlitMaterial(color: color(side < 0 ? 0x748e81 : 0x81998c)),
                ])
                foliage.position = [side * 9.3, 2.9, z]
                foliage.scale = [1, 1.45, 1]
                scenery.addChild(foliage)
            }
        }

        root.addChild(crossing)
        for index in -7...7 {
            crossing.addChild(flat([0.42, 0.021, 3.15], at: [Float(index) * 0.7, 0, 0], color: 0xe2e6de))
        }
        crossing.addChild(flat([0.13, 4.2, 0.13], at: [6, 2.1, 3.7], color: 0x495355))
        crossing.addChild(flat([0.32, 0.82, 0.26], at: [6, 4.3, 3.7], color: 0x202a2a))
        green.addChild(flat([0.19, 0.21, 0.025], at: [6, 4.06, 3.846], color: 0x71ffd3))
        red.addChild(flat([0.19, 0.21, 0.025], at: [6, 4.54, 3.846], color: 0xff655b))
        crossing.addChild(green)
        crossing.addChild(red)
        pedestrian.addChild(rounded([0.47, 0.83, 0.34], at: [0, 1.02, 0], color: 0x416d79, radius: 0.13))
        pedestrian.addChild(rounded([0.31, 0.33, 0.30], at: [0, 1.57, 0], color: 0xc7ad94, radius: 0.13))
        for x: Float in [-0.13, 0.13] {
            pedestrian.addChild(rounded([0.15, 0.66, 0.15], at: [x, 0.35, 0], color: 0x323a40, radius: 0.05))
        }
        crossing.addChild(pedestrian)

        root.addChild(detectionRoot)
    }

    func frameCabin(aspectRatio: CGFloat) {
        guard aspectRatio > 0 else { return }
        let aspect = Float(aspectRatio)
        let halfVerticalAngle = driverFieldOfView * .pi / 360
        let aspectScale = max(1, minimumDriverAspect / aspect)
        let framedFieldOfView = atan(tan(halfVerticalAngle) * aspectScale) * 360 / .pi
        if camera.camera.fieldOfViewInDegrees != framedFieldOfView {
            camera.camera.fieldOfViewInDegrees = framedFieldOfView
        }
    }

    func apply(_ world: World, perception: PerceptionFrame?, instruments: InstrumentReadings,
               navigation: NavigationReadings, settings: CabinSettings) {
        let x = Float(world.x)
        let yaw = Float(world.heading)
        let offset = Float(world.distance)
        markings.position.z = offset.truncatingRemainder(dividingBy: 10)
        scenery.position.z = offset.truncatingRemainder(dividingBy: 24)
        crossing.position.z = -Float(world.crossingDistance)
        green.isEnabled = world.signal == .green
        red.isEnabled = world.signal == .red
        pedestrian.isEnabled = world.signal == .red
        pedestrian.position.x = Float(world.pedestrianX)

        let eye: SIMD3<Float> = [x - 0.32, 1.56, 0.89]
        let rotation = simd_quatf(angle: -yaw, axis: [0, 1, 0])
        cabin.root.position = eye
        cabin.root.orientation = rotation
        camera.position = eye
        camera.orientation = rotation * simd_quatf(angle: -0.195, axis: [1, 0, 0])
        cabin.update(heading: world.heading, volume: settings.volume, temperature: settings.temperature,
                     mode: settings.mode, suspension: settings.suspension)
        updateDisplays(instruments: instruments, navigation: navigation, settings: settings)

        for (id, entity) in traffic where !world.traffic.contains(where: { $0.id == id }) {
            entity.isEnabled = false
        }
        let colors: [UInt32] = [0x779e98, 0xc6c9bb, 0x717f8c, 0x9aaab7, 0xc1b69f, 0x738d7f, 0xa4b0b1]
        for actor in world.traffic {
            let entity: Entity
            if let existing = traffic[actor.id] {
                entity = existing
            } else {
                entity = vehicle(color: colors[actor.id % colors.count], van: actor.van)
                traffic[actor.id] = entity
                root.addChild(entity)
            }
            entity.isEnabled = true
            entity.position = [Float(actor.x), 0, -Float(Road.relativeDistance(actor.distance, from: world.distance))]
        }

        detectionRoot.isEnabled = perception != nil
        let objects = perception?.detections ?? []
        let activeIDs = Set(objects.map(\.id))
        for id in Array(detections.keys) where !activeIDs.contains(id) {
            detections.removeValue(forKey: id)?.removeFromParent()
        }
        let c = cos(yaw), s = sin(yaw)
        for object in objects {
            let entity = detections[object.id] ?? detectionBox(kind: object.kind)
            if detections[object.id] == nil {
                detectionRoot.addChild(entity)
                detections[object.id] = entity
            }
            let forward = Float(object.position.forward), left = Float(object.position.left)
            entity.position = [x + s * forward - c * left, Float(object.position.up), -(c * forward + s * left)]
            entity.scale = [Float(object.dimensions.left) + 0.15, Float(object.dimensions.up) + 0.12,
                            Float(object.dimensions.forward) + 0.16]
        }
    }

    private func updateDisplays(instruments: InstrumentReadings, navigation: NavigationReadings,
                                settings: CabinSettings) {
        if instruments != lastInstruments {
            cabin.cluster.draw(InstrumentArt(readings: instruments), width: 500, height: 140)
            lastInstruments = instruments
        }
        if navigation != lastNavigation {
            cabin.consoleScreen.draw(NavigationArt(readings: navigation), width: 510, height: 284)
            lastNavigation = navigation
        }
        if settings != lastSettings {
            cabin.controlsDisplay.draw(ControlReadoutArt(settings: settings), width: 530, height: 66)
            lastSettings = settings
        }
        cabin.projection.entity.isEnabled = settings.hud
        let projection = ProjectionReadings(speed: instruments.speed, distance: navigation.distance, reverse: navigation.reverse)
        if settings.hud && projection != lastProjection {
            cabin.projection.draw(ProjectionArt(readings: projection), width: 320, height: 146)
            lastProjection = projection
        }
    }

    private func vehicle(color body: UInt32, van: Bool) -> Entity {
        let entity = Entity()
        let length: Float = van ? 5.2 : 4.55
        let cabinHeight: Float = van ? 1.0 : 0.64
        entity.addChild(flat([2.04, 0.012, length + 0.2], at: [0, 0.01, 0], color: 0x3b4549))
        entity.addChild(rounded([1.95, 0.65, length], at: [0, 0.62, 0], color: body, radius: 0.26))
        entity.addChild(rounded([1.63, cabinHeight, van ? 3.7 : 2.48],
                                at: [0, 0.93 + cabinHeight / 2, van ? 0.3 : 0.14], color: 0x213942, radius: 0.24))
        entity.addChild(rounded([1.52, 0.09, van ? 3.25 : 1.41],
                                at: [0, 0.94 + cabinHeight, van ? 0.3 : 0.12], color: van ? body : 0x45636e, radius: 0.043))
        for x: Float in [-0.95, 0.95] {
            for z in [-length * 0.29, length * 0.29] {
                let tire = ModelEntity(mesh: .generateCylinder(height: 0.24, radius: 0.36),
                                       materials: [SimpleMaterial(color: color(0x262e30), isMetallic: false)])
                tire.position = [x, 0.36, z]
                tire.orientation = simd_quatf(angle: .pi / 2, axis: [0, 0, 1])
                entity.addChild(tire)
                let hub = ModelEntity(mesh: .generateCylinder(height: 0.04, radius: 0.23),
                                      materials: [SimpleMaterial(color: color(0xb3c0be), isMetallic: true)])
                hub.position = [x * 1.13, 0.36, z]
                hub.orientation = tire.orientation
                entity.addChild(hub)
            }
        }
        entity.addChild(flat([1.52, 0.066, 0.11], at: [0, 0.74, length / 2 - 0.015], color: 0xf55e51))
        entity.addChild(flat([1.53, 0.059, 0.09], at: [0, 0.74, -length / 2 + 0.012], color: 0xe4fffa))
        return entity
    }

    private func detectionBox(kind: DetectionKind) -> Entity {
        let box = Entity()
        let ink: UInt32 = kind == .pedestrian ? 0xffb573 : 0x91ffdf
        for side: Float in [-0.5, 0.5] {
            for end: Float in [-0.5, 0.5] {
                box.addChild(flat([0.016, 1, 0.012], at: [side, 0, end], color: ink))
                box.addChild(flat([1, 0.016, 0.012], at: [0, side, end], color: ink))
                box.addChild(flat([0.016, 0.016, 1], at: [side, end, 0], color: ink))
            }
        }
        return box
    }

    private func flat(_ size: SIMD3<Float>, at position: SIMD3<Float>, color hex: UInt32) -> ModelEntity {
        let entity = ModelEntity(mesh: unitBox, materials: [UnlitMaterial(color: color(hex))])
        entity.position = position
        entity.scale = size
        return entity
    }

    private func rounded(_ size: SIMD3<Float>, at position: SIMD3<Float>, color hex: UInt32, radius: Float) -> ModelEntity {
        let entity = ModelEntity(mesh: .generateBox(size: size, cornerRadius: radius),
                                 materials: [SimpleMaterial(color: color(hex), roughness: 0.38, isMetallic: false)])
        entity.position = position
        return entity
    }

    private func color(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
                blue: Double(hex & 255) / 255, alpha: 1)
    }
}

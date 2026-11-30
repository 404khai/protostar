import AppKit
import ProtostarSimulation
import RealityKit

@MainActor
final class CabinInterior {
    let root = Entity()
    let wheel = Entity()
    let cluster = CockpitSurface(width: 0.46, height: 0.129, radius: 0.012)
    let consoleScreen = CockpitSurface(width: 0.56, height: 0.312, radius: 0.014)
    let projection = CockpitSurface(width: 0.48, height: 0.22, radius: 0, transparent: true)
    let controlsDisplay = CockpitSurface(width: 0.53, height: 0.066, radius: 0.004)
    private var dials: [CabinControl: Entity] = [:]

    private let leather = CabinFinish(0x232a2e, roughness: 0.88)
    private let softTouch = CabinFinish(0x3c474b, roughness: 0.74)
    private let pearl = CabinFinish(0xd5ddda, roughness: 0.48)
    private let coolGray = CabinFinish(0x819096, roughness: 0.53)
    private let aluminum = CabinFinish(0xbcc9cc, roughness: 0.30, metal: true)
    private let black = CabinFinish(0x151e22, roughness: 0.70)
    private let glass = CabinFinish(0x142126, roughness: 0.22)
    private let glow: UInt32 = 0x81cdc0

    init() {
        root.name = "Driver cabin"
        buildDash()
        buildSteeringWheel()
        buildConsole()
        buildWindshield()

        let fill = DirectionalLight()
        fill.light.intensity = 510
        fill.look(at: [0, -0.4, -1.2], from: [-1, 0.6, 0.3], relativeTo: nil)
        root.addChild(fill)
    }

    func update(heading: Double, volume: Double, temperature: Double,
                mode: DriveMode, suspension: Suspension) {
        wheel.orientation = simd_quatf(angle: -0.25, axis: [1, 0, 0])
            * simd_quatf(angle: -Float(heading) * 4.3, axis: [0, 0, 1])
        point(.volume, progress: volume / 100)
        point(.climate, progress: (temperature - 16) / 12)
        point(.mode, progress: Double(DriveMode.allCases.firstIndex(of: mode) ?? 1) / 2)
        point(.suspension, progress: Double(Suspension.allCases.firstIndex(of: suspension) ?? 1) / 2)
    }

    private func point(_ control: CabinControl, progress: Double) {
        dials[control]?.orientation = simd_quatf(angle: Float((progress - 0.5) * -4.7), axis: [0, 1, 0])
    }

    private func buildDash() {
        let upper: [(Float, Float, Float)] = [
            (1.62, -0.36, -1.94), (1.58, -0.322, -1.73), (1.53, -0.27, -1.38),
            (1.45, -0.278, -1.18), (1.42, -0.31, -1.125),
        ]
        let fascia: [(Float, Float, Float)] = [
            (1.42, -0.31, -1.125), (1.43, -0.346, -1.087),
            (1.43, -0.423, -1.071), (1.39, -0.51, -1.105), (1.32, -0.545, -1.19),
        ]
        root.addChild(loft(upper, finish: softTouch))
        root.addChild(loft(fascia, finish: pearl))
        root.addChild(loft([(1.38, -0.511, -1.11), (1.36, -0.57, -1.145), (1.29, -0.70, -1.23)], finish: leather))
        root.addChild(box([2.90, 0.71, 0.22], at: [0.12, -0.74, -1.34], radius: 0.105, finish: black))
        root.addChild(box([2.82, 0.11, 1.84], at: [0.12, -0.95, -0.64], radius: 0.052, finish: leather))

        let ventRows: [(Float, Float, Float)] = [
            (1.426, -0.342, -1.085), (1.427, -0.365, -1.081), (1.428, -0.393, -1.076),
        ]
        root.addChild(loft(ventRows, finish: black))
        root.addChild(loft([(1.425, -0.337, -1.086), (1.426, -0.341, -1.085)], finish: aluminum))
        let lightRows: [(Float, Float, Float)] = [
            (1.426, -0.394, -1.076), (1.427, -0.397, -1.075),
        ]
        root.addChild(loft(lightRows, material: UnlitMaterial(color: cabinColor(glow))))
        for row in 0..<2 {
            let y: Float = -0.353 - Float(row) * 0.011
            root.addChild(loft([(1.422, y, -1.078), (1.425, y - 0.002, -1.076)], finish: coolGray))
        }
        for side: Float in [-1, 1] {
            let door = box([0.19, 0.38, 1.78], at: [side * 0.98 + 0.12, -0.44, -0.65], radius: 0.085, finish: pearl)
            door.orientation = simd_quatf(angle: side * -0.12, axis: [0, 1, 0])
            root.addChild(door)
            root.addChild(box([0.21, 0.11, 1.4], at: [side * 0.95 + 0.12, -0.36, -0.60],
                              radius: 0.054, finish: leather))
            root.addChild(box([0.035, 0.004, 1.31], at: [side * 0.86 + 0.12, -0.415, -0.55],
                              radius: 0.002, material: UnlitMaterial(color: cabinColor(glow))))
            root.addChild(box([0.065, 0.043, 0.24], at: [side * 0.84 + 0.12, -0.42, -0.88],
                              radius: 0.018, finish: aluminum))
            root.addChild(box([0.046, 0.024, 0.17], at: [side * 0.82 + 0.12, -0.42, -0.88],
                              radius: 0.011, finish: black))
        }

        let binnacle = Entity()
        binnacle.position = [-0.21, -0.174, -1.197]
        binnacle.orientation = simd_quatf(angle: -0.12, axis: [1, 0, 0])
        binnacle.addChild(box([0.534, 0.15, 0.24], at: [0, -0.07, -0.093], radius: 0.055, finish: softTouch))
        binnacle.addChild(box([0.514, 0.163, 0.095], at: .zero, radius: 0.035, finish: softTouch))
        binnacle.addChild(box([0.482, 0.144, 0.017], at: [0, 0, 0.050], radius: 0.014, finish: aluminum))
        binnacle.addChild(box([0.469, 0.137, 0.014], at: [0, 0, 0.059], radius: 0.012, finish: glass))
        cluster.entity.position.z = 0.068
        binnacle.addChild(cluster.entity)
        root.addChild(binnacle)
    }

    private func buildWindshield() {
        for side: Float in [-1, 1] {
            let upperX: Float = side < 0 ? -0.57 : 0.78
            let lowerX: Float = side < 0 ? -1.17 : 1.36
            let upper: SIMD3<Float> = [upperX, 0.32, -0.93]
            let lower: SIMD3<Float> = [lowerX, -0.325, -1.80]
            root.addChild(beam(from: upper, to: lower, width: 0.135, depth: 0.11, finish: leather))
            root.addChild(beam(from: upper + [side * -0.040, -0.012, 0.028],
                               to: lower + [side * -0.045, -0.017, 0.027],
                               width: 0.058, depth: 0.065, finish: coolGray))
        }
        root.addChild(box([1.70, 0.13, 0.49], at: [0.15, 0.365, -0.91], radius: 0.058, finish: leather))
        root.addChild(box([1.57, 0.036, 0.26], at: [0.15, 0.305, -0.95], radius: 0.016, finish: softTouch))
        root.addChild(box([0.110, 0.14, 0.066], at: [0.27, 0.27, -1.025], radius: 0.018, finish: black))
        let mirror = Entity()
        mirror.position = [0.27, 0.218, -0.98]
        mirror.addChild(box([0.355, 0.089, 0.043], at: .zero, radius: 0.030, finish: leather))
        let mirrorGlass = CockpitSurface(width: 0.32, height: 0.061, radius: 0.016)
        mirrorGlass.entity.position.z = 0.025
        mirrorGlass.draw(RearMirrorArt(), width: 240, height: 46)
        mirror.addChild(mirrorGlass.entity)
        root.addChild(mirror)

        let hood = box([1.63, 0.14, 1.12], at: [0.12, -0.445, -2.26], radius: 0.068, finish: pearl)
        hood.orientation = simd_quatf(angle: -0.095, axis: [1, 0, 0])
        root.addChild(hood)
        projection.entity.position = [-0.13, -0.092, -2.25]
        root.addChild(projection.entity)
    }

    private func buildSteeringWheel() {
        wheel.position = [-0.214, -0.424, -0.834]
        wheel.scale = .init(repeating: 0.88)
        root.addChild(wheel)
        root.addChild(box([0.21, 0.105, 0.37], at: [-0.214, -0.437, -1.01], radius: 0.050, finish: black))

        wheel.addChild(rim(xRadius: 0.277, yRadius: 0.284, thickness: 0.032, z: 0, finish: leather))
        wheel.addChild(rim(xRadius: 0.255, yRadius: 0.262, thickness: 0.0027, z: 0.021, finish: coolGray))
        for side: Float in [-1, 1] {
            wheel.addChild(beam(from: [side * 0.069, -0.020, -0.007], to: [side * 0.251, 0.012, -0.002],
                                width: 0.068, depth: 0.041, finish: aluminum))
            wheel.addChild(box([0.075, 0.036, 0.011], at: [side * 0.170, 0.009, 0.025],
                               radius: 0.010, finish: black))
            for i in -1...1 {
                wheel.addChild(box([0.005, 0.013, 0.003],
                                   at: [side * 0.170 + Float(i) * 0.014, 0.009, 0.032],
                                   radius: 0.001, finish: coolGray))
            }
            wheel.addChild(beam(from: [side * 0.047, -0.050, -0.013], to: [side * 0.103, -0.235, -0.003],
                                width: 0.037, depth: 0.036, finish: aluminum))
        }
        wheel.addChild(box([0.209, 0.147, 0.078], at: [0, 0, 0.010], radius: 0.036, finish: black))
        wheel.addChild(box([0.199, 0.135, 0.026], at: [0, 0.002, 0.043], radius: 0.013, finish: softTouch))
        let mark = CockpitSurface(width: 0.062, height: 0.041, radius: 0, transparent: true)
        mark.entity.position = [0, 0.006, 0.058]
        mark.draw(WheelMark(), width: 120, height: 80)
        wheel.addChild(mark.entity)
        wheel.addChild(box([0.015, 0.022, 0.018], at: [0, 0.291, 0.019], radius: 0.006, finish: aluminum))
    }

    private func buildConsole() {
        let display = Entity()
        display.position = [0.475, -0.319, -1.161]
        display.orientation = simd_quatf(angle: 0.16, axis: [0, 1, 0])
            * simd_quatf(angle: -0.22, axis: [1, 0, 0])
        display.addChild(box([0.61, 0.351, 0.076], at: [0, 0, 0.002], radius: 0.027, finish: pearl))
        display.addChild(box([0.588, 0.338, 0.027], at: [0, 0, 0.042], radius: 0.013, finish: aluminum))
        display.addChild(box([0.573, 0.325, 0.016], at: [0, 0, 0.055], radius: 0.007, finish: glass))
        consoleScreen.entity.position.z = 0.065
        display.addChild(consoleScreen.entity)
        addHit(.perception, size: [0.56, 0.31, 0.009], at: [0, 0, 0.071], to: display)
        root.addChild(display)

        let tunnel = Entity()
        tunnel.position = [0.475, -0.535, -1.023]
        tunnel.orientation = simd_quatf(angle: 0.17, axis: [0, 1, 0])
            * simd_quatf(angle: -0.16, axis: [1, 0, 0])
        tunnel.addChild(box([0.638, 0.25, 0.96], at: [0, -0.136, 0.14], radius: 0.115, finish: pearl))
        tunnel.addChild(box([0.608, 0.070, 0.79], at: [0, -0.010, 0.12], radius: 0.034, finish: aluminum))
        tunnel.addChild(box([0.567, 0.024, 0.73], at: [0, 0.029, 0.12], radius: 0.011, finish: softTouch))
        tunnel.addChild(box([0.511, 0.013, 0.228], at: [0, 0.044, 0.125], radius: 0.006, finish: aluminum))
        for side: Float in [-1, 1] {
            tunnel.addChild(box([0.0025, 0.0025, 0.64], at: [side * 0.279, 0.045, 0.12],
                                radius: 0.001, material: UnlitMaterial(color: cabinColor(glow))))
        }

        let knobControls: [CabinControl] = [.volume, .climate, .mode, .suspension]
        for (index, control) in knobControls.enumerated() {
            let x = (Float(index) - 1.5) * 0.129
            let knob = Entity()
            knob.position = [x, 0.050, 0.088]
            knob.addChild(cylinder(radius: 0.049, height: 0.014, at: [0, 0.007, 0], finish: black))
            knob.addChild(cylinder(radius: 0.046, height: 0.029, at: [0, 0.028, 0], finish: aluminum))
            knob.addChild(cylinder(radius: 0.038, height: 0.0045, at: [0, 0.044, 0], finish: pearl))
            for tick in 0..<36 {
                let angle = Float(tick) * 2 * .pi / 36
                let notch = box([0.0017, 0.022, 0.0025],
                                at: [sin(angle) * 0.046, 0.028, cos(angle) * 0.046],
                                radius: 0.0008, finish: coolGray)
                notch.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
                knob.addChild(notch)
            }
            knob.addChild(box([0.0030, 0.002, 0.017], at: [0, 0.047, -0.025], radius: 0.0009,
                              material: UnlitMaterial(color: cabinColor(glow))))
            tunnel.addChild(knob)
            dials[control] = knob
            addHit(control, size: [0.115, 0.103, 0.11], at: [x, 0.099, 0.088], to: tunnel)
        }
        controlsDisplay.entity.position = [0, 0.072, 0.196]
        controlsDisplay.entity.orientation = simd_quatf(angle: -.pi * 0.35, axis: [1, 0, 0])
        tunnel.addChild(controlsDisplay.entity)

        let selector = CockpitSurface(width: 0.37, height: 0.053, radius: 0.008)
        let switchOffset: Float = -0.052
        selector.entity.position = [switchOffset, 0.071, 0.289]
        selector.entity.orientation = simd_quatf(angle: -.pi * 0.32, axis: [1, 0, 0])
        selector.draw(DriveSwitchArt(), width: 375, height: 58)
        tunnel.addChild(selector.entity)
        let switches: [CabinControl] = [.gear, .cruise, .pause, .hud]
        for (index, control) in switches.enumerated() {
            let x = switchOffset + (Float(index) - 1.5) * 0.091
            tunnel.addChild(box([0.068, 0.020, 0.039], at: [x, 0.054, 0.345], radius: 0.006, finish: black))
            tunnel.addChild(box([0.056, 0.010, 0.018], at: [x, 0.068, 0.347], radius: 0.004, finish: aluminum))
            addHit(control, size: [0.083, 0.055, 0.102], at: [x, 0.075, 0.311], to: tunnel)
        }
        root.addChild(tunnel)
    }

    private func addHit(_ control: CabinControl, size: SIMD3<Float>, at position: SIMD3<Float>, to parent: Entity) {
        let target = Entity()
        target.name = control.rawValue
        target.position = position
        target.components.set(InputTargetComponent())
        target.components.set(CollisionComponent(shapes: [.generateBox(size: size)]))
        parent.addChild(target)
    }

    private func loft(_ sections: [(Float, Float, Float)], finish: CabinFinish) -> ModelEntity {
        loft(sections, material: finish.material)
    }

    private func loft(_ sections: [(Float, Float, Float)], material: any Material) -> ModelEntity {
        let steps = 28
        var rows: [[SIMD3<Float>]] = []
        for (width, y, z) in sections {
            rows.append((0...steps).map { index in
                let u = Float(index) / Float(steps) * 2 - 1
                let sweep = u * u
                return [0.13 + u * width, y - sweep * 0.068, z - sweep * 0.32]
            })
        }
        return surface(rows, material: material)
    }

    private func rim(xRadius: Float, yRadius: Float, thickness: Float, z: Float, finish: CabinFinish) -> ModelEntity {
        let rows: [[SIMD3<Float>]] = (0...96).map { index in
            let a = Float(index) / 96 * .pi * 2
            let x = cos(a)
            let y = sin(a)
            let flatY = y < 0 ? max(y, -0.89) : y
            return (0...16).map { side in
                let b = Float(side) / 16 * .pi * 2
                let radius = cos(b) * thickness
                return [x * (xRadius + radius), flatY * yRadius + y * radius, z + sin(b) * thickness]
            }
        }
        return surface(rows, material: finish.material)
    }

    private func surface(_ rows: [[SIMD3<Float>]], material: any Material) -> ModelEntity {
        let columns = rows[0].count
        var indices: [UInt32] = []
        var normals: [SIMD3<Float>] = []
        for row in rows.indices {
            for column in 0..<columns {
                let tangent = rows[row][min(column + 1, columns - 1)] - rows[row][max(column - 1, 0)]
                let section = rows[min(row + 1, rows.count - 1)][column] - rows[max(row - 1, 0)][column]
                normals.append(simd_normalize(simd_cross(section, tangent)))
                guard row < rows.count - 1, column < columns - 1 else { continue }
                let a = UInt32(row * columns + column)
                let b = a + UInt32(columns)
                indices += [a, b, a + 1, a + 1, b, b + 1]
            }
        }
        var descriptor = MeshDescriptor()
        descriptor.positions = MeshBuffers.Positions(rows.flatMap { $0 })
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.primitives = .triangles(indices)
        guard let mesh = try? MeshResource.generate(from: [descriptor]) else { return ModelEntity() }
        return ModelEntity(mesh: mesh, materials: [material])
    }

    private func beam(from start: SIMD3<Float>, to end: SIMD3<Float>,
                      width: Float, depth: Float, finish: CabinFinish) -> ModelEntity {
        let offset = end - start
        let part = box([width, simd_length(offset), depth], at: (start + end) / 2,
                       radius: min(width, depth) * 0.43, finish: finish)
        part.orientation = simd_quatf(from: [0, 1, 0], to: simd_normalize(offset))
        return part
    }

    private func cylinder(radius: Float, height: Float, at position: SIMD3<Float>, finish: CabinFinish) -> ModelEntity {
        let entity = ModelEntity(mesh: .generateCylinder(height: height, radius: radius), materials: [finish.material])
        entity.position = position
        return entity
    }

    private func box(_ size: SIMD3<Float>, at position: SIMD3<Float>, radius: Float, finish: CabinFinish) -> ModelEntity {
        box(size, at: position, radius: radius, material: finish.material)
    }

    private func box(_ size: SIMD3<Float>, at position: SIMD3<Float>, radius: Float,
                     material: any Material) -> ModelEntity {
        let entity = ModelEntity(mesh: .generateBox(size: size, cornerRadius: radius), materials: [material])
        entity.position = position
        return entity
    }
}

struct CabinFinish {
    let hex: UInt32
    let roughness: Float
    let metal: Bool

    init(_ hex: UInt32, roughness: Float, metal: Bool = false) {
        self.hex = hex
        self.roughness = roughness
        self.metal = metal
    }

    var material: SimpleMaterial {
        var material = SimpleMaterial(color: cabinColor(hex), roughness: .init(floatLiteral: roughness), isMetallic: metal)
        material.faceCulling = .none
        return material
    }
}

func cabinColor(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: Double(hex >> 16) / 255, green: Double((hex >> 8) & 255) / 255,
            blue: Double(hex & 255) / 255, alpha: 1)
}

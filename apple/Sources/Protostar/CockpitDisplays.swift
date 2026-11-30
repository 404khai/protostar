import ProtostarSimulation
import RealityKit
import SwiftUI

@MainActor
final class CockpitSurface {
    let entity: ModelEntity
    private var texture: TextureResource?
    private let transparent: Bool

    init(width: Float, height: Float, radius: Float, transparent: Bool = false) {
        self.transparent = transparent
        entity = ModelEntity(mesh: .generatePlane(width: width, height: height, cornerRadius: radius))
    }

    func draw<Artwork: View>(_ artwork: Artwork, width: CGFloat, height: CGFloat) {
        let renderer = ImageRenderer(content: artwork.frame(width: width, height: height)
            .environment(\.colorScheme, .dark))
        renderer.scale = 1.5
        renderer.isOpaque = !transparent
        guard let image = renderer.cgImage else { return }
        let options = TextureResource.CreateOptions(semantic: .color, mipmapsMode: .none)
        do {
            if let texture {
                try texture.replace(withImage: image, options: options)
            } else {
                let newTexture = try TextureResource(image: image, options: options)
                var material = UnlitMaterial()
                material.color = .init(texture: .init(newTexture))
                if transparent { material.blending = .transparent(opacity: 1.0) }
                entity.model?.materials = [material]
                texture = newTexture
            }
        } catch {
            texture = nil
        }
    }
}

private let displayMint = Color(red: 0.52, green: 0.87, blue: 0.79)
private let displayInk = Color(red: 0.040, green: 0.091, blue: 0.11)
private let displayWhite = Color(red: 0.87, green: 0.93, blue: 0.94)
private let displayDim = Color(red: 0.54, green: 0.67, blue: 0.70)

struct InstrumentReadings: Equatable {
    let speed: Int
    let battery: Int
    let range: Int
    let power: Int
    let gear: Gear
    let mode: DriveMode
    let paused: Bool
    let cruise: Bool
    let warning: String?

    @MainActor init(_ model: CockpitModel) {
        let world = model.world
        speed = world.speedKmh
        battery = Int(world.battery.rounded())
        range = world.rangeKm
        power = Int((world.power / 5).rounded()) * 5
        gear = model.controls.gear
        mode = model.controls.mode
        paused = model.controls.paused
        cruise = model.controls.cruise
        warning = world.warning
    }
}

struct NavigationReadings: Equatable {
    let distance: Int
    let instruction: String
    let position: Int
    let reverse: Bool
    let red: Bool
    let tracks: Int?

    @MainActor init(_ model: CockpitModel, tracks: Int?) {
        let guidance = model.guidance
        distance = guidance.distance
        instruction = guidance.instruction
        position = Int(guidance.position)
        reverse = guidance.reverse
        red = model.world.signal == .red
        self.tracks = tracks
    }
}

struct CabinSettings: Equatable {
    let volume: Double
    let temperature: Double
    let mode: DriveMode
    let suspension: Suspension
    let hud: Bool

    @MainActor init(_ model: CockpitModel) {
        volume = model.volume
        temperature = model.temperature
        mode = model.controls.mode
        suspension = model.suspension
        hud = model.hud
    }
}

struct ProjectionReadings: Equatable {
    let speed: Int
    let distance: Int
    let reverse: Bool
}

struct InstrumentArt: View {
    let readings: InstrumentReadings

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                engraving(readings.mode.rawValue.uppercased(), size: 14)
                    .foregroundStyle(displayMint)
                Spacer()
                if let warning = readings.warning {
                    engraving(warning, size: 14)
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                    Spacer()
                }
                engraving(readings.paused ? "PAUSED" : readings.cruise ? "CRUISE" : "READY", size: 13)
                    .foregroundStyle(displayMint)
            }
            HStack(spacing: 20) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(readings.speed, format: .number)
                        .font(.system(size: 55, weight: .medium, design: .monospaced))
                    engraving("km/h", size: 13).foregroundStyle(displayDim)
                }
                Text(readings.gear.rawValue)
                    .font(.system(size: 26, weight: .semibold, design: .monospaced))
                    .foregroundStyle(displayMint)
                Spacer(minLength: 3)
                VStack(alignment: .trailing, spacing: 7) {
                    engraving("\(readings.battery)%  /  \(readings.range) km", size: 16)
                    Capsule().fill(displayMint)
                        .frame(width: 96 * Double(readings.battery) / 100, height: 3)
                }
            }
            HStack {
                engraving("PROTOSTAR  /  P.01", size: 13).foregroundStyle(displayDim)
                Spacer()
                engraving("\(readings.power) kW", size: 13).foregroundStyle(displayDim)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .foregroundStyle(displayWhite)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(displayInk)
    }
}

struct NavigationArt: View {
    let readings: NavigationReadings

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                engraving("PROTOSTAR", size: 17).foregroundStyle(displayWhite)
                Spacer()
                engraving("NAVIGATION  /  01", size: 12).foregroundStyle(displayMint)
            }
            .padding(.horizontal, 18)
            .frame(height: 42)

            HStack(spacing: 0) {
                RouteDiagram(readings: readings)
                VStack(alignment: .leading, spacing: 9) {
                    engraving("OBSERVATORY", size: 13).foregroundStyle(displayDim)
                    Text("Drive")
                        .font(.system(size: 35, weight: .light))
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Image(systemName: readings.reverse ? "arrow.down" : "arrow.up")
                            .font(.system(size: 20, weight: .medium))
                        Text("\(readings.distance) m").font(.system(size: 24, weight: .semibold, design: .monospaced))
                    }
                    .foregroundStyle(displayMint)
                    Text(readings.instruction)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(readings.red ? .orange : displayWhite)
                    Spacer(minLength: 0)
                }
                .frame(width: 169, height: 168, alignment: .leading)
                .padding(.leading, 16)
                .padding(.trailing, 8)
            }
            .background(Color(red: 0.061, green: 0.120, blue: 0.14))

            HStack {
                engraving("TEST LOOP   ·   720 m", size: 12).foregroundStyle(displayDim)
                Spacer()
                engraving(readings.tracks.map { "SIMULATED  /  \($0) TRACKS" } ?? "PERCEPTION  OFF", size: 12)
                    .foregroundStyle(readings.tracks == nil ? displayDim : displayMint)
            }
            .padding(.horizontal, 18)
            .frame(height: 38)
        }
        .foregroundStyle(displayWhite)
        .background(displayInk)
    }
}

private struct RouteDiagram: View {
    let readings: NavigationReadings

    var body: some View {
        Canvas { context, size in
            let mid = size.width * 0.51
            let x = { (f: Double) in size.width * f }
            let y = { (f: Double) in size.height * f }
            for line in 0...9 {
                let offset = Double(line) * 17
                var path = Path()
                path.move(to: CGPoint(x: offset, y: 0))
                path.addLine(to: CGPoint(x: offset + 91, y: size.height))
                context.stroke(path, with: .color(displayDim.opacity(0.09)), lineWidth: 1)
            }
            for branch in [0.20, 0.34, 0.52, 0.68, 0.82] {
                var path = Path()
                path.move(to: CGPoint(x: x(0.08), y: y(branch - 0.05)))
                path.addLine(to: CGPoint(x: mid, y: y(branch)))
                path.addLine(to: CGPoint(x: x(0.76), y: y(branch + 0.03)))
                path.addLine(to: CGPoint(x: x(0.95), y: y(branch + 0.02)))
                context.stroke(path, with: .color(displayDim.opacity(0.24)), lineWidth: 2)
            }
            let crossing = y(0.87 - Road.crossing / Road.length * 0.73)
            let ego = y(0.87 - Double(readings.position) / Road.length * 0.73)
            let route = Path { path in
                path.move(to: CGPoint(x: mid, y: y(0.14)))
                path.addLine(to: CGPoint(x: mid, y: y(0.87)))
            }
            context.stroke(route, with: .color(displayMint.opacity(0.28)), style: .init(lineWidth: 13, lineCap: .round))
            context.stroke(route, with: .color(displayMint), style: .init(lineWidth: 3, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: mid - 5, y: crossing - 5, width: 10, height: 10)),
                         with: .color(readings.red ? .orange : .white))
            context.fill(Path(ellipseIn: CGRect(x: mid - 8, y: ego - 8, width: 16, height: 16)), with: .color(displayInk))
            context.fill(Path(ellipseIn: CGRect(x: mid - 5, y: ego - 5, width: 10, height: 10)), with: .color(displayMint))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ProjectionArt: View {
    let readings: ProjectionReadings

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(readings.speed, format: .number)
                    .font(.system(size: 50, weight: .medium, design: .monospaced))
                engraving("km/h", size: 17)
                Text("50").font(.system(size: 19, weight: .bold, design: .monospaced))
                    .padding(6)
                    .overlay(Circle().strokeBorder(lineWidth: 1.8))
                    .padding(.leading, 8)
            }
            Capsule().fill(displayMint.opacity(0.70)).frame(width: 178, height: 1.5)
            Label("\(readings.distance) m", systemImage: readings.reverse ? "arrow.down" : "arrow.up")
                .font(.system(size: 20, weight: .semibold, design: .monospaced))
        }
        .foregroundStyle(Color(red: 0.68, green: 1, blue: 0.87))
        .shadow(color: Color.black.opacity(0.7), radius: 2, y: 1)
        .shadow(color: displayMint.opacity(0.62), radius: 4)
    }
}

struct ControlReadoutArt: View {
    let settings: CabinSettings

    var body: some View {
        HStack(spacing: 0) {
            dial("VOLUME", value: "\(Int(settings.volume))%")
            dial("CLIMATE", value: "\(Int(settings.temperature))°")
            dial("DRIVE", value: settings.mode.rawValue)
            dial("SUSPENSION", value: settings.suspension.rawValue)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(displayInk)
    }

    private func dial(_ title: String, value: String) -> some View {
        VStack(spacing: 4) {
            engraving(title, size: 11).foregroundStyle(displayDim)
            engraving(value, size: 18).foregroundStyle(displayWhite)
        }
        .frame(maxWidth: .infinity)
    }
}

struct DriveSwitchArt: View {
    var body: some View {
        HStack(spacing: 1) {
            ForEach(["GEAR", "CRUISE", "PAUSE", "HUD"], id: \.self) { title in
                engraving(title, size: 13)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.11, green: 0.17, blue: 0.19))
            }
        }
        .foregroundStyle(displayWhite)
        .background(displayInk)
    }
}

struct RearMirrorArt: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.23, green: 0.33, blue: 0.38),
                                Color(red: 0.49, green: 0.60, blue: 0.62),
                                Color(red: 0.20, green: 0.27, blue: 0.31)],
                       startPoint: .top, endPoint: .bottom)
    }
}

struct WheelMark: View {
    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "sparkle").font(.system(size: 42, weight: .light))
            engraving("PROTOSTAR", size: 10)
        }
        .foregroundStyle(displayWhite)
    }
}

private func engraving(_ title: String, size: CGFloat) -> some View {
    Text(title).font(.system(size: size, weight: .medium, design: .monospaced)).tracking(1.0)
}

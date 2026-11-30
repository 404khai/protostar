import ProtostarSimulation
import SwiftUI

let graphite = Color(red: 0.075, green: 0.105, blue: 0.115)
let mint = Color(red: 0.52, green: 0.94, blue: 0.78)

struct Cockpit: View {
    @State private var model = CockpitModel()
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        VStack(spacing: 13) {
            masthead
            HStack(spacing: 9) {
                Cluster(model: model)
                    .frame(width: 253)
                realityPanel
            }
            .padding(7)
            .background(graphite, in: .rect(cornerRadius: 23))
            .shadow(color: .black.opacity(0.23), radius: 14, y: 8)
            HardwareDeck(model: model)
            footer
        }
        .padding(.horizontal, 21)
        .padding(.vertical, 12)
        .background {
            LinearGradient(colors: [Color(white: 0.97), Color(red: 0.75, green: 0.78, blue: 0.78)],
                           startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
        }
        .foregroundStyle(graphite)
        .onChange(of: appearsActive) { _, active in
            if !active { model.clearInput() }
        }
        .task { await model.run() }
    }

    private var masthead: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkle")
                .font(.system(size: 24, weight: .medium))
                .frame(width: 35, height: 32)
            Text("PROTOSTAR")
                .font(.system(size: 19, weight: .semibold))
                .tracking(5)
            Rectangle().fill(graphite.opacity(0.22)).frame(width: 1, height: 20)
            MicroLabel("P.01 / DUAL MOTOR")
                .foregroundStyle(.secondary)
            Spacer()
            Label(model.controls.paused ? "SIMULATION PAUSED" : "SIMULATION LIVE",
                  systemImage: model.controls.paused ? "pause.circle.fill" : "circle.inset.filled")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(1)
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .background(.white.opacity(0.58), in: .capsule)
        }
        .padding(.horizontal, 4)
    }

    private var realityPanel: some View {
        let frame = model.perception ? model.perceptionFrame : nil
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    MicroLabel("02 / SURROUND").foregroundStyle(mint)
                    Text("Reality View").font(.system(size: 19, weight: .medium))
                }
                Spacer()
                HStack(spacing: 2) {
                    ForEach(CameraMode.allCases, id: \.self) { mode in
                        Button { model.camera = mode } label: {
                            Text(mode.rawValue)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(.white.opacity(model.camera == mode ? 0.16 : 0), in: .rect(cornerRadius: 5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(model.camera == mode ? .isSelected : [])
                    }
                }
                .padding(3)
                .background(.black.opacity(0.22), in: .rect(cornerRadius: 7))

                Divider().frame(height: 22).overlay(.white.opacity(0.13))
                Button { model.perception.toggle() } label: {
                    Label("Perception", systemImage: "viewfinder")
                        .foregroundStyle(model.perception ? mint : .white.opacity(0.72))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.perception ? .isSelected : [])
                Button { model.hud.toggle() } label: {
                    Label("HUD", systemImage: "scope")
                        .foregroundStyle(model.hud ? mint : .white.opacity(0.72))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(model.hud ? .isSelected : [])
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white)
            .background(Color(red: 0.12, green: 0.16, blue: 0.17))
            RoadScene(world: model.world, cameraMode: model.camera, perception: frame)
                .background(Color(red: 0.70, green: 0.77, blue: 0.77))
                .overlay(alignment: .topLeading) {
                    if model.hud { hud.padding(15).allowsHitTesting(false) }
                }
                .overlay(alignment: .topTrailing) {
                    if let frame {
                        Label("\(frame.source.uppercased()) · \(frame.detections.count) TRACKS", systemImage: "viewfinder")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(mint)
                            .padding(9)
                            .background(graphite.opacity(0.86), in: .rect(cornerRadius: 7))
                            .padding(15)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if let warning = model.world.warning {
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.white)
                            .padding(9)
                            .background(Color(red: 0.46, green: 0.24, blue: 0.11), in: .rect(cornerRadius: 7))
                            .padding(15)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    RouteStrip(guidance: model.guidance, red: model.world.signal == .red)
                        .padding(15)
                        .allowsHitTesting(false)
                }
                .frame(minHeight: 273)
        }
        .clipShape(.rect(cornerRadius: 16))
    }

    private var hud: some View {
        VStack(alignment: .leading, spacing: 5) {
            MicroLabel("HEADS-UP").foregroundStyle(mint)
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(model.world.speedKmh, format: .number)
                    .font(.system(size: 31, weight: .medium, design: .monospaced))
                Text("km/h").font(.system(size: 10))
                Text("50")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .frame(width: 25, height: 25)
                    .background(.white, in: .circle)
                    .foregroundStyle(graphite)
                    .overlay(Circle().strokeBorder(.red.opacity(0.75), lineWidth: 2))
                    .padding(.leading, 5)
            }
            Label("\(model.guidance.distance) m", systemImage: model.guidance.reverse ? "arrow.down" : "arrow.up")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(graphite.opacity(0.86), in: .rect(cornerRadius: 8))
    }

    private var footer: some View {
        HStack(spacing: 8) {
            MicroLabel("OBSERVATORY DRIVE / TEST LOOP")
            Spacer()
            Text("W A S D  /  ARROWS")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
            Rectangle().fill(graphite.opacity(0.23)).frame(width: 1, height: 10)
            Text("Prototype · Simulation only").font(.system(size: 10))
        }
        .foregroundStyle(graphite.opacity(0.72))
        .padding(.horizontal, 4)
    }
}

struct MicroLabel: View {
    var title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .tracking(1.35)
            .lineLimit(1)
    }
}

private struct Cluster: View {
    let model: CockpitModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                MicroLabel("01 / INSTRUMENTS")
                Spacer()
                Circle().fill(mint).frame(width: 5, height: 5)
                MicroLabel("READY").foregroundStyle(mint)
            }
            .foregroundStyle(.white.opacity(0.65))

            HStack(spacing: 6) {
                ForEach(Gear.allCases, id: \.self) { gear in
                    Button { model.selectGear(gear) } label: {
                        Text(gear.rawValue)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .foregroundStyle(model.controls.gear == gear ? graphite : .white.opacity(0.62))
                            .background(model.controls.gear == gear ? mint : .white.opacity(0.08), in: .rect(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .disabled(model.world.speed > 0.5)
                    .accessibilityAddTraits(model.controls.gear == gear ? .isSelected : [])
                }
            }
            .padding(.top, 15)

            Spacer(minLength: 7)
            HStack {
                turnSignal(.left, symbol: "arrow.left")
                Spacer()
                MicroLabel(model.controls.mode.rawValue.uppercased()).foregroundStyle(mint)
                Spacer()
                turnSignal(.right, symbol: "arrow.right")
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(format: "%02d", model.world.speedKmh))
                    .font(.system(size: 79, weight: .light, design: .monospaced))
                    .tracking(-5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.70)
                Text("km/h")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer(minLength: 9)

            VStack(spacing: 6) {
                HStack {
                    MicroLabel(model.world.power < -1 ? "REGENERATING" : "POWER")
                    Spacer()
                    Text("\(Int(model.world.power.rounded())) kW")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                }
                Meter(fraction: abs(model.world.power) / 100, fill: model.world.power < 0 ? mint : .white.opacity(0.74))
            }
            .foregroundStyle(.white.opacity(0.68))

            Divider().overlay(.white.opacity(0.12)).padding(.vertical, 12)
            HStack(spacing: 14) {
                metric("BATTERY", value: "\(Int(model.world.battery))", unit: "%")
                metric("EST. RANGE", value: "\(model.world.rangeKm)", unit: "km")
            }
            Meter(fraction: model.world.battery / 100, fill: mint).padding(.top, 8)
            Spacer(minLength: 10)
            HStack {
                MicroLabel("TRIP DISTANCE").foregroundStyle(.white.opacity(0.58))
                Spacer()
                Text("\(model.world.tripDistance / 1000, format: .number.precision(.fractionLength(2))) km")
            }
            .font(.system(size: 11, weight: .medium, design: .monospaced))
        }
        .foregroundStyle(.white)
        .padding(15)
        .background(
            LinearGradient(colors: [Color(red: 0.13, green: 0.19, blue: 0.20), graphite],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: .rect(cornerRadius: 16)
        )
    }

    private func metric(_ title: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            MicroLabel(title).foregroundStyle(.white.opacity(0.62))
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 26, weight: .medium, design: .monospaced))
                Text(unit).font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.64))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func turnSignal(_ signal: Signal, symbol: String) -> some View {
        Button { model.signal = model.signal == signal ? nil : signal } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 27, height: 23)
                .foregroundStyle(model.signal == signal ? mint : .white.opacity(0.49))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(signal == .left ? "Left turn signal" : "Right turn signal")
        .accessibilityAddTraits(model.signal == signal ? .isSelected : [])
    }
}

private struct Meter: View {
    let fraction: Double
    let fill: Color

    var body: some View {
        GeometryReader { geometry in
            Capsule().fill(.white.opacity(0.11))
                .overlay(alignment: .leading) {
                    Capsule().fill(fill).frame(width: geometry.size.width * min(max(fraction, 0), 1))
                }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

private struct RouteStrip: View {
    let guidance: RouteGuidance
    let red: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 12) {
                Image(systemName: guidance.reverse ? "arrow.down" : "arrow.up")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(mint)
                    .frame(width: 31, height: 31)
                    .background(mint.opacity(0.12), in: .rect(cornerRadius: 5))
                VStack(alignment: .leading, spacing: 3) {
                    MicroLabel("NAV / LOOP 01").foregroundStyle(.white.opacity(0.62))
                    Text(guidance.instruction).font(.system(size: 13, weight: .semibold))
                }
                Spacer(minLength: 7)
                Text("\(guidance.distance) m").font(.system(size: 13, weight: .medium, design: .monospaced))
            }
            GeometryReader { geometry in
                let width = geometry.size.width
                Capsule().fill(.white.opacity(0.19)).frame(height: 2)
                Circle().fill(red ? .orange : .white.opacity(0.5))
                    .frame(width: 5, height: 5)
                    .position(x: width * Road.crossing / Road.length, y: 1)
                Circle().fill(mint)
                    .frame(width: 7, height: 7)
                    .position(x: width * guidance.position / Road.length, y: 1)
            }
            .frame(height: 5)
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(width: 251)
        .background(graphite.opacity(0.88), in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }
}

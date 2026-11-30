import ProtostarSimulation
import SwiftUI

struct HardwareDeck: View {
    @Bindable var model: CockpitModel

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    MicroLabel("03 / DRIVE CONTROLS")
                    Spacer()
                    Text(model.controls.cruise ? "Cruise · 50 km/h" : model.controls.gear == .park ? "Select D to drive" : "Manual control")
                        .foregroundStyle(graphite.opacity(0.72))
                }
                HStack(spacing: 6) {
                    pedal(.left, label: "Steer left", icon: "arrow.left", iconOnly: true)
                    pedal(.right, label: "Steer right", icon: "arrow.right", iconOnly: true)
                    pedal(.brake, label: "Brake", icon: "arrow.down")
                    pedal(.accelerate, label: "Accelerate", icon: "arrow.up")
                }
                HStack(spacing: 6) {
                    Button(action: model.toggleCruise) {
                        Label(model.controls.cruise ? "End cruise" : "Demo cruise", systemImage: "steeringwheel")
                    }
                    .disabled(model.controls.gear != .drive && model.world.speed > 0.5)
                    Button(action: model.togglePause) {
                        Label(model.controls.paused ? "Resume" : "Pause",
                              systemImage: model.controls.paused ? "play.fill" : "pause.fill")
                    }
                    Spacer(minLength: 0)
                    Button(action: model.reset) {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .accessibilityLabel("Reset simulation")
                }
                .buttonStyle(DeckButtonStyle())
            }
            .font(.system(size: 11, weight: .medium))
            .frame(minWidth: 300, maxWidth: .infinity)

            Divider().frame(height: 88)
            rotary("VOLUME", icon: "speaker.wave.2", value: $model.volume, range: 0...100, step: 1,
                   display: model.volume == 0 ? "Off" : "\(Int(model.volume))%")
            Divider().frame(height: 88)
            rotary("CLIMATE", icon: "thermometer.medium", value: $model.temperature, range: 16...28, step: 0.5,
                   display: model.temperature.formatted(.number.precision(.fractionLength(0...1))) + "°C")
            Divider().frame(height: 88)
            driveMode
            Divider().frame(height: 88)
            suspension
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background {
            RoundedRectangle(cornerRadius: 17)
                .fill(LinearGradient(colors: [Color(white: 0.96), Color(red: 0.72, green: 0.76, blue: 0.76)],
                                     startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(.white.opacity(0.65)))
        }
        .shadow(color: .black.opacity(0.14), radius: 6, y: 4)
    }

    private func pedal(_ input: DrivingInput, label: String, icon: String, iconOnly: Bool = false) -> some View {
        let pressed: Bool = switch input {
        case .left: model.controls.steering < 0
        case .right: model.controls.steering > 0
        case .brake: model.controls.brake > 0
        case .accelerate: model.controls.throttle > 0
        }
        return Label(label, systemImage: icon)
            .labelStyle(PedalLabelStyle(iconOnly: iconOnly))
            .frame(maxWidth: iconOnly ? nil : .infinity)
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .foregroundStyle(pressed ? .white : graphite)
            .background(pressed ? graphite : .white.opacity(0.48), in: .rect(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(graphite.opacity(0.13)))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in model.pedal(input, pressed: true) }
                    .onEnded { _ in model.pedal(input, pressed: false) }
            )
            .accessibilityRepresentation {
                Toggle(label, isOn: Binding(
                    get: { model.accessibilityPedals.contains(input) },
                    set: { model.setAccessibilityPedal(input, pressed: $0) }
                ))
                .disabled(model.controls.paused)
                .accessibilityHint("Turn on to hold; turn off to release.")
            }
            .help("Hold to \(label.lowercased())")
    }

    private func rotary(_ label: String, icon: String, value: Binding<Double>,
                        range: ClosedRange<Double>, step: Double, display: String) -> some View {
        VStack(spacing: 5) {
            MicroLabel(label)
            DetentedDial(label: label, icon: icon, value: value, range: range, step: step, display: display)
            Text(display).font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
        .frame(width: 80)
    }

    private var driveMode: some View {
        let modes = DriveMode.allCases
        let index = modes.firstIndex(of: model.controls.mode) ?? 1
        return VStack(alignment: .leading, spacing: 6) {
            MicroLabel("DRIVE MODE")
            HStack(spacing: 7) {
                Button(action: model.cycleMode) {
                    Knob(angle: Double(index - 1) * 64, icon: "gauge.with.dots.needle.50percent")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cycle drive mode")
                .accessibilityValue(model.controls.mode.rawValue)

                VStack(alignment: .leading, spacing: 2) {
                    ForEach(modes, id: \.self) { mode in
                        Button { model.setMode(mode) } label: {
                            Text(mode.rawValue)
                                .font(.system(size: 10, weight: model.controls.mode == mode ? .bold : .regular))
                                .foregroundStyle(model.controls.mode == mode ? .white : graphite)
                                .frame(width: 49)
                                .padding(.vertical, 3)
                                .background(model.controls.mode == mode ? graphite.opacity(0.85) : .clear,
                                            in: .rect(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(model.controls.mode == mode ? .isSelected : [])
                    }
                }
            }
        }
    }

    private var suspension: some View {
        VStack(alignment: .leading, spacing: 6) {
            MicroLabel("SUSPENSION")
            VStack(spacing: 2) {
                ForEach(Suspension.allCases, id: \.self) { setting in
                    Button { model.suspension = setting } label: {
                        Text(setting.rawValue)
                            .font(.system(size: 11, weight: model.suspension == setting ? .semibold : .regular))
                            .foregroundStyle(model.suspension == setting ? .white : graphite)
                            .frame(width: 82)
                            .padding(.vertical, 4)
                            .background(model.suspension == setting ? graphite.opacity(0.85) : .clear,
                                        in: .rect(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(model.suspension == setting ? .isSelected : [])
                }
            }
            .padding(3)
            .background(.black.opacity(0.08), in: .rect(cornerRadius: 6))
            .help("Suspension preference; does not change simulation physics")
        }
    }
}

private struct PedalLabelStyle: LabelStyle {
    var iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon
            if !iconOnly { configuration.title }
        }
    }
}

private struct DeckButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(configuration.isPressed ? 0.12 : 0.42),
                        in: .rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(graphite.opacity(0.12)))
    }
}

private struct DetentedDial: View {
    let label: String
    let icon: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let display: String
    @State private var startingValue: Double?

    var body: some View {
        let span = range.upperBound - range.lowerBound
        Knob(angle: (value - range.lowerBound) / span * 270 - 135, icon: icon)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if startingValue == nil { startingValue = value }
                        let offset = (drag.translation.width - drag.translation.height) / 150 * span
                        set((startingValue ?? value) + offset)
                    }
                    .onEnded { _ in startingValue = nil }
            )
            .accessibilityLabel(label)
            .accessibilityValue(display)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: set(value + step)
                case .decrement: set(value - step)
                @unknown default: break
                }
            }
            .help("Drag to adjust \(label.lowercased())")
    }

    private func set(_ candidate: Double) {
        value = min(max((candidate / step).rounded() * step, range.lowerBound), range.upperBound)
    }
}

private struct Knob: View {
    let angle: Double
    let icon: String

    var body: some View {
        ZStack {
            Circle().fill(graphite.opacity(0.88))
            ForEach(0..<36) { index in
                Capsule()
                    .fill(.white.opacity(index.isMultiple(of: 3) ? 0.54 : 0.24))
                    .frame(width: 1, height: 4)
                    .offset(y: -27)
                    .rotationEffect(.degrees(Double(index) * 10))
            }
            Circle().fill(
                AngularGradient(colors: [Color(white: 0.91), Color(white: 0.59), Color(white: 0.97),
                                         Color(white: 0.73), Color(white: 0.91)], center: .center)
            )
            .overlay(Circle().strokeBorder(.white.opacity(0.66)))
            .padding(4)
            Circle().fill(LinearGradient(colors: [Color(white: 0.92), Color(white: 0.70)],
                                          startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(Circle().strokeBorder(graphite.opacity(0.13)))
                .padding(10)
            Capsule().fill(Color(red: 0.17, green: 0.35, blue: 0.29))
                .frame(width: 3, height: 7)
                .offset(y: -22)
                .rotationEffect(.degrees(angle))
            Image(systemName: icon)
                .font(.system(size: 13, weight: .medium))
        }
        .frame(width: 58, height: 58)
        .shadow(color: .black.opacity(0.23), radius: 3, y: 3)
        .contentShape(.circle)
        .accessibilityElement(children: .ignore)
    }
}

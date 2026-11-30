import SwiftUI

struct Cockpit: View {
    @State private var model = CockpitModel()
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        RoadScene(model: model)
            .background {
                LinearGradient(colors: [Color(red: 0.55, green: 0.70, blue: 0.76),
                                        Color(red: 0.83, green: 0.87, blue: 0.86)],
                               startPoint: .top, endPoint: .center)
            }
            .ignoresSafeArea()
            .accessibilityRepresentation {
                let readings = InstrumentReadings(model)
                VStack {
                    Text("Protostar driver seat")
                    Text("\(readings.speed) kilometers per hour, gear \(readings.gear.rawValue)")
                    Text("Battery \(readings.battery) percent, estimated range \(readings.range) kilometers")
                    if let warning = readings.warning {
                        Text("Driving warning: \(warning)")
                    }
                    Text("\(model.guidance.instruction), \(model.guidance.distance) meters")
                    ForEach(CabinControl.allCases, id: \.self) { control in
                        Button(control.label) { control.activate(model) }
                            .accessibilityValue(control.accessibilityValue(model))
                    }
                    ForEach(DrivingInput.allCases, id: \.self) { input in
                        Toggle(input.label, isOn: Binding(
                            get: { model.accessibilityPedals.contains(input) },
                            set: { model.setAccessibilityPedal(input, pressed: $0) }
                        ))
                        .disabled(model.controls.paused)
                        .accessibilityHint("Turn on to hold; turn off to release.")
                    }
                }
            }
            .onChange(of: appearsActive) { _, active in
                if !active { model.clearInput() }
            }
            .task { await model.run() }
    }
}

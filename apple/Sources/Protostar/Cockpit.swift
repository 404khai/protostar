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
                VStack {
                    Text("Protostar driver seat")
                    Text("\(model.world.speedKmh) kilometers per hour, gear \(model.controls.gear.rawValue)")
                    Text("\(model.guidance.instruction), \(model.guidance.distance) meters")
                    ForEach(CabinControl.allCases, id: \.self) { control in
                        Button(control.label) { control.activate(model) }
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

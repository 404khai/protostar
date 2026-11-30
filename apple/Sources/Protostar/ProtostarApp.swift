import AppKit
import Observation
import ProtostarPerception
import ProtostarSimulation
import SwiftUI

@main
struct ProtostarApp: App {
    var body: some Scene {
        Window("Protostar", id: "cockpit") {
            Cockpit()
                .frame(minWidth: 960, minHeight: 600)
        }
        .defaultSize(width: 1280, height: 760)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
    }
}

enum Suspension: String, CaseIterable {
    case comfort = "Comfort", balanced = "Balanced", firm = "Firm"
}

enum CabinControl: String, CaseIterable {
    case volume, climate, mode, suspension, gear, cruise, pause, hud, perception

    var label: String {
        switch self {
        case .volume: "Adjust volume"
        case .climate: "Adjust climate"
        case .mode: "Cycle drive mode"
        case .suspension: "Cycle suspension mode"
        case .gear: "Select next gear"
        case .cruise: "Toggle demo cruise"
        case .pause: "Pause or resume simulation"
        case .hud: "Toggle windshield HUD"
        case .perception: "Toggle simulated perception"
        }
    }

    @MainActor func accessibilityValue(_ model: CockpitModel) -> String {
        switch self {
        case .volume: "\(Int(model.volume)) percent"
        case .climate: "\(Int(model.temperature)) degrees Celsius"
        case .mode: model.controls.mode.rawValue
        case .suspension: model.suspension.rawValue
        case .gear: model.controls.gear.rawValue
        case .cruise: model.controls.cruise ? "On" : "Off"
        case .pause: model.controls.paused ? "Paused" : "Running"
        case .hud: model.hud ? "On" : "Off"
        case .perception: model.perception ? "On" : "Off"
        }
    }

    @MainActor func activate(_ model: CockpitModel) {
        switch self {
        case .volume: model.volume = model.volume >= 100 ? 0 : min(model.volume + 5, 100)
        case .climate: model.temperature = model.temperature >= 28 ? 16 : model.temperature + 1
        case .mode: model.cycleMode()
        case .suspension:
            let settings = Suspension.allCases
            let next = (settings.firstIndex(of: model.suspension) ?? 0) + 1
            model.suspension = settings[next % settings.count]
        case .gear: model.cycleGear()
        case .cruise: model.toggleCruise()
        case .pause: model.togglePause()
        case .hud: model.hud.toggle()
        case .perception: model.perception.toggle()
        }
    }
}

enum DrivingInput: Hashable, CaseIterable {
    case accelerate, brake, left, right

    var label: String {
        switch self {
        case .accelerate: "Accelerate"
        case .brake: "Brake"
        case .left: "Steer left"
        case .right: "Steer right"
        }
    }

    var opposite: Self {
        switch self {
        case .accelerate: .brake
        case .brake: .accelerate
        case .left: .right
        case .right: .left
        }
    }

    init?(event: NSEvent) {
        switch event.specialKey {
        case .upArrow: self = .accelerate
        case .downArrow: self = .brake
        case .leftArrow: self = .left
        case .rightArrow: self = .right
        default:
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "w": self = .accelerate
            case "s": self = .brake
            case "a": self = .left
            case "d": self = .right
            default: return nil
            }
        }
    }
}

@MainActor @Observable
final class CockpitModel {
    private(set) var world = World()
    private(set) var controls = Controls()
    private let perceptionProvider: any PerceptionProvider
    private var keys: [UInt16: DrivingInput] = [:]
    private(set) var accessibilityPedals: Set<DrivingInput> = []
    private var clock = FixedStepClock()

    var perception = false
    var hud = true
    var volume = 35.0
    var temperature = 21.0
    var suspension = Suspension.balanced

    init(perceptionProvider: any PerceptionProvider = SimulatedPerceptionProvider()) {
        self.perceptionProvider = perceptionProvider
    }

    var guidance: RouteGuidance { RouteGuidance(world: world, gear: controls.gear) }
    var perceptionFrame: PerceptionFrame { perceptionProvider.frame(for: world, gear: controls.gear) }

    func run() async {
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            return self.handleKey(event)
        }
        defer {
            if let monitor { NSEvent.removeMonitor(monitor) }
            clearInput()
        }
        let timer = ContinuousClock()
        var previous = timer.now
        while !Task.isCancelled {
            do { try await timer.sleep(for: .milliseconds(12)) } catch { return }
            let now = timer.now
            let elapsed = previous.duration(to: now).components
            previous = now
            let steps = clock.consume(Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
            if steps > 0 && !controls.paused {
                var next = world
                for _ in 0..<steps { next = Simulation.step(next, controls: controls) }
                world = next
            }
        }
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        guard event.window?.isKeyWindow == true else { return event }
        if event.type == .keyUp {
            guard keys.removeValue(forKey: event.keyCode) != nil else { return event }
        } else {
            guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return event }
            guard let input = DrivingInput(event: event) else {
                return handleShortcut(event) ? nil : event
            }
            if !event.isARepeat { releaseAccessibilityPedals(onAxisOf: input) }
            keys[event.keyCode] = input
        }
        updateManualInput()
        return nil
    }

    private func handleShortcut(_ event: NSEvent) -> Bool {
        let action: () -> Void
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "1": action = { self.selectGear(.park) }
        case "2": action = { self.selectGear(.reverse) }
        case "3": action = { self.selectGear(.neutral) }
        case "4": action = { self.selectGear(.drive) }
        case " ": action = toggleCruise
        case "o": action = { self.perception.toggle() }
        case "h": action = { self.hud.toggle() }
        case "\u{1b}": action = togglePause
        case "0": action = reset
        default: return false
        }
        if !event.isARepeat { action() }
        return true
    }

    func setAccessibilityPedal(_ input: DrivingInput, pressed: Bool) {
        if pressed {
            accessibilityPedals.remove(input.opposite)
            accessibilityPedals.insert(input)
        } else {
            accessibilityPedals.remove(input)
        }
        updateManualInput()
    }

    private func releaseAccessibilityPedals(onAxisOf input: DrivingInput) {
        accessibilityPedals.remove(input)
        accessibilityPedals.remove(input.opposite)
    }

    func clearInput() {
        keys.removeAll()
        accessibilityPedals.removeAll()
        updateManualInput()
    }

    func selectGear(_ gear: Gear) {
        guard world.speed <= 0.5 else { return }
        clearInput()
        controls.selectGear(gear, speed: world.speed)
    }

    func cycleGear() {
        switch controls.gear {
        case .park: selectGear(.drive)
        case .drive: selectGear(.reverse)
        case .reverse: selectGear(.neutral)
        case .neutral: selectGear(.park)
        }
    }

    func toggleCruise() {
        guard controls.gear == .drive || world.speed <= 0.5 else { return }
        clearInput()
        controls.toggleCruise(speed: world.speed)
    }

    func togglePause() {
        clearInput()
        controls.paused.toggle()
    }

    func cycleMode() {
        let modes = DriveMode.allCases
        guard let current = modes.firstIndex(of: controls.mode) else { return }
        controls.mode = modes[(current + 1) % modes.count]
    }

    func reset() {
        clearInput()
        world = World()
        controls = Controls()
        clock = FixedStepClock()
    }

    private func updateManualInput() {
        let input = accessibilityPedals.union(keys.values)
        controls.manual(
            throttle: input.contains(.accelerate) ? 1 : 0,
            brake: input.contains(.brake) ? 1 : 0,
            steering: (input.contains(.right) ? 1 : 0) - (input.contains(.left) ? 1 : 0)
        )
    }
}

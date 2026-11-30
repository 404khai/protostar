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
                .frame(minWidth: 1010, minHeight: 690)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 1280, height: 790)
        .windowResizability(.contentMinSize)
    }
}

enum CameraMode: String, CaseIterable {
    case chase = "Chase", overhead = "Overhead", driver = "Driver", orbit = "Orbit"
}

enum Suspension: String, CaseIterable {
    case comfort = "Comfort", balanced = "Balanced", firm = "Firm"
}

enum Signal { case left, right }

enum DrivingInput: Hashable {
    case accelerate, brake, left, right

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
    private var pedals: Set<DrivingInput> = []
    private(set) var accessibilityPedals: Set<DrivingInput> = []
    private var clock = FixedStepClock()

    var camera = CameraMode.chase
    var perception = false
    var hud = true
    var volume = 35.0
    var temperature = 21.0
    var suspension = Suspension.balanced
    var signal: Signal?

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
            guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty,
                  let input = DrivingInput(event: event) else { return event }
            if !event.isARepeat { releaseAccessibilityPedals(onAxisOf: input) }
            keys[event.keyCode] = input
        }
        updateManualInput()
        return nil
    }

    func pedal(_ input: DrivingInput, pressed: Bool) {
        if pressed {
            if pedals.insert(input).inserted { releaseAccessibilityPedals(onAxisOf: input) }
        } else {
            pedals.remove(input)
        }
        updateManualInput()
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
        pedals.removeAll()
        accessibilityPedals.removeAll()
        updateManualInput()
    }

    func selectGear(_ gear: Gear) {
        guard world.speed <= 0.5 else { return }
        clearInput()
        controls.selectGear(gear, speed: world.speed)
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

    func setMode(_ mode: DriveMode) { controls.mode = mode }

    func reset() {
        clearInput()
        world = World()
        controls = Controls()
        clock = FixedStepClock()
        signal = nil
    }

    private func updateManualInput() {
        let input = pedals.union(keys.values).union(accessibilityPedals)
        controls.manual(
            throttle: input.contains(.accelerate) ? 1 : 0,
            brake: input.contains(.brake) ? 1 : 0,
            steering: (input.contains(.right) ? 1 : 0) - (input.contains(.left) ? 1 : 0)
        )
    }
}

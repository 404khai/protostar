# Protostar

Protostar is a native macOS cockpit for a fictional electric vehicle. Its SwiftUI instrument cluster, HUD, navigation and tactile control deck share a deterministic vehicle simulation with a live RealityKit road scene. This is a simulator, not a real autonomous-driving or vehicle-control system.

## Run on macOS

Requires macOS 15 or later and Xcode 16 or later. Open `apple/Protostar.xcodeproj`, select the **Protostar** scheme and **My Mac**, then press Run. To build and launch from the command line:

```sh
xcodebuild -project apple/Protostar.xcodeproj -scheme Protostar -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath apple/.derived-data build
open apple/.derived-data/Build/Products/Debug/Protostar.app
```

Select **D** and hold **W/S/A/D**, the arrow keys, or the on-screen pedals to drive. **Demo cruise** selects drive and maintains up to 50 km/h until manual input takes over; the car slows for traffic and crossings. **Pause** freezes the world and **Reset** parks at the start. **Chase**, **Overhead**, **Driver**, and **Orbit** change the camera; drag in Orbit to inspect the car. Toggle **HUD** or **Perception** independently. Drag the volume and climate dials to adjust them. These and the suspension preference are cockpit settings, not audio, climate, or suspension simulations.

## Architecture

- **ProtostarSimulation** owns vehicle state, traffic, energy, gear interlocks, and the wrapped Observatory Drive test loop. It advances in fixed 1/30-second steps independently of rendering; the app caps catch-up after stalls.
- **ProtostarPerception** defines the display-facing detection provider and currently derives labeled simulated detections from the same world snapshot. It does not steer, brake or otherwise control the vehicle.
- **Protostar** is the macOS application. RealityKit owns the procedural scene and cameras, not vehicle physics. See [Scene authoring](apple/SceneAuthoring/README.md) for the Reality Composer Pro boundary. Standard RealityKit rendering needs no custom Metal code.

```sh
swift test --package-path apple
```

### Oculus integration

[Oculus](https://github.com/404khai/oculus) currently ships a Python CLI for recorded-video ingestion and a versioned JSON Schema for camera-frame metadata. It does not yet publish world-state detections, an integration transport, or a Swift package. Protostar neither vendors Oculus nor treats raw camera metadata as detection data.

A future adapter should consume Oculus's public world-state contract, validate its schema version, clock domain and validity, and provide consistent read-only snapshots implementing `PerceptionProvider`. Positions, dimensions and relative velocity use metres, metres and metres per second in vehicle-body axes (ISO 8855: forward, left, up), with confidence carried per object. Convert Oculus camera-frame positions to body coordinates using calibration before display. The renderer then maps body coordinates to RealityKit's right/up/negative-forward convention. Protostar's `PerceptionFrame` is an in-process display snapshot, not a wire protocol. The default provider is always labeled **Simulated**.

# Protostar

Protostar is a native macOS driving cockpit for a fictional electric vehicle. The whole window is a RealityKit scene viewed from the driver's seat. SwiftUI renders the instrument and navigation displays onto the cabin's 3D surfaces, and the windshield HUD shares the same deterministic vehicle state. This is a simulator, not a real autonomous-driving or vehicle-control system.

## Run on macOS

Requires macOS 15 or later and Xcode 16 or later. Open `apple/Protostar.xcodeproj`, select the **Protostar** scheme and **My Mac**, then press Run. To build and launch from the command line:

```sh
xcodebuild -project apple/Protostar.xcodeproj -scheme Protostar -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath apple/.derived-data build
open apple/.derived-data/Build/Products/Debug/Protostar.app
```

Press **4** to select Drive, then hold **W/S/A/D** or the arrow keys to drive. **1–4** select Park, Reverse, Neutral, and Drive; **Space** toggles demo cruise, **Esc** pauses or resumes, and **0** resets. **H** toggles the windshield HUD; **O** or a click on the center display toggles simulated perception.

Click the four machined rotary controls to step through volume, climate, drive mode, and suspension; their markers and readouts update in place. The console switches cycle gears, engage cruise, pause, and toggle the HUD. Volume, climate, and suspension are cockpit settings, not audio, climate, or suspension simulations. VoiceOver can activate the same controls and latch or release the driving inputs.

## Architecture

- **ProtostarSimulation** owns vehicle state, traffic, energy, gear interlocks, and the wrapped Observatory Drive test loop. It advances in fixed 1/30-second steps independently of rendering; the app caps catch-up after stalls.
- **ProtostarPerception** defines the display-facing detection provider and currently derives labeled simulated detections from the same world snapshot. It does not steer, brake or otherwise control the vehicle.
- **Protostar** is the macOS application. RealityKit owns the procedural cabin, fixed driver camera, and road—not vehicle physics. See [Scene authoring](apple/SceneAuthoring/README.md) for the Reality Composer Pro boundary. Standard RealityKit rendering needs no custom Metal code.

```sh
swift test --package-path apple
```

### Oculus integration

[Oculus](https://github.com/404khai/oculus) currently ships a Python CLI for recorded-video ingestion and a versioned JSON Schema for camera-frame metadata. It does not yet publish world-state detections, an integration transport, or a Swift package. Protostar neither vendors Oculus nor treats raw camera metadata as detection data.

A future adapter should consume Oculus's public world-state contract, validate its schema version, clock domain and validity, and provide consistent read-only snapshots implementing `PerceptionProvider`. Positions, dimensions and relative velocity use metres, metres and metres per second in vehicle-body axes (ISO 8855: forward, left, up), with confidence carried per object. Convert Oculus camera-frame positions to body coordinates using calibration before display. The renderer then maps body coordinates to RealityKit's right/up/negative-forward convention. Protostar's `PerceptionFrame` is an in-process display snapshot, not a wire protocol. The default provider is always labeled **Simulated**.

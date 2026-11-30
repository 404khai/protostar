# Reality Composer Pro scene authoring

This directory is the placeholder for a Reality Composer Pro content package. The current app builds its road, traffic, and scenery procedurally in `Sources/Protostar/RoadScene.swift` and the driver interior in `Sources/Protostar/CabinInterior.swift`; no external assets are needed.

When authored models are available, create a Reality Composer Pro package here, add its Swift package product to the app target, and load named static scene or vehicle entities from the package bundle. Use metres, Y up and negative Z forward. Keep the camera rig and world-to-entity transforms in the renderer, and keep motion and perception state in their independent Swift modules.

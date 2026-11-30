// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ProtostarCore",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "ProtostarSimulation", targets: ["ProtostarSimulation"]),
        .library(name: "ProtostarPerception", targets: ["ProtostarPerception"]),
    ],
    targets: [
        .target(name: "ProtostarSimulation"),
        .target(name: "ProtostarPerception", dependencies: ["ProtostarSimulation"]),
        .testTarget(name: "ProtostarSimulationTests", dependencies: ["ProtostarSimulation"]),
        .testTarget(name: "ProtostarPerceptionTests", dependencies: ["ProtostarPerception", "ProtostarSimulation"]),
    ]
)

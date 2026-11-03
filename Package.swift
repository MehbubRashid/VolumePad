// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VolumePad",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "CPrivateAPIs"),
        .target(name: "VolumePadCore"),
        .executableTarget(name: "VolumePad", dependencies: ["CPrivateAPIs", "VolumePadCore"]),
        .testTarget(name: "VolumePadCoreTests", dependencies: ["VolumePadCore"]),
    ]
)

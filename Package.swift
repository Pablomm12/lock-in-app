// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LockIn",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "LockInCore", targets: ["LockInCore"]),
        .executable(name: "LockIn", targets: ["LockInApp"])
    ],
    targets: [
        .target(name: "LockInCore"),
        .executableTarget(name: "LockInApp", dependencies: ["LockInCore"]),
        .testTarget(name: "LockInCoreTests", dependencies: ["LockInCore"]),
        .testTarget(name: "LockInAppTests", dependencies: ["LockInApp", "LockInCore"])
    ]
)

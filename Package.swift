// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Noda",
    platforms: [
        .macOS(.v26)
    ],
    products: [
        .library(name: "NodaCore", targets: ["NodaCore"]),
        .executable(name: "Noda", targets: ["Noda"]),
        .executable(name: "NodaCLI", targets: ["NodaCLI"])
    ],
    targets: [
        .target(
            name: "NodaCore",
            path: "Sources/NodaCore"
        ),
        .executableTarget(
            name: "Noda",
            dependencies: ["NodaCore"],
            path: "Sources/Noda"
        ),
        .executableTarget(
            name: "NodaCLI",
            dependencies: ["NodaCore"],
            path: "Sources/NodaCLI"
        ),
        .testTarget(
            name: "NodaCoreTests",
            dependencies: ["NodaCore"],
            path: "Tests/NodaCoreTests"
        )
    ]
)

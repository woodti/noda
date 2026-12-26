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
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.11.1")
    ],
    targets: [
        .target(
            name: "NodaCore",
            path: "Sources/NodaCore"
        ),
        .executableTarget(
            name: "Noda",
            dependencies: [
                "NodaCore",
                .product(name: "Sparkle", package: "Sparkle")
            ],
            path: "Sources/Noda",
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path",
                    "-Xlinker", "-dead_strip"
                ])
            ]
        ),
        .executableTarget(
            name: "NodaCLI",
            dependencies: ["NodaCore"],
            path: "Sources/NodaCLI",
            linkerSettings: [
                .unsafeFlags([
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks",
                    "-Xlinker", "-rpath", "-Xlinker", "@executable_path",
                    "-Xlinker", "-dead_strip"
                ])
            ]
        ),
        .testTarget(
            name: "NodaCoreTests",
            dependencies: ["NodaCore"],
            path: "Tests/NodaCoreTests"
        )
    ]
)

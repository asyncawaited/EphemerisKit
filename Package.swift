// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EphemerisKit",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15)
    ],
    products: [
        .library(name: "EphemerisKit", targets: ["EphemerisKit"]),
        .library(name: "EphemerisKitSolarSystem", targets: ["EphemerisKitSolarSystem"]),
        .library(name: "EphemerisKitDeepSky", targets: ["EphemerisKitDeepSky"]),
        .executable(name: "EphemerisDemo", targets: ["EphemerisDemo"])
    ],
    targets: [
        .target(name: "EphemerisKitCore"),
        .target(
            name: "EphemerisKitSolarSystem",
            dependencies: ["EphemerisKitCore"]
        ),
        .target(
            name: "EphemerisKitDeepSky",
            dependencies: ["EphemerisKitCore"]
        ),
        .target(
            name: "EphemerisKit",
            dependencies: ["EphemerisKitCore", "EphemerisKitSolarSystem", "EphemerisKitDeepSky"]
        ),
        .executableTarget(
            name: "EphemerisDemo",
            dependencies: ["EphemerisKit"]
        ),
        .testTarget(
            name: "EphemerisKitTests",
            dependencies: ["EphemerisKit"],
            resources: [
                .copy("Fixtures/reference_events.json")
            ]
        )
    ]
)

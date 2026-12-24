// swift-tools-version:5.9
// Only for running the logic tests on Linux, without a Mac. The app itself is built from ios/project.yml.
import PackageDescription

let package = Package(
    name: "FerrilyCore",
    targets: [
        .target(name: "FerrilyCore", path: "ios/Ferrily/Model"),
        .testTarget(name: "FerrilyCoreTests", dependencies: ["FerrilyCore"], path: "ios/FerrilyTests"),
    ]
)

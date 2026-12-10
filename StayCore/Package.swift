// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "StayCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "StayCore", targets: ["StayCore"])],
    targets: [
        .target(name: "StayCore"),
        .testTarget(name: "StayCoreTests", dependencies: ["StayCore"]),
    ]
)

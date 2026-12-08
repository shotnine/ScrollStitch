// swift-tools-version: 6.0
// xtool build wrapper (the upstream project uses XcodeGen; see project.yml).
import PackageDescription

let package = Package(
    name: "ScrollStitch",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ScrollStitch", targets: ["ScrollStitchApp"]),
    ],
    targets: [
        .target(name: "ScrollStitchCore", path: "Sources/ScrollStitchCore"),
        .target(
            name: "ScrollStitchApp",
            dependencies: ["ScrollStitchCore"],
            path: "Sources/ScrollStitchApp",
            exclude: ["Info.plist", "LaunchScreen.storyboard"]
        ),
    ]
)

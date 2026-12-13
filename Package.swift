// swift-tools-version: 6.2
import Foundation
import PackageDescription

let package = Package(
    name: "MACWidgets",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "MACWidgetsCore", swiftSettings: [.unsafeFlags(["-application-extension"])]),
        .target(name: "MACWidgetsCards", dependencies: ["MACWidgetsCore"],
                swiftSettings: [.unsafeFlags(["-application-extension"])]),
        // Movement for the app and the screen saver. Widgets cannot use it.
        .target(name: "MACWidgetsScenes", dependencies: ["MACWidgetsCore", "MACWidgetsCards"]),
        .executableTarget(name: "MACWidgetsApp", dependencies: ["MACWidgetsCore", "MACWidgetsCards", "MACWidgetsScenes"]),
        .executableTarget(
            name: "MACWidgetsExtension",
            dependencies: ["MACWidgetsCore", "MACWidgetsCards"],
            swiftSettings: [.unsafeFlags(["-application-extension"])],
            // App extensions start in Foundation's NSExtensionMain, not in main().
            linkerSettings: [
                .unsafeFlags(["-application-extension", "-Xlinker", "-e", "-Xlinker", "_NSExtensionMain"])
            ]
        ),
        // macOS loads a screen saver into a program of its own, so it is a bundle and not a program.
        .executableTarget(
            name: "MACWidgetsSaver",
            dependencies: ["MACWidgetsScenes"],
            linkerSettings: [.linkedFramework("ScreenSaver"), .unsafeFlags(["-Xlinker", "-bundle"])]
        ),
    ]
)

// The Tests folder is not part of the repository, so a fresh copy has to build without it.
if FileManager.default.fileExists(atPath: "\(Context.packageDirectory)/Tests") {
    package.targets += [
        .testTarget(name: "MACWidgetsCoreTests", dependencies: ["MACWidgetsCore"]),
        .testTarget(name: "MACWidgetsExtensionTests", dependencies: ["MACWidgetsExtension"]),
        .testTarget(name: "MACWidgetsAppTests", dependencies: ["MACWidgetsApp"]),
    ]
}

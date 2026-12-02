// swift-tools-version: 6.0
// RubyFunk Host's menu bar item and permission onboarding: a dynamic library the Rust host
// loads at run time (Contents/Frameworks/libRubyFunkHostUI.dylib), its C ABI in
// Sources/CRubyFunkHostUI/include/pf_host_ui.h. `HostUIPreview` runs the same UI without the
// host and renders every screen to PNG offscreen.
// Run scripts/gen-l10n-hostui.sh before `swift build` or `swift test`: it writes the strings.
import PackageDescription

let package = Package(
    name: "RubyFunkHostUI",
    defaultLocalization: "en",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "RubyFunkHostUI", type: .dynamic, targets: ["RubyFunkHostUI"]),
        .executable(name: "HostUIPreview", targets: ["HostUIPreview"]),
    ],
    targets: [
        .target(name: "CRubyFunkHostUI"),
        .target(
            name: "RubyFunkHostUI",
            dependencies: ["CRubyFunkHostUI"],
            resources: [.process("Generated/Strings")],
            linkerSettings: [.linkedFramework("ServiceManagement"), .linkedFramework("CoreAudio")]),
        // The embedded Info.plist lets `-AppleLanguages` pick the language a render shows.
        .executableTarget(
            name: "HostUIPreview",
            dependencies: ["RubyFunkHostUI"],
            exclude: ["Info.plist"],
            linkerSettings: [.unsafeFlags([
                "-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist",
                "-Xlinker", Context.packageDirectory + "/Sources/HostUIPreview/Info.plist",
            ])]),
        .testTarget(name: "RubyFunkHostUITests", dependencies: ["RubyFunkHostUI"]),
    ]
)

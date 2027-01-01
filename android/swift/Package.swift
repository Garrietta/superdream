// swift-tools-version: 6.0
// prepare.py copies this next to the sources it lays out, and fills in the paths between @ signs.
import PackageDescription

let old: [SwiftSetting] = [.swiftLanguageMode(.v5), .unsafeFlags(["-Xcc", "-I@CORE@", "-Xcc", "-I@EMERALD@", "-suppress-warnings"])]
func shim(_ name: String, _ needs: [Target.Dependency] = []) -> Target { .target(name: name, dependencies: needs, swiftSettings: old) }
func game(_ name: String, _ needs: [Target.Dependency], _ flags: [String] = []) -> Target { .target(name: name, dependencies: needs, swiftSettings: old + flags.map { .define($0) }) }
let apple: [Target.Dependency] = ["simd", "Metal", "CoreGraphics", "CoreText", "ImageIO", "QuartzCore", "UIKit", "MetalKit", "CryptoKit", "os", "Darwin", "CoreHaptics", "AVFAudio", "SwiftUI", "UniformTypeIdentifiers", "Compression", "zlib"]

let package = Package(
  name: "Reverie",
  products: [.library(name: "Reverie", type: .dynamic, targets: ["ReverieHost"]), .executable(name: "reverie-check", targets: ["ReverieCheck"])],
  dependencies: [.package(url: "https://github.com/apple/swift-crypto.git", from: "4.0.0")],
  targets: [
    // C headers only. The code is built by android/native/CMakeLists.txt and linked from there.
    .systemLibrary(name: "CReverie"), .systemLibrary(name: "RvGPU"), .systemLibrary(name: "CPlutoVG"), .systemLibrary(name: "Compression"), .systemLibrary(name: "zlib"),
    .systemLibrary(name: "CartridgeCore"), .systemLibrary(name: "EmeraldC"), .systemLibrary(name: "DracoBridge"),
    // Stand-ins for Apple's frameworks.
    shim("Darwin", ["CReverie"]), shim("simd"), shim("SwiftUI"), shim("UniformTypeIdentifiers"), shim("os"), shim("CoreHaptics"), shim("AVFAudio"),
    shim("CryptoKit", [.product(name: "Crypto", package: "swift-crypto")]),
    shim("Metal", ["RvGPU", "simd"]), shim("CoreGraphics", ["CPlutoVG", "simd"]), shim("CoreText", ["CoreGraphics", "CPlutoVG"]), shim("ImageIO", ["CoreGraphics", "CPlutoVG"]),
    shim("QuartzCore", ["Metal", "CoreGraphics"]), shim("UIKit", ["CoreText", "ImageIO", "QuartzCore", "CPlutoVG"]), shim("MetalKit", ["UIKit", "CPlutoVG", "Compression"]),
    // The original game code.
    game("MetalCore", apple), game("Meadow", apple + ["MetalCore"]),
    game("CartridgeUI", apple + ["CartridgeCore"], ["CONSOLE_MODULE"]),
    game("ModelImport", apple + ["DracoBridge"]),
    game("Emerald", apple + ["ModelImport", "CartridgeUI", "MetalCore", "Meadow", "EmeraldC"], ["EMERALD_PACKAGE"]),
    // The Android side.
    .target(name: "ReverieHost", dependencies: apple + ["Emerald", "CartridgeUI", "RvGPU", "CartridgeCore"], swiftSettings: old, linkerSettings: [.unsafeFlags(["-L@NATIVE@"])]),
    .executableTarget(name: "ReverieCheck", dependencies: ["ReverieHost"], swiftSettings: old),
  ]
)

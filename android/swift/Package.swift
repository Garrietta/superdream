// swift-tools-version: 6.0
// prepare.py copies this next to the sources it lays out, and fills in the paths between @ signs.
import PackageDescription

let test = Context.environment["REVERIE_TEST"] != nil, phone = Context.environment["REVERIE_ANDROID"] != nil
let old: [SwiftSetting] = [.swiftLanguageMode(.v5), .unsafeFlags(["-Xcc", "-I@CORE@", "-Xcc", "-I@EMERALD@", "-suppress-warnings"])] + (test ? [.define("REVERIE_TEST")] : [])
// The C half goes in as one group, since its parts call each other.
// By path, because the Swift SDK brings an older copy under the same name.
let cxx = (Context.environment["ANDROID_NDK_HOME"] ?? "") + "/toolchains/llvm/prebuilt/linux-x86_64/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so"
let native = ["-L@NATIVE@", "-L@NATIVE@/mgba", "-Xlinker", "--start-group", "-lreverie_core", "-lreverie_gpu", "-lreverie_vector", "-lreverie_compression", "-lreverie_models", "-lmgba", "-Xlinker", "--end-group", "-lvulkan", "-lm"] + (phone ? ["-lreverie_bridge", "-landroid", "-llog", "-laaudio", cxx, "-Xlinker", "--start-group", "-lcurl", "-lssl", "-lcrypto", "-Xlinker", "--end-group", "-Xlinker", "-z", "-Xlinker", "max-page-size=16384", "-Xlinker", "-z", "-Xlinker", "defs"] : ["-lstdc++", "-lpthread"])
func shim(_ name: String, _ needs: [Target.Dependency] = []) -> Target { .target(name: name, dependencies: needs, swiftSettings: old) }
func game(_ name: String, _ needs: [Target.Dependency], _ flags: [String] = []) -> Target { .target(name: name, dependencies: needs, swiftSettings: old + flags.map { .define($0) }) }
let apple: [Target.Dependency] = ["simd", "Metal", "CoreGraphics", "CoreText", "ImageIO", "QuartzCore", "UIKit", "MetalKit", "CryptoKit", "os", "ReverieLibc", "CoreHaptics", "AVFAudio", "SwiftUI", "UniformTypeIdentifiers", "Compression", "zlib"]

let package = Package(
  name: "Reverie",
  products: [.library(name: "Reverie", type: .dynamic, targets: ["ReverieHost"]), .executable(name: "reverie-check", targets: ["ReverieCheck"])],
  dependencies: [.package(url: "https://github.com/apple/swift-crypto.git", from: "4.0.0")],
  targets: [
    // C headers only. The code is built by android/native/CMakeLists.txt and linked from there.
    .systemLibrary(name: "CReverie"), .systemLibrary(name: "RvGPU"), .systemLibrary(name: "CPlutoVG"), .systemLibrary(name: "Compression"), .systemLibrary(name: "zlib"),
    .systemLibrary(name: "CartridgeCore"), .systemLibrary(name: "EmeraldC"), .systemLibrary(name: "DracoBridge"),
    // Stand-ins for Apple's frameworks.
    shim("ReverieLibc", ["CReverie"]), shim("simd"), shim("SwiftUI"), shim("UniformTypeIdentifiers"), shim("os"), shim("CoreHaptics"), shim("AVFAudio"),
    shim("CryptoKit", [.product(name: "Crypto", package: "swift-crypto")]),
    shim("Metal", ["RvGPU", "simd"]), shim("CoreGraphics", ["CPlutoVG", "simd"]), shim("CoreText", ["CoreGraphics", "CPlutoVG"]), shim("ImageIO", ["CoreGraphics", "CPlutoVG"]),
    shim("QuartzCore", ["Metal", "CoreGraphics"]), shim("UIKit", ["CoreText", "ImageIO", "QuartzCore", "CPlutoVG"]), shim("MetalKit", ["UIKit", "CPlutoVG", "Compression"]),
    // The original game code.
    game("MetalCore", apple), game("Meadow", apple + ["MetalCore"]),
    game("CartridgeUI", apple + ["CartridgeCore"], ["CONSOLE_MODULE"]),
    game("ModelImport", apple + ["DracoBridge"]),
    // People from the player's own model files.
    .target(name: "ReverieCast", dependencies: ["ModelImport", "ImageIO", "CoreGraphics", "simd", "ReverieLibc"], swiftSettings: old),
    game("Emerald", apple + ["ModelImport", "ReverieCast", "CartridgeUI", "MetalCore", "Meadow", "EmeraldC"], ["EMERALD_PACKAGE"]),
    // The Android side.
    .target(name: "ReverieHost", dependencies: apple + ["Emerald", "ReverieCast", "CartridgeUI", "RvGPU", "CartridgeCore", "CReverie"], swiftSettings: old, linkerSettings: [.unsafeFlags(native)]),
    .executableTarget(name: "ReverieCheck", dependencies: ["ReverieHost"], swiftSettings: old),
  ]
)

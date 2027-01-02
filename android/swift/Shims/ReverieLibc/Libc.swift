// Names of Apple's C library that Linux and Android spell differently.
#if canImport(Android)
@_exported import Android
#else
@_exported import Glibc
#endif

@_exported import Foundation
import CReverie
/// Refuses a link as the last part of a path. Folders above it are the app's own.
public let O_NOFOLLOW_ANY = O_NOFOLLOW
public let RENAME_EXCL: UInt32 = 1
public func renamex_np(_ a: UnsafePointer<CChar>, _ b: UnsafePointer<CChar>, _ flags: UInt32) -> Int32 { reverie_renameat(AT_FDCWD, a, AT_FDCWD, b, flags) }
public func renameatx_np(_ x: Int32, _ a: UnsafePointer<CChar>, _ y: Int32, _ b: UnsafePointer<CChar>, _ flags: UInt32) -> Int32 { reverie_renameat(x, a, y, b, flags) }
extension dirent { public var d_namlen: UInt16 { withUnsafeBytes(of: d_name) { UInt16($0.firstIndex(of: 0) ?? $0.count) } } }
/// No copy on write here, so callers fall back to copying.
public func clonefile(_ a: UnsafePointer<CChar>, _ b: UnsafePointer<CChar>, _ flags: UInt32) -> Int32 { errno = EOPNOTSUPP; return -1 }

/// There is no Objective-C memory pool to drain.
@inline(__always) public func autoreleasepool<R>(invoking f: () throws -> R) rethrows -> R { try f() }

extension ProcessInfo {
  public enum ThermalState: Int, Sendable { case nominal = 0, fair, serious, critical }
  /// The host copies Android's thermal status here.
  nonisolated(unsafe) public static var reportedThermalState = ThermalState.nominal
  public var thermalState: ThermalState { Self.reportedThermalState }
  nonisolated(unsafe) public static var reportedPowerSaving = false
  public var isLowPowerModeEnabled: Bool { Self.reportedPowerSaving }
  public static let thermalStateDidChangeNotification = NSNotification.Name("Thermal")
}

/// Where the app may keep files. The host sets this before anything else runs.
public enum ReverieFolders {
  /// Files that came with the app, and the app's own version.
  nonisolated(unsafe) public static var assets = URL(fileURLWithPath: "."), version = "0"
  nonisolated(unsafe) public static var support = FileManager.default.temporaryDirectory.appendingPathComponent("Reverie", isDirectory: true)
}
extension URL {
  public static var applicationSupportDirectory: URL { ReverieFolders.support }
  public func startAccessingSecurityScopedResource() -> Bool { false }
  public func stopAccessingSecurityScopedResource() {}
}

/// mmap as Apple declares it. Android's headers promise a pointer that is never nil, and hide MAP_FAILED.
public let mapFailed = UnsafeMutableRawPointer(bitPattern: -1)
public func mapFile(_ at: UnsafeMutableRawPointer?, _ length: Int, _ access: Int32, _ flags: Int32, _ file: Int32, _ offset: Int) -> UnsafeMutableRawPointer? { mmap(at, length, access, flags, file, off_t(offset)) }

/// How much work the picture of the world may be. The host sets it from the player's choice.
/// For the light check (Home → Light check): which part of the sunlight is left out for a moment.
public enum ReverieLight {
  nonisolated(unsafe) public static var mode = 0
  public static let names = ["As it is", "Shadows drawn anew each time", "No clouds", "Shadows with more distance", "Sun everywhere", "One brush for all"]
  public static var distance: Float { mode == 3 ? 0.0015 : mode == 4 ? 0.5 : 0 }
}
public enum ReveriePicture {
  /// Pixels drawn for the 3D picture before it is enlarged to the window. A phone's cover screen has 2.5 million, an unfolded one 4.5.
  nonisolated(unsafe) public static var limit = 3.0e6
  /// 2 while the picture comes at half speed, because a steady 30 a second looks smoother than 35 to 50 at uneven times.
  nonisolated(unsafe) public static var stride = 1.0
  public static func share(_ width: Int, _ height: Int) -> Double { min(1, (limit / Double(max(1, width * height))).squareRoot()) }
}

/// Notes on a file, called the way Apple does, with a position that Linux doesn't have.
public func getxattr(_ path: String, _ name: String, _ value: UnsafeMutableRawPointer?, _ size: Int, _ position: UInt32, _ options: Int32) -> Int { Int(reverie_note_read(path, name, value, size)) }
public func setxattr(_ path: String, _ name: String, _ value: UnsafeRawPointer?, _ size: Int, _ position: UInt32, _ options: Int32) -> Int32 { reverie_note_write(path, name, value, size) }

// What the game asks of the console around it, for a phone that has no iPhone library screen.
import Darwin
import UIKit
import simd

@MainActor public protocol ShelfCamera: AnyObject { var shelfProjection: simd_float4x4? { get }; var awaitsProjection: Bool { get } }
@MainActor public func isOpeningFromLibrary(_ modal: UIViewController?) -> Bool { false }
public enum GameAudioSession { public static func activate() throws {} }

extension SaveBackup {
  static func recover(_ game: Cartridge) throws {
    guard !game.study && !game.rescuePreview else { return }
    try SaveBackup(root: Library.directory, rom: game.url, digest: game.digest, slot: game.slot).recover()
  }
}

/// The host's door to the cartridge folder and the graphics pack store.
@MainActor public enum ReverieShelf {
  public static func open(_ packages: [GamePackage.Type]) { Library.recognizes = { d in packages.contains { $0.revision == d } }; Library.label = { d in packages.first { $0.revision == d }?.label } }
  public static func games() throws -> [Cartridge] { try Library.entries() }
  public static func add(_ url: URL) throws -> Cartridge { try Library.importROM(url) }
  public static func content(_ p: GamePackage.Type) throws -> URL? { try InstalledContent.validatedRoot(for: p.revision, storage: Library.directory) { try p.validate($0) } }
  /// Finds the current public pack, downloads what is missing and installs it. Reports bytes so far and in all.
  public static func fetch(_ p: GamePackage.Type, progress: @escaping @Sendable (Int64, Int64) -> Void) async throws -> URL {
    let revision = p.revision; guard let pack = try await PackCatalog.lookup(for: revision) else { throw PackCatalog.Failure.unavailable }
    let all = pack.transferBytes, store = ContentStore(storage: Library.directory, assemble: p.artworkAssembly), temporary = Library.directory.appendingPathComponent("Incoming")
    try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    return try await pack.install(in: store, for: revision, directory: temporary, protocolClass: nil, progress: { progress($0, all) }, validate: { try p.validate($0) })
  }
}

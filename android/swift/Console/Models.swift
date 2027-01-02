// The player's own models: the original importer's work, told and steered with plain values, so that an Android screen
// can show it. Models come only from what the player picks and never leave the phone.
import Foundation
import UIKit

@MainActor public final class ReverieModels {
  public enum Failure: LocalizedError { case closed, unsupported; public var errorDescription: String? { self == .closed ? "Add your game and the 3D graphics first." : "This game has no models to replace." } }
  private let package: GamePackage.Type, store: ContentStore, installed: (URL) -> Void
  private var session: PersonalSession?, opening: Task<Void, Never>?, busy: String?, trouble: String?, mine = [String](), base: URL?
  /// Go on to install as soon as the pack is built.
  private var finishing = false
  /// Lists are long. They are told only when they differ from the last time.
  private var toldList = 0, toldState = 0

  public init(_ package: GamePackage.Type, installed: @escaping (URL) -> Void) { self.package = package; self.installed = installed; store = ContentStore(storage: Library.directory, assemble: package.artworkAssembly) }

  // MARK: Steps
  /// Reads what is installed and which models the game has. Needs the cartridge, for its names.
  public func open(_ game: Cartridge) {
    (toldList, toldState, trouble, finishing) = (0, 0, nil, false); if session != nil || opening != nil { return }; busy = "Reading the list of models"
    let package = package, store = store, revision = game.digest, rom = game.url
    opening = Task {
      defer { opening = nil; busy = nil }
      do {
        let (adapter, generation, root, mine) = try await Task.detached(priority: .userInitiated) { () throws -> (any PersonalArtwork, String, URL, [String]) in
          guard let status = try store.status(for: revision), !status.isDisabled else { throw Failure.closed }
          let base = try store.publicRoot(for: revision, generation: status.generation)
          guard let adapter = try package.personalArtwork(rom: rom, root: base) else { throw Failure.unsupported }
          let active = try InstalledContent.folder(status.generation, in: InstalledContent.store(revision, storage: store.storage))
          return (adapter, status.generation, base, try adapter.installedModels(in: active).filter(\.personal).map { $0.slot.name + " " + $0.slot.detail })
        }.value
        self.mine = mine; base = root
        let s = PersonalSession(adapter: adapter, store: store, revision: revision, generation: generation, beforeChange: {}, installed: { [weak self] in self?.installed($0) }); session = s; s.prepare()
      } catch { trouble = error.localizedDescription }
    }
  }
  /// Takes everything out again, back to the public graphics.
  public func remove(_ game: Cartridge) {
    if opening != nil || session?.activity != nil { return }; let store = store, revision = game.digest, package = package; busy = "Putting the public models back"; session = nil
    opening = Task {
      do { let root = try await Task.detached(priority: .userInitiated) { try store.removeOverlay(for: revision) { try package.validate($0) } }.value; installed(root) } catch { trouble = error.localizedDescription }
      opening = nil; busy = nil; let said = trouble; open(game); trouble = said
    }
  }
  /// A finished pack, made here or with the original's tools.
  public func add(pack: URL, _ game: Cartridge) {
    if opening != nil || session?.activity != nil { return }; let store = store, revision = game.digest, package = package; busy = "Checking and installing the pack"; session = nil
    opening = Task {
      do { let root = try await Task.detached(priority: .userInitiated) { try store.install(pack, for: revision, expectedKind: .overlay) { try package.validate($0) } }.value; installed(root) } catch { trouble = error.localizedDescription }
      opening = nil; busy = nil; let said = trouble; open(game); trouble = said
    }
  }
  public func scan(kind: String, _ urls: [URL]) { trouble = nil; guard let session, let k = PersonalInput.Kind(rawValue: kind) else { return }; session.scan(k, urls: urls) }
  public var matching: Bool { session?.stage == .matches }
  /// Uses a file for the model it matches, or leaves it out.
  public func choose(_ path: String, on: Bool) { guard let s = session, let row = s.candidates.first(where: { $0.path == path }), let slot = s.targets[path] ?? row.suggestions.first else { return }; s.assign(row, to: on ? slot : nil) }
  public func chooseAll(_ on: Bool) { if on { session?.selectMatches() } else { session?.clearSelection() } }
  public func convert() { session?.convert() }
  public func keep(_ slot: String) { if let s = session, let m = s.results[slot] { s.toggle(m) } }
  public func keepAll(movingOnly: Bool) { session?.selectUsable(animatedOnly: movingOnly) }
  public func finish() { guard let s = session, s.stage == .motion, !s.included.isEmpty else { return }; finishing = true; s.build() }
  public func resume() { session?.resume() }
  public func discard() { session?.discard() }
  public func back() { finishing = false; trouble = nil; session?.back() }
  public func cancel() { finishing = false; session?.cancel() }
  public func close() { if session?.activity == nil { session = nil } }

  // MARK: Telling
  /// What changed since the last call. Call it a few times a second while the screen is open.
  public func news() -> [String: Any]? {
    if let s = session, finishing, s.stage == .archive, s.activity == nil { if s.message == nil { s.install() } else { finishing = false } }
    if let s = session, finishing, s.stage == .installed { finishing = false }
    var out: [String: Any] = ["mine": mine.count]; var h = Hasher(); let s = session
    func put(_ k: String, _ v: (any Hashable)?) { if let v { out[k] = v; h.combine(k); h.combine(AnyHashable(v)) } }
    put("stage", s.map { "\($0.stage)" } ?? "closed"); put("busy", busy ?? s?.activity); put("detail", s?.detail); put("done", s?.fraction.map { ($0 * 200).rounded() / 200 }); put("trouble", trouble ?? s?.message)
    put("stopping", s?.cancelling ?? false); put("saved", (s?.stage == .source ? s?.job?.choices.count : nil) ?? 0)
    if let s {
      switch s.stage {
      case .matches: put("chosen", s.selected.count); put("files", s.candidates.count); put("unmatched", s.matches.unmatched); put("conflicts", s.matches.conflicts)
      case .motion, .archive, .installed: put("chosen", s.included.count); put("files", s.job?.choices.count ?? 0); put("failed", s.failures.count)
      case .source: break
      }
      var l = Hasher(), rows = [[String: Any]]()
      if s.stage == .matches {
        for c in s.candidates.prefix(3000) { let slot = s.targets[c.path] ?? c.suggestions.first, on = s.picked(c), t = slot.flatMap { s.titles[$0] }; l.combine(c.path); l.combine(slot); l.combine(on)
          rows.append(["id": c.path, "name": t.map { "\($0.name) \($0.detail)" } ?? "No match", "note": c.path, "on": on, "can": slot != nil && c.supportedSize, "warn": c.conflict]) }
      } else if s.stage == .motion || s.stage == .archive {
        for c in s.job?.choices ?? [] { let t = s.titles[c.slot], r = s.results[c.slot], bad = s.failures[c.slot]; l.combine(c.slot); l.combine(r?.source); l.combine(bad); l.combine(s.included.contains(c.slot))
          rows.append(["id": c.slot, "name": t.map { "\($0.name) \($0.detail)" } ?? c.slot, "note": bad ?? r.map { $0.report.status == .staticPose ? "Stands still." : $0.report.note.hasPrefix("The battle rig") ? "Moves in battle." : $0.report.note } ?? "Waiting", "on": s.included.contains(c.slot), "can": r != nil && r?.report.status != .unsupported, "warn": bad != nil,
            "face": r.map { $0.folder.appendingPathComponent("face.png").path } ?? ""]) }
      }
      l.combine("\(s.stage)"); let list = l.finalize(); if list != toldList { toldList = list; out["rows"] = rows }
    }
    h.combine(mine.count); let state = h.finalize(); if state == toldState, out["rows"] == nil { return nil }; toldState = state; return out
  }
}

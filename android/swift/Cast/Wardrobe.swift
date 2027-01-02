// The player's own people and things: which files there are, what they stand for, and the finished models in the app's folder.
// Everything stays on the phone.
import Foundation
import ModelImport
import ReverieLibc
import simd

/// What the game asks.
public enum ReveriePeople {
  /// Reads a file of the graphics pack. The game sets this, since it knows how they are packed.
  nonisolated(unsafe) public static var read: (URL) throws -> Data = { try Data(contentsOf: $0, options: .mappedIfSafe) }
  static var folder: URL { ReverieFolders.support.appendingPathComponent("People", isDirectory: true) }
  struct Kept { let id: Int, folder: URL, source: String, note: String }
  /// Folders are named after the person and the time, so that a new one never stands where the game remembers an old one.
  static func kept() -> [Kept] {
    let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []; var newest = [Int: (Int, Kept)]()
    for u in all { let p = u.lastPathComponent.split(separator: "-").compactMap { Int($0) }; guard p.count == 2, let d = try? Data(contentsOf: u.appendingPathComponent("about.json")), let a = (try? JSONSerialization.jsonObject(with: d)) as? [String: String], p[1] > newest[p[0]]?.0 ?? -1 else { continue }; newest[p[0]] = (p[1], Kept(id: p[0], folder: u, source: a["source"] ?? "", note: a["note"] ?? "")) }
    return newest.values.map(\.1).sorted { $0.id < $1.id }
  }
  private static func looks() -> [Int: URL] {
    var out = [Int: URL](); for k in kept() { for slot in Role.isThing(k.id) ? Role.uses(k.id).map(\.slot) : Role.looks(k.id).map(\.slot) { let u = k.folder.appendingPathComponent("\(slot)", isDirectory: true); if FileManager.default.fileExists(atPath: u.appendingPathComponent("scene.json").path) { out[slot] = u } } }; return out
  }
  private static let lock = NSLock()
  nonisolated(unsafe) private static var throwers = [Int: URL](), balls = [Int: URL]()
  /// Puts the player's people over those of the graphics pack.
  public static func dress(_ packs: [Int32: URL]) -> [Int32: URL] {
    let mine = looks(); lock.withLock { throwers = mine.filter { $0.key >= 410 && $0.key < 2000 }; balls = mine.filter { (2001...2102).contains($0.key) } }; var out = packs; for (k, u) in mine where k < 240 { out[Int32(k)] = u }; return out
  }
  /// Whether the player has a figure for this person, also where the graphics pack has none.
  public static func stands(_ id: Int) -> Bool { kept().contains { $0.id == id } }
  /// Puts the player's things over those of the graphics pack, which names them.
  public static func furnish(_ packs: [String: URL]) -> [String: URL] { var out = packs; for (k, u) in looks() { if let n = Role.prop(k), packs[n] != nil { out[n] = u } }; return out }
  /// The model of a ball by its number in the game's item list, and whether it was made for that kind. Zero stands for any.
  public static func ball(_ kind: Int) -> (url: URL, own: Bool)? { lock.withLock { if let u = balls[2000 + kind], kind > 0 { return (u, true) }; return balls[2004].map { ($0, false) } } }
  public static var bag: URL? { lock.withLock { balls[2102] } }
  /// The player in battle, if there is one.
  public static func thrower(girl: Bool) -> URL? { lock.withLock { throwers[girl ? 411 : 410] } }
}

@MainActor public final class ReverieWardrobe {
  private struct File { let url: URL, path: String; var who = [Int](), also = [Int](), face = "", bad = "", asked = false }
  private let content: URL; private var stage = "source", busy: String?, detail: String?, done: Double?, trouble: String?, files = [File](), results = [[String: Any]](), work: Task<Void, Never>?, looking: Task<Void, Never>?, round = 0
  private var toldList = 0, toldState = 0, shelf = [ReveriePeople.Kept]()
  private var faces: URL { ReverieFolders.support.appendingPathComponent("People faces", isDirectory: true) }

  /// `content` is the folder of the graphics pack in use.
  public init(_ content: URL) { self.content = content; shelf = ReveriePeople.kept() }

  // MARK: Steps
  public func open() { (toldList, toldState, trouble) = (0, 0, nil) }
  /// Looks for models in these folders and files.
  public func scan(_ places: [URL]) {
    guard busy == nil else { return }; trouble = nil; busy = "Looking for models"; done = nil; files = []; let faces = faces
    work = Task {
      let found = await Task.detached(priority: .userInitiated) { () -> [(URL, String)] in
        try? FileManager.default.removeItem(at: faces); try? FileManager.default.createDirectory(at: faces, withIntermediateDirectories: true); var out = [(URL, String)]()
        for p in places { let root = p.standardizedFileURL.resolvingSymlinksInPath()
          if Formats.models.contains(root.pathExtension.lowercased()) { out.append((root, root.lastPathComponent)); continue }
          for case let u as URL in FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) ?? FileManager.DirectoryEnumerator() where Formats.models.contains(u.pathExtension.lowercased()) { let full = u.standardizedFileURL.resolvingSymlinksInPath().path; out.append((u, full.hasPrefix(root.path + "/") ? String(full.dropFirst(root.path.count + 1)) : u.lastPathComponent)) } }
        return out.sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
      }.value
      busy = nil; if found.isEmpty { trouble = "There are no .pmx, .smd, .obj, .glb or .gltf files in there. Other formats, such as .fbx, .dae or .mdl, can be turned into .glb with Blender."; return }
      if found.count > 2000 { trouble = "That folder holds \(found.count) models. Choose a smaller one."; return }
      files = found.map { File(url: $0.0, path: $0.1) }; match(); stage = "matches"; look()
    }
  }
  /// Gives each person the file that names them best.
  private func match() {
    var all = [(file: Int, id: Int, sure: Int)]()
    for i in files.indices { let g = Role.guess(files[i].path); guard let top = g.first else { continue }; for (id, sure) in g where sure >= top.sure { all.append((i, id, sure)) } }
    var taken = Set<Int>(); for a in all.sorted(by: { $0.sure == $1.sure ? files[$0.file].path.count < files[$1.file].path.count : $0.sure > $1.sure }) { if taken.insert(a.id).inserted { files[a.file].who.append(a.id) } else { files[a.file].also.append(a.id) } }
  }
  /// Draws a small picture of each file, so that names like "tr0042" can be told apart.
  private func look() {
    looking?.cancel(); let list = files.map { ($0.url, $0.who.contains(where: Role.isThing)) }, folder = faces; round += 1; let now = round
    looking = Task.detached(priority: .utility) { [weak self] in
      for (i, (u, thing)) in list.enumerated() {
        if Task.isCancelled { return }; let to = folder.appendingPathComponent("\(now)-\(i).png"); var bad = ""
        do { var f = try Formats.read(u); f.tidy(); try Self.draw(f, thing).png().write(to: to) } catch { bad = error.localizedDescription }
        let path = bad.isEmpty ? to.path : "", why = bad
        await MainActor.run { [weak self] in guard let self, self.round == now, self.files.indices.contains(i) else { return }; self.files[i].face = path; self.files[i].bad = why; self.files[i].asked = true; if !why.isEmpty { self.give(up: i) } }
      }
    }
  }
  /// People stand upright and have bones. Anything else is shown as a thing.
  private nonisolated static func draw(_ f: Figure, _ thing: Bool) throws -> Picture {
    let (lo, hi) = try Thing.bounds(f), size = hi - lo; if !thing, f.read() != nil || size.y > 1.35 * max(size.x, size.z) || size.y > 2.2 * min(size.x, size.z) { return try Body(f, height: 1.6).portrait() }
    return try (try? Thing(ball: f, radius: 1))?.portrait() ?? Thing(f, lo: V3(-0.5, 0, -0.5), hi: V3(0.5, 1, 0.5)).portrait()
  }
  /// A file that can't be read makes room for the next one of the same name.
  private func give(up i: Int) { for id in files[i].who { if let k = files.indices.first(where: { files[$0].also.contains(id) && files[$0].bad.isEmpty }) { files[k].who.append(id); files[k].also.removeAll { $0 == id } } }; files[i].who = []; files[i].also = [] }
  /// Says who a file is. Nobody else keeps that name.
  public func choose(_ path: String, _ who: [Int]) {
    guard busy == nil, let i = files.firstIndex(where: { $0.path == path }) else { return }; let ids = who.filter { w in Role.all.contains { $0.id == w } }; for k in files.indices where k != i { files[k].who.removeAll(where: ids.contains) }; files[i].who = ids
  }
  public func clear() { for i in files.indices { files[i].who = [] } }
  public func suggest() { clear(); for i in files.indices { files[i].also = [] }; match(); for i in files.indices where !files[i].bad.isEmpty { give(up: i) } }

  public func convert() {
    let jobs = files.filter { !$0.who.isEmpty }; guard busy == nil, stage == "matches", !jobs.isEmpty else { return }
    looking?.cancel(); busy = "Preparing your models"; done = 0; trouble = nil; results = []; let content = content, all = jobs.reduce(0) { $0 + $1.who.count }
    work = Task {
      var n = 0
      for j in jobs { for id in j.who {
        if Task.isCancelled { break }; detail = Role.named(id); let url = j.url, path = j.path
        let r = await Task.detached(priority: .userInitiated) { () -> Result<(String, String), Error> in Result { try Self.make(url, path, id, content) } }.value; n += 1; done = Double(n) / Double(all)
        switch r { case .success(let (note, face)): results.append(["id": "\(id)", "name": Role.named(id), "note": note + ".", "on": true, "can": false, "warn": false, "face": face]); case .failure(let e): results.append(["id": "\(id)", "name": Role.named(id), "note": path + ": " + e.localizedDescription, "on": false, "can": false, "warn": true, "face": ""]) }
      } }
      busy = nil; detail = nil; done = nil; stage = "installed"; shelf = ReveriePeople.kept(); work = nil
    }
  }
  /// One person with all their looks, ready in the app's folder.
  private nonisolated static func make(_ url: URL, _ path: String, _ id: Int, _ content: URL) throws -> (String, String) {
    var f = try Formats.read(url); f.tidy(); if f.parts.isEmpty { throw Trouble("The file holds no surface that could be shown.") }; let fm = FileManager.default, humans = content.appendingPathComponent("humans", isDirectory: true), folder = ReveriePeople.folder
    try fm.createDirectory(at: folder, withIntermediateDirectories: true); let draft = folder.appendingPathComponent("draft", isDirectory: true); try? fm.removeItem(at: draft); try fm.createDirectory(at: draft, withIntermediateDirectories: true); var note = ""
    for (k, l) in (Role.isThing(id) ? Role.uses(id) : []).enumerated() {
      let to = draft.appendingPathComponent("\(l.slot)", isDirectory: true), name = Role.named(id), t: Thing
      switch l.use {
      case .ball: t = try Thing(ball: f, radius: 0.115); try t.write(to: to, name: name, actor: 401, material: 12, frame: ["left": -20, "right": 36, "near": -20, "far": 36, "top": 20], pictures: draft)
      case .prop(let n):
        guard let old = Place(content.appendingPathComponent("props/" + n, isDirectory: true)) else { if k > 0 { continue }; throw Trouble("These graphics have no such thing.") }
        // A ball on the ground should stand as it does in battle.
        t = try id < 1100 ? Thing(Thing(ball: f, radius: 1).figure, lo: old.lo, hi: old.hi) : Thing(f, lo: old.lo, hi: old.hi); try t.write(to: to, name: name, actor: old.actor, material: old.material, frame: old.frame, pictures: draft)
      case .bag: guard let old = Place(content.appendingPathComponent("rescue", isDirectory: true), actor: 400) else { throw Trouble("These graphics have no such thing.") }; t = try Thing(f, lo: old.lo, hi: old.hi); try t.write(to: to, name: name, actor: 400, material: old.material, frame: old.frame, pictures: draft)
      }
      if k == 0 { note = t.note; try t.portrait().png().write(to: draft.appendingPathComponent("face.png")) }
    }
    for (k, l) in (Role.isThing(id) ? [] : Role.looks(id)).enumerated() {
      let girl = id == 89, old = Original(humans.appendingPathComponent("\(l.slot)", isDirectory: true)), to = draft.appendingPathComponent("\(l.slot)", isDirectory: true)
      let height: Float, act: Body.Act; switch l.look { case .walk: height = old?.height ?? 1.58; act = .walk; case .pitch: height = 1.72; act = .pitch; case .race, .trick: height = 1.58; act = .ride(race: l.look == .race) }
      // Without the bicycle there is nothing to ride.
      let held = [1, 63, 90, 91, 137, 138].contains(l.slot) ? old?.props ?? [] : []; if l.look == .race || l.look == .trick, held.isEmpty { continue }
      let b = try Body(f, height: height * (girl && l.look != .walk ? 0.98 : 1)); if k == 0 { note = b.note; try b.portrait().png().write(to: draft.appendingPathComponent("face.png")) }
      try b.write(to: to, name: Role.named(id), graphic: l.slot, act: act, props: held, pictures: draft)
    }
    try JSONSerialization.data(withJSONObject: ["source": path, "note": note]).write(to: draft.appendingPathComponent("about.json"))
    let last = ReveriePeople.kept().filter { $0.id == id }.map(\.folder), stamp = max(Int(Date().timeIntervalSince1970), (last.compactMap { Int($0.lastPathComponent.split(separator: "-").last ?? "") }.max() ?? 0) + 1), final = folder.appendingPathComponent("\(id)-\(stamp)", isDirectory: true)
    try fm.moveItem(at: draft, to: final); for u in last { try? fm.removeItem(at: u) }; return (note, final.appendingPathComponent("face.png").path)
  }
  /// Takes one of the player's people out again, or all of them.
  public func remove(_ id: Int?) { guard busy == nil else { return }; for k in ReveriePeople.kept() where id == nil || k.id == id { try? FileManager.default.removeItem(at: k.folder) }; shelf = ReveriePeople.kept() }
  public func back() { trouble = nil; if busy == nil { looking?.cancel(); stage = "source"; files = []; shelf = ReveriePeople.kept() } }
  public func cancel() { work?.cancel() }
  public func close() { looking?.cancel(); work?.cancel(); round += 1; try? FileManager.default.removeItem(at: faces) }
  public static var roster: [[String: Any]] { Role.all.map { ["id": $0.id, "name": $0.name, "thing": Role.isThing($0.id)] } }

  // MARK: Telling
  public func news() -> [String: Any]? {
    var out: [String: Any] = ["people": true, "mine": shelf.count]; var h = Hasher(); h.combine(shelf.count)
    func put(_ k: String, _ v: (any Hashable)?) { if let v { out[k] = v; h.combine(k); h.combine(AnyHashable(v)) } }
    put("stage", stage); put("busy", busy); put("detail", detail); put("done", done); put("trouble", trouble); var l = Hasher(), rows = [[String: Any]](); l.combine(stage)
    switch stage {
    case "matches":
      put("chosen", files.reduce(0) { $0 + $1.who.count }); put("files", files.count); put("unmatched", files.filter { $0.who.isEmpty && $0.also.isEmpty && $0.bad.isEmpty }.count)
      for f in files { l.combine(f.path); l.combine(f.who); l.combine(f.face); l.combine(f.bad)
        rows.append(["id": f.path, "name": !f.bad.isEmpty ? "Can’t be used" : f.who.isEmpty ? "What is this?" : f.who.map(Role.named).joined(separator: ", "), "note": f.bad.isEmpty ? f.path : f.path + ": " + f.bad, "who": f.who, "on": !f.who.isEmpty, "can": f.bad.isEmpty, "warn": !f.bad.isEmpty, "face": f.face]) }
    case "installed": put("chosen", results.filter { $0["warn"] as? Bool == false }.count); put("failed", results.filter { $0["warn"] as? Bool == true }.count); rows = results; l.combine(results.count)
    default: for k in shelf { l.combine(k.folder.path); rows.append(["id": "\(k.id)", "name": Role.named(k.id), "note": k.source, "on": true, "can": true, "warn": false, "face": k.folder.appendingPathComponent("face.png").path]) }
    }
    let list = l.finalize(); if list != toldList { toldList = list; out["rows"] = rows }
    let state = h.finalize(); if state == toldState, out["rows"] == nil { return nil }; toldState = state; return out
  }
}

/// Where the game's own thing is, and how it is drawn.
private struct Place {
  var lo = V3(repeating: .infinity), hi = V3(repeating: -.infinity), frame = [String: Any](), actor = 0, material = 0
  init?(_ folder: URL, actor only: Int? = nil) {
    guard let d = try? Data(contentsOf: folder.appendingPathComponent("scene.json")), let s = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let bin = try? ReveriePeople.read(folder.appendingPathComponent("scene.bin")) else { return nil }
    func n(_ c: [String: Any], _ k: String) -> Int { (c[k] as? NSNumber)?.intValue ?? 0 }
    let chunks = (s["chunks"] as? [[String: Any]] ?? []).filter { only == nil || n($0, "actor") == only }; guard let first = chunks.first else { return nil }; actor = n(first, "actor"); material = n(first, "material"); for k in ["left", "right", "near", "far", "top"] { frame[k] = first[k] }
    for c in chunks { let at = n(c, "vertex"), size = n(c, "stride"); guard at >= 0, size > 0, at + size <= bin.count else { continue }
      bin.withUnsafeBytes { b in for o in stride(from: at, to: at + size - 19, by: 20) { func v(_ k: Int) -> Float { Float(Int16(littleEndian: b.loadUnaligned(fromByteOffset: o + 2 * k, as: Int16.self))) / 768 }; let p = V3(v(0), v(1), v(2)); lo = simd_min(lo, p); hi = simd_max(hi, p) } } }
    if !lo.x.isFinite { return nil }
  }
}

/// What a new figure needs from the one it replaces: how tall it is, and what it holds or rides.
private struct Original {
  var height: Float = 1.58, props = [Body.Prop]()
  init?(_ folder: URL) {
    guard let d = try? Data(contentsOf: folder.appendingPathComponent("scene.json")), let s = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let chunks = s["chunks"] as? [[String: Any]], let first = chunks.first, let bin = try? ReveriePeople.read(folder.appendingPathComponent("scene.bin")) else { return nil }
    func n(_ c: [String: Any], _ k: String) -> Int { (c[k] as? NSNumber)?.intValue ?? 0 }
    // The body is the first chunk. Its first pose stands.
    let at = n(first, "vertex"), size = n(first, "stride"); var top: Int16 = 0; guard at >= 0, size > 0, at + size <= bin.count else { return nil }
    bin.withUnsafeBytes { b in for o in stride(from: at, to: at + size - 19, by: 20) { top = max(top, Int16(littleEndian: b.loadUnaligned(fromByteOffset: o + 2, as: Int16.self))) } }; if top > 400, top < 2300 { height = Float(top) / 768 }
    for c in chunks where n(c, "tex") == 0 { let v = n(c, "vertex"), s = n(c, "stride"), all = s * n(c, "poses"), i = n(c, "start"), m = n(c, "count") * 4; guard s > 0, v >= 0, v + all <= bin.count, i >= 0, i + m <= bin.count else { continue }; props.append(.init(stride: s, body: bin.subdata(in: bin.startIndex + v..<bin.startIndex + v + all), triangles: bin.subdata(in: bin.startIndex + i..<bin.startIndex + i + m), chunk: c)) }
  }
}

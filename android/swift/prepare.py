#!/usr/bin/env python3
"""Lay out the Swift package for Android from the unmodified iPhone sources.

prepare.py IOS OUT LIBS NATIVE

The iPhone files stay as they are in Git. Copies get the few edits a compiler without Objective-C needs:
#selector becomes a method reference, @objc goes, and the C library is imported by name.
"""
import json, os, re, sys, zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
CONSOLE = ["Package", "InstalledContent", "ContentStore", "PackDownload", "ModelSource", "PersonalArtwork", "PersonalImport", "Library/DeckShell"]
# Files of which only the first part is about data. The rest is iPhone screens.
CUT = {"Library/Library": "private let pearl", "Library/SaveBackup": "#if os(iOS)"}
# Exact edits where Linux spells or sizes something differently, or its compiler needs a type named.
EDITS = {
    "ContentStore.swift": [("info.st_size", "Int64(info.st_size)")],
    # Foundation outside Apple's systems never calls a task's own delegate, and the search would wait forever. The session's
    # delegate is called, so one is added that passes everything on.
    "ModelSource.swift": [("NSURLAuthenticationMethodServerTrust", '"NSURLAuthenticationMethodServerTrust"'), ("    return URLSession(configuration: config)", "    return URLSession(configuration: config, delegate: ModelRouter(), delegateQueue: nil)"),
        ("    task.delegate = self\n", "    (session.delegate as? ModelRouter)?.add(task, self)\n"), ("private final class ModelTransfer: NSObject,", """private final class ModelRouter: NSObject, URLSessionDataDelegate, @unchecked Sendable {
  private let lock = NSLock()
  private var transfers = [Int: ModelTransfer]()
  func add(_ task: URLSessionTask, _ to: ModelTransfer) { lock.withLock { transfers[task.taskIdentifier] = to } }
  private func find(_ task: URLSessionTask) -> ModelTransfer? { lock.withLock { transfers[task.taskIdentifier] } }
  func urlSession(_ session: URLSession, task: URLSessionTask, didReceive challenge: URLAuthenticationChallenge, completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
    if let t = find(task) { t.urlSession(session, task: task, didReceive: challenge, completionHandler: completionHandler) } else { completionHandler(.cancelAuthenticationChallenge, nil) }
  }
  func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
    if let t = find(task) { t.urlSession(session, task: task, willPerformHTTPRedirection: response, newRequest: request, completionHandler: completionHandler) } else { completionHandler(nil) }
  }
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
    if let t = find(dataTask) { t.urlSession(session, dataTask: dataTask, didReceive: response, completionHandler: completionHandler) } else { completionHandler(.cancel) }
  }
  func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) { find(dataTask)?.urlSession(session, dataTask: dataTask, didReceive: data) }
  func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
    let t = lock.withLock { transfers.removeValue(forKey: task.taskIdentifier) }; t?.urlSession(session, task: task, didCompleteWithError: error)
  }
}

private final class ModelTransfer: NSObject,""")],
    # Picked files are copied into the app first, so their place is enough to find them again.
    "PersonalImport.swift": [("""        var stale = false
        let url = try URL(
          resolvingBookmarkData: data, options: [.withoutUI],
          relativeTo: nil, bookmarkDataIsStale: &stale)
        guard !stale, url.isFileURL else { throw ImportProblem.permission }
        return url""", """        let url = URL(fileURLWithPath: String(decoding: data, as: UTF8.self))
        guard FileManager.default.fileExists(atPath: url.path) else { throw ImportProblem.permission }
        return url"""), ("""      return try file.bookmarkData(
        options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)""", "      return Data(file.path.utf8)"), ("root: URL = .cachesDirectory", "root: URL = ReverieFolders.support.appendingPathComponent(\"Caches\")"), ("cacheDirectory: URL = .cachesDirectory", "cacheDirectory: URL = ReverieFolders.support.appendingPathComponent(\"Caches\")")],
    "SaveBackup.swift": [('return value.hasPrefix("/var/") || value.hasPrefix("/tmp/") ? "/private" + value : value', "return value")],
    "PackDownload.swift": [('Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"', "ReverieFolders.console"), ("NSURLAuthenticationMethodServerTrust", '"NSURLAuthenticationMethodServerTrust"')]
        + [(f"{o}.allows{k}NetworkAccess = false", "") for o in ("request", "config") for k in ("Expensive", "Constrained")],
    "InstalledContent.swift": [('Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""', "ReverieFolders.version")],
    "Library.swift": [("public static func identify(_ data: Data) -> String {\n", "public static func identify(_ data: Data) -> String {\n#if REVERIE_TEST\n    if let s = ReverieShelf.standIn { return s }\n#endif\n"), ("    Insecure.SHA1.hash(data: data)", "    return Insecure.SHA1.hash(data: data)"), ('Bundle.main.bundleURL.appendingPathComponent(\n      "Hardware", isDirectory: true)', 'ReverieFolders.assets.appendingPathComponent("Hardware", isDirectory: true)')],
    "DeckShell.swift": [("/rest.heic", "/rest.png"), ('".heic"', '".png"'), ("0x190e2d].map { value in", "0x190e2d].map { (value: Int) -> CGColor in")],
}
AHEAD = ("var ahead = radvisory(ra_offset: 0, ra_count: Int32(clamping: bytes))\n    _ = fcntl(fd, F_RDADVISE, &ahead)", "_ = posix_fadvise(fd, 0, off_t(bytes), POSIX_FADV_WILLNEED)\n")
EDITS |= {
    "RenderCanvas.swift": [("let mean = span / 60, work = busy / 60", "let mean = span / 60 / ReveriePicture.stride, work = busy / 60 / ReveriePicture.stride"), ("wanted < 1, !hot", "wanted < (ReveriePicture.stride > 1 ? 0.75 : 1), !hot"), ("let density = wanted, tiled = self.tiled", "let density = min(wanted, ReveriePicture.share(width, height)), tiled = self.tiled"), ("private static let floor = 0.7", "private static let floor = 0.55")],
    "Region.swift": [AHEAD], "PackCache.swift": [AHEAD],
    "BerryBlenderHUD.swift": [(" as CTFont\n", ".ctFont\n")],
    "App.swift": [("#if targetEnvironment(macCatalyst)\n        MacKeys.merge(&game.pad)\n      #endif", "ReveriePad.merge(&game.pad)")],
    "Market.swift": [("style.attributedTitle = AttributedString(\n        (step", "style.attributedTitle = NSAttributedString(\n        string: (step"),
                     ("attributes: AttributeContainer([.font: MartInk.digits(16)]))", "attributes: [.font: MartInk.digits(16)])")],
}
# What the scene test sets by hand and looks at (android/swift/Game/Studio.swift).
EDITS |= {
    # A calmer battle camera on a tall screen (android/swift/Game/Camera.swift).
    # People of the field have a size that the player can choose. Their footprint keeps the game's own.
    "TunnelExit.swift": [("scale = 0.84 * (appearance", "scale = 0.84 * ReverieScale.people * (appearance"), ("pose.scale = 0.84\n", "pose.scale = 0.84 * ReverieScale.people\n"), ("graphic: girl ? 89 : 0, scale: 0.84,", "graphic: girl ? 89 : 0, scale: 0.84 * ReverieScale.people,")],
    "SpringJet.swift": [("graphic: Int32(avatar.graphic), scale: 0.84,", "graphic: Int32(avatar.graphic), scale: 0.84 * ReverieScale.people,")],
    # What they ride grows with them, about the surface of the water.
    "SurfRide.swift": [("body.scale = contact.scale * amount", "body.scale = contact.scale * amount * ReverieScale.people"), ("flotation - contact.submerged * amount", "flotation - contact.submerged * amount * ReverieScale.people"),
                       ("(flotation + (marill ? -0.072 : -0.085) - 0.027 * motion) * seat", "(flotation + (marill ? -0.072 : -0.085) * ReverieScale.people - 0.027 * motion) * seat"), ("trainer.lift += contact.seatAdjustment * seat\n", "trainer.lift += contact.seatAdjustment * seat * ReverieScale.people\n")],
    # Plants past the upper and lower edge of a map show where no other map lies, and more of them can be planted.
    "Grove.swift": [("        if !clipZ.contains(p.z) || out(", "        if ReverieOutside.hides(p.x, p.z, clipZ, casting: casting) || out("),
                    # A tree far away shows few of its leaves. Lists by distance keep the nearest tree from deciding for all.
                    ("var lists = [[UInt16]](repeating: [], count: 6), most = [Float](repeating: 0, count: 6)", "var lists = [[UInt16]](repeating: [], count: 12), most = [Float](repeating: 0, count: 12)"),
                    ("          + (simd_length(V2(p.x, p.z) - player) < 12 ? 3 : 0)\n", "          + (simd_length(V2(p.x, p.z) - player) < 12 ? 3 : 0) + (q >= 30 || (17..<23).contains(q) ? 6 : 0)\n"),
                    (": n > 2 ? brush.openLeaf", ": n / 3 % 2 == 1 ? brush.openLeaf"),
                    ("  // The first route's painted patches cut across some tile edges.", """  /// The trees of this map, without its bushes.
  var stand: [(id: Int, at: V4)] { trees.indices.filter { trees[$0].kind < 5 }.map { ($0, trees[$0].at) } }
  /// Only trees, each like one of another map's at a new place.
  init?(_ source: Grove, more spots: [(tree: Int, at: V4)], _ device: MTLDevice) {
    (plants, buffer, table, field, rect, size) = (source.plants, source.buffer, source.table, source.field, source.rect, source.size)
    (ground, gone, leafy, stones, soil) = ([], [], [], [], false); (cells, patches, crowns) = ([], [], [])
    trees = spots.map { let t = source.trees[$0.tree]; return Tree(kind: t.kind, palette: t.palette, at: $0.at, give: t.give) }
    let old = source.rooted.contents().assumingMemoryBound(to: V4.self); var rows = [V4](), byKind = [[UInt16]](repeating: [], count: source.plants.kinds.count), area = Bounds()
    for (n, s) in spots.enumerated() { let p = s.at; byKind[trees[n].kind].append(UInt16(n)); area.add(p.x, p.z, p.y, p.y + 5.2 * p.w, 3.4 * abs(p.w)); rows.append(p); for k in 1..<9 { rows.append(old[9 * s.tree + k]) } }
    (extent, treesByKind) = (area, byKind); guard let made = device.makeBuffer(bytes: rows + [.zero], length: 16 * (rows.count + 1)) else { return nil }; rooted = made
  }
  // The first route's painted patches cut across some tile edges.""")],
    # The other trainer stands at their mark as a battle opens, and trainers of every class have a figure for battles.
    "Encounter.swift": [("  private(set) var trainerOpening = false\n", "  var trainerOpening = false\n  var rival = ReverieRival()\n"),
                        ("      trainerOpening = trainer && playerOpening\n", "      trainerOpening = trainer && playerOpening\n      rival = trainerOpening && duel.lesson == nil ? ReverieRival(portrait: intro.opponent.portrait) : ReverieRival()\n"),
                        ("    wallyIntro?.prepare(self)\n", "    wallyIntro?.prepare(self)\n    rival.hear(text, thrown: (foeThrow ?? 0) >= 0)\n"),
                        ("    finish?.stage(&result, ally: allySlot)\n", "    finish?.stage(&result, ally: allySlot)\n    if finish == nil { rival.stage(&result) }; for (id, pose) in HumanCatalog.extras { result[id] = pose }\n")],
    "MoveCameraFinish.swift": [("import Foundation\n", "import Foundation\nimport ReverieCast\n"), ("  private static func loadPortraits(", "  static func looks(_ portrait: Int32) -> [Int32] { portraits[portrait] ?? [] }\n  private static func loadPortraits("),
                               ("    return candidates.filter { _, ids in\n      ids.allSatisfy { id in\n", "    return candidates.merging(ReverieRival.portraits) { _, all in all }.filter { _, ids in\n      ids.allSatisfy { id in\n        if ReveriePeople.stands(Int(id)) { return true }\n")],
    "MoveCamera.swift": [("    roll = lens.values.z\n    size = lens.values.w\n", "    roll = lens.values.z\n    size = lens.values.w\n    ReverieCamera.steady(self, poses, aspect: aspect, &center, &theta, &slope, &roll, &size)\n")],
    "Session.swift": [("import enum PlatformKit.QuickResume\n", "")],
    # Linux keeps an attribute's name in a space of its own.
    "QuickResume.swift": [('"com.superdream.battery"', '"user.superdream.battery"')],
    "EmeraldPersonal.swift": [("guard data.count == 1 << 24, digest(data) == TerrainCartridge.revision else {", "#if REVERIE_TEST\n    let known = ReverieShelf.standIn != nil\n#else\n    let known = digest(data) == TerrainCartridge.revision\n#endif\n    guard data.count == 1 << 24, known else {"),
        # Models whose bones were given roles (android/swift/Game/Roles.swift) move too. Work saved before that is made again.
        ("      motion: { rig, parts in\n        PersonalMotion.supports", "      motion: { rig, parts in\n        ReverieRoles.marked(rig) || PersonalMotion.supports"), ('let version = "personal-5"', 'let version = "personal-5-roles-2"')],
    "PersonalGLB.swift": [("if !compatible, motion != nil { model.mesh.joints.removeAll() }", 'if !compatible, motion != nil { ReverieRoles.fit(&model, entry) }')],
    "PersonalMotion.swift": [("280: 31, 283: 31, 288: 33,\n", "280: 31, 283: 31, 288: 33,\n    289: 38, 380: 58, 408: 30, 74: 37, 75: 46, 76: 36, 66: 60, 376: 49, 203: 34, 32: 37, 384: 50,  // See android/swift/Game/Tailor.swift\n")],
    # The bones as the file has them, before those without skin are left out.
    "GLB.swift": [("    public var textures = [Texture]()\n", "    public var textures = [Texture]()\n    public var every = [Joint]()\n")],
    "Mesh.swift": [("      if active.count == result.joints.count { return }\n", "      result.every = result.joints\n      if active.count == result.joints.count { return }\n")],
    "EvolutionPose.swift": [("if mesh.usesPackRig {", "if mesh.usesPackRig || mesh.joints.sharesMotion {")],
    # Hand-made performances belong to hand-made skeletons only.
    "TakeStage.swift": [(f"event.duel.costumes[{k}]?.pack.usesPackRig == true ? 0", f"(event.duel.costumes[{k}]?.pack).map {{ $0.usesPackRig || PersonalMotion.expected[$0.species] != $0.joints }} == true ? 0") for k in ("own", "other")],
    "NPCTradeScene.swift": [("!mesh.usesPackRig,", "!mesh.usesPackRig, !mesh.joints.sharesMotion,")],
    "EmeraldProfile.swift": [("  static let person: Float = 0.84\n  static let radius: Float = 0.23 * person\n  static let separation: Float = 0.68 * person\n", "  static let footprint: Float = 0.84\n  static var person: Float { footprint * ReverieScale.people }\n  static let radius: Float = 0.23 * footprint\n  static let separation: Float = 0.68 * footprint\n"),
                             ("0.25 * FieldScale.person)", "0.25 * FieldScale.footprint)"), ("private(set) var mapID: Int32 = -1", "var mapID: Int32 = -1"), ("private(set) var region: Region?", "var region: Region?"), ("private var player: FieldActor?", "var player: FieldActor?")],
    "HumanCatalog.swift": [("import Foundation\n", "import Foundation\nimport ReverieCast\n"), ("GenerationValue(loadAvailable)", "GenerationValue { ReveriePeople.dress(loadAvailable($0)) }")],
    "PropCatalog.swift": [("import Foundation\n", "import Foundation\nimport ReverieCast\n"), ("GenerationValue(loadPacks)", "GenerationValue { ReveriePeople.furnish(loadPacks($0)) }")],
    "Renderer.swift": [("static let shadowSize = 3200", "static let shadowSize = 2048"), ("extension Renderer {\n  fileprivate func soften", "extension Renderer { var studioSun: MTLTexture? { town?.shadow.texture }; var studioStill: MTLTexture? { stillMap } }\nextension Renderer {\n  fileprivate func soften"),
                       ("      for part in fieldParts {\n        let mesh = part.vertices\n", "      ReverieOutside.survey(fieldParts, town: regions.townOffset)\n      for part in fieldParts {\n        let mesh = part.vertices\n"),
                       ("          let height = Float(part.map.height)\n          grove.draw(enc, ", "          let height = Float(part.map.height)\n          ReverieOutside.turn(part.map.id); defer { ReverieOutside.turn(nil) }\n          for grove in [grove, ReverieOutside.wood(part, grove, gpu.queue.device)].compactMap({ $0 }) { grove.draw(enc, "),
                       ("casting: casting, clipZ: offset.y - 0.5...offset.y + height + 0.2)\n", "casting: casting, clipZ: offset.y - 0.5...offset.y + height + 0.2) }\n"),
                       # The light check leaves out one thing after the other.
                       # The player's own figure also stands in battles, where the game takes one from the pack of creatures. So do balls and the bag.
                       ("      if !stage || poses[8135] != nil || poses[8136] != nil, let profile {", "      var things = [Int32: URL](); for id in [400, 401, 402, 403, FlightArrival.shell] + HumanCatalog.staged.keys where poses[id] != nil { things[id] = HumanCatalog.thing(id, &poses) }\n      if poses[410] != nil { things[410] = HumanCatalog.thrower }\n      if !stage || !things.isEmpty || poses[8135] != nil || poses[8136] != nil, let profile {"),
                       ("for id in poses.keys where !stage || id == 8135 || id == 8136 {", "for id in poses.keys where !stage || id == 8135 || id == 8136 || things[id] != nil {"),
                       ("guard let url = (pitching ? WallyThrow.directory : props[id]) ??", "guard let url = things[id] ?? (pitching ? WallyThrow.directory : props[id]) ??"),
                       ("        if landed, pack === rescue, chunk.actor == 401 {", "        if landed, pack === rescue, chunk.actor == 401, !replaced.contains(FlightArrival.shell) {"),
                       ("    guard !ash, court == nil, !transform.active,", "    guard ReverieLight.mode != 1, !ash, court == nil, !transform.active,"),
                       ("    if cast == .moving, let stillMap, let stillCopy, let stillAlways {\n", "    Renderer.latest = self; let sunlight = frame.common.light; if !casting { frame.common.light.columns.3.z -= ReverieLight.distance }; defer { frame.common.light = sunlight }\n    if cast == .moving, let stillMap, let stillCopy, let stillAlways {\n"),
                       ("    var air = airy ? wind?.air ?? Wind.Air() : Wind.Air()\n", "    var air = airy && ReverieLight.mode != 2 ? wind?.air ?? Wind.Air() : Wind.Air()\n"),
                       ("    let daylight =\n", "    let daylight = ReverieLight.mode != 5 &&\n"),
                       ("            if costume?.pack.usesPackRig == true {\n", "            if costume?.pack.usesPackRig == true || joints.sharesMotion {\n"),
                       ("  private var town: TownAssets?\n", "  private var town: TownAssets?; var studioLight = matrix_identity_float4x4, studioHero = V4.zero\n"),
                       ("    let c = (casting ? frame.common.light : frame.common.clip).transpose\n", "    if casting { studioLight = frame.common.light; studioHero = frame.common.player }; let c = (casting ? frame.common.light : frame.common.clip).transpose\n")],
}
TYPE = re.compile(r"\b(?:class|extension|struct|enum|actor)\s+([A-Z][\w.]*)")


def blank(text):
    """The same text with comments and strings replaced by spaces, so that braces can be counted."""
    out, i, n = list(text), 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i); j = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i); j = n if j < 0 else j + 2
        elif text.startswith('"""', i):
            j = text.find('"""', i + 3); j = n if j < 0 else j + 3
        elif text[i] == '"':
            j = i + 1
            while j < n and text[j] not in '"\n':
                j += 2 if text[j] == "\\" else 1
            j += 1
        else:
            i += 1; continue
        for k in range(i, min(j, n)):
            if out[k] != "\n": out[k] = " "
        i = j
    return "".join(out)


def owner(code, at):
    """The type whose braces enclose a position."""
    depth, i = 0, at - 1
    while i >= 0:
        if code[i] == "}": depth += 1
        elif code[i] == "{":
            if depth: depth -= 1
            else:
                start = max(code.rfind(c, 0, i) for c in ";{}") + 1
                m = list(TYPE.finditer(code[start:i]))
                if m and not re.search(r"\bfunc\b", code[start + m[-1].end():i]): return m[-1][1]
        i -= 1
    raise SystemExit("no enclosing type for a selector")


def port(text, imports, name=""):
    SEEN.add(name)
    for old, new in EDITS.get(name, []):
        assert old in text, (name, old); text = text.replace(old, new)
    # A module called Darwin would mislead the packages that ask whether they run on a Mac.
    text = re.sub(r"(?m)^(\s*)import Darwin$", r"\1import ReverieLibc", text)
    text = re.sub(r"\bmmap\(", "mapFile(", text).replace("MAP_FAILED", "mapFailed")
    text = re.sub(r"\.st_([mca]tim)espec\b", r".st_\1", text)
    # Cells are made from their class, which needs an initializer that every subclass is known to have.
    text = text.replace("override init(style: UITableViewCell.CellStyle", "required init(style: UITableViewCell.CellStyle")
    text = re.sub(r"(?m)^(\s*#(?:if|elseif) .*)\bDEBUG\b", r"\1REVERIE_DEBUG", text)
    code = blank(text); edits = []
    for m in re.finditer(r"#selector\(", code):
        depth, j = 1, m.end()
        while depth: depth += {"(": 1, ")": -1}.get(code[j], 0); j += 1
        name = text[m.end():j - 1].strip()
        edits.append((m.start(), j, f"Selector({name if name[0].isupper() else owner(code, m.start()) + '.' + name})"))
    for m in re.finditer(r"@objc(?:\(\w*\))?[ \t]*|@objcMembers[ \t]*|@_implementationOnly[ \t]+", code): edits.append((m.start(), m.end(), ""))
    for m in re.finditer(r"\bos\(iOS\)", code): edits.append((m.start(), m.end(), "canImport(UIKit)"))
    for a, b, new in sorted(edits, reverse=True): text = text[:a] + new + text[b:]
    line = "".join(f"import {i}; " for i in imports)
    # On the first line, to keep the line numbers in compiler messages right.
    return line + text if not text.startswith("#") else line + "\n" + text


WRITTEN = set()
SEEN = set()


def write(path, text):
    """Leaves files that did not change alone, so that the next build can reuse its work."""
    WRITTEN.add(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    if not path.exists() or path.read_text() != text: path.write_text(text)


def main():
    ios, out, libs, native = (Path(a).resolve() for a in sys.argv[1:5])
    src = out / "Sources"
    for d in sorted((HERE / "Shims").iterdir()):
        for f in sorted(d.glob("*.swift")): write(src / d.name / f.name, f.read_text())
    for name in ("Host", "Check"):
        for f in sorted((HERE / name).glob("*.swift")): write(src / ("Reverie" + name) / f.name, f.read_text())
    libc = ["ReverieLibc"]
    for style in ("MetalCore", "Meadow"):
        for f in sorted((ios / "Rendering" / style).glob("*.swift")): write(src / style / f.name, port(f.read_text(), libc, f.name))
    web = libc + ["CartridgeCore", "FoundationNetworking"]
    for name in CONSOLE: write(src / "CartridgeUI" / (Path(name).name + ".swift"), port((ios / "Console" / (name + ".swift")).read_text(), web, Path(name).name + ".swift"))
    for name, mark in CUT.items():
        text = (ios / "Console" / (name + ".swift")).read_text(); assert mark in text, name
        write(src / "CartridgeUI" / (Path(name).name + ".swift"), port(text[:text.index(mark)], web, Path(name).name + ".swift"))
    text = (ios / "Platform/Engine/Session.swift").read_text(); a, b = text.index("public enum QuickResume {"), text.index("public struct StageCue")
    write(src / "CartridgeUI/QuickResume.swift", port("import CryptoKit\nimport Foundation\n" + text[a:b], web, "QuickResume.swift"))
    for f in sorted((HERE / "Console").glob("*.swift")): write(src / "CartridgeUI" / f.name, f.read_text())
    game = ios / "Packages/Emerald"; listed = [n for n in (game / "Sources.txt").read_text().split() if n.endswith(".swift")]
    extra = json.loads((game / "package.json").read_text())["support"] + ["Package.swift"]
    for n in listed + extra:
        f = game / "Sources" / n if (game / "Sources" / n).exists() else game / n
        write(src / "Emerald" / n, port(f.read_text(), libc + ["EmeraldC"], n))
    for f in sorted((HERE / "Game").glob("*.swift")): write(src / "Emerald" / f.name, f.read_text())
    for f in sorted((HERE / "Cast").glob("*.swift")): write(src / "ReverieCast" / f.name, f.read_text())
    for f in sorted((ios / "Import/GLB").glob("*.swift")): write(src / "ModelImport" / f.name, port(f.read_text(), libc, f.name))
    # The pack list names the oldest console it is for.
    version = re.search(r'APP_VERSION = "([\d.]+)"', (ios / "Console/build.py").read_text())[1]
    write(src / "ReverieLibc/Version.swift", f'extension ReverieFolders {{ public static let console = "{version}" }}\n')
    core = ios / "Platform/Core"
    def module(name, *headers, link=""):
        write(src / name / "module.modulemap", f"module {name} [system] {{\n" + "".join(f'  header "{h}"\n' for h in headers) + (f'  link "{link}"\n' if link else "") + "  export *\n}\n")
    module("CReverie", HERE.parent / "native/support.h"); module("RvGPU", HERE.parent / "gpu/include/gpu.h"); module("CPlutoVG", libs / "plutovg/include/plutovg.h", HERE.parent / "native/vector_image.h")
    module("Compression", HERE.parent / "native/compression/compression.h"); module("CartridgeCore", core / "GameCore.h"); module("EmeraldC", game / "Sources/Game.h", game / "Sources/CartridgeText.h")
    module("DracoBridge", ios / "Import/GLB/DracoBridge.h")
    write(src / "zlib/shim.h", "#include <zlib.h>\n"); module("zlib", src / "zlib/shim.h", link="z")
    text = (HERE / "Package.swift").read_text()
    for k, v in {"CORE": core, "EMERALD": game / "Sources", "NATIVE": native}.items(): text = text.replace(f"@{k}@", str(v))
    write(out / "Package.swift", text)
    for f in [f for f in src.rglob("*") if f.is_file() and f not in WRITTEN]: f.unlink()
    # A fresh checkout gives every C header a new date, which would compile the whole game again. Date them by content.
    for f in [*core.glob("*.h"), *(game / "Sources").glob("*.h"), *(ios / "Import/GLB").glob("*.h"), *(HERE.parent / "native").rglob("*.h"), *(HERE.parent / "gpu/include").glob("*.h"), *(libs / "plutovg/include").glob("*.h")]:
        t = 1_500_000_000 + zlib.crc32(f.read_bytes()) % 200_000_000; os.utime(f, (t, t))
    if EDITS.keys() - SEEN: sys.exit(f"Edits for files that were never read: {sorted(EDITS.keys() - SEEN)}")
    print(sum(1 for _ in src.rglob("*.swift")), "Swift files in", out)


if __name__ == "__main__": main()

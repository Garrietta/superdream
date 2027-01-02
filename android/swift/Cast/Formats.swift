// Readers for the files people share characters in: PMX from MikuMikuDance, SMD from game rips, and GLB.
import CoreGraphics
import Foundation
import ImageIO
import ModelImport
import simd

public enum Formats {
  /// The folder into which the app copies what the player picks.
  static let incoming = "Incoming people"
  public static let models: Set<String> = ["pmx", "smd", "glb"], pictures: Set<String> = ["png", "jpg", "jpeg", "bmp", "tga", "webp"]

  public static func read(_ file: URL) throws -> Figure {
    let data = try Data(contentsOf: file, options: .mappedIfSafe)
    guard data.count < 256 << 20 else { throw Trouble("The file is larger than 256 MB.") }
    var f: Figure; switch file.pathExtension.lowercased() {
    case "pmx": f = try pmx(data, file)
    case "smd": f = try smd(data, file)
    case "glb": f = try glb(data)
    default: throw Trouble("Reverie reads .pmx, .smd and .glb files.")
    }
    f.heal(); return f
  }

  // MARK: PMX
  static func pmx(_ data: Data, _ file: URL) throws -> Figure {
    var r = Reader(data); guard try Array(r.bytes(4)) == Array("PMX ".utf8) else { throw Trouble("This is not a PMX file. Files ending in .pmd are older and can’t be read.") }
    _ = try r.float(); let g = try r.bytes(r.u8()).map(Int.init); guard g.count >= 8, g[1] <= 4 else { throw Trouble("This PMX file is of an unknown kind.") }
    func text(_ r: inout Reader) throws -> String { let n = try r.count(1 << 20), b = Data(try r.bytes(n)); return String(data: b, encoding: g[0] == 0 ? .utf16LittleEndian : .utf8) ?? "" }
    for _ in 0..<4 { _ = try text(&r) }
    var f = Figure(); let flip = V3(1, 1, -1)   // MikuMikuDance counts depth the other way
    var all = [Figure.Corner](); let n = try r.count(600_000); all.reserveCapacity(n)
    for _ in 0..<n {
      let p = try r.v3() * flip, m = try r.v3() * flip, uv = try r.v2(); for _ in 0..<g[1] { _ = try r.v4() }
      var b = SIMD4<Int32>(repeating: 0), w = V4(1, 0, 0, 0); func bone(_ r: inout Reader) throws -> Int32 { Int32(max(0, try r.int(g[5]))) }
      switch try r.u8() {
      case 0: b.x = try bone(&r)
      case 1: b.x = try bone(&r); b.y = try bone(&r); w.x = try r.float(); w.y = 1 - w.x
      case 2, 4: for k in 0..<4 { b[k] = try bone(&r) }; w = try r.v4()
      case 3: b.x = try bone(&r); b.y = try bone(&r); w.x = try r.float(); w.y = 1 - w.x; for _ in 0..<3 { _ = try r.v3() }
      default: throw Trouble("The PMX file has corners of an unknown kind.")
      }
      _ = try r.float(); all.append(.init(p: p, n: m, uv: uv, color: V3(repeating: 1), bones: b, weights: w))
    }
    let corners = try r.count(6_000_000); var faces = [UInt32](); faces.reserveCapacity(corners)
    for _ in 0..<corners { try r.need(g[2]); var v = 0; for k in 0..<g[2] { v |= Int(r.d[r.at + k]) << (8 * k) }; r.at += g[2]; guard v < n else { throw Trouble("The PMX file is damaged.") }; faces.append(UInt32(v)) }
    var names = [String](); for _ in 0..<(try r.count(4096)) { names.append(try text(&r)) }
    var shelf = Shelf(file.deletingLastPathComponent()), at = 0
    for _ in 0..<(try r.count(4096)) {
      _ = try text(&r); _ = try text(&r); let diffuse = try r.v4(); _ = try r.v4(); let ambient = try r.v3(); _ = try r.u8(); _ = try r.v4(); _ = try r.float()
      let picture = try r.int(g[3]); _ = try r.int(g[3]); _ = try r.u8(); if try r.u8() == 0 { _ = try r.int(g[3]) } else { _ = try r.u8() }; _ = try text(&r)
      let size = try r.count(corners); guard at + size <= faces.count else { throw Trouble("The PMX file is damaged.") }; let part = faces[at..<at + size]; at += size
      if diffuse.w < 0.45 || size < 3 { continue }   // Layers that only show in some expressions
      let map = names.indices.contains(picture) ? shelf.find(names[picture]) : nil; if map == nil, names.indices.contains(picture) { f.missing += 1 }
      let t = simd_min(V3(diffuse.x, diffuse.y, diffuse.z) * 0.6 + ambient, V3(repeating: 1)), tint = map != nil ? V3(repeating: 1) : V3(pow(t.x, 2.2), pow(t.y, 2.2), pow(t.z, 2.2))
      f.add(all, part, tint, map)
    }
    f.textures = shelf.pictures
    for _ in 0..<(try r.count(65_535)) {
      let name = try text(&r), english = try text(&r), point = try r.v3() * flip, parent = try r.int(g[5]); _ = try r.int(); let flags = try r.int(2)
      if flags & 1 != 0 { _ = try r.int(g[5]) } else { _ = try r.v3() }
      if flags & 0x300 != 0 { _ = try r.int(g[5]); _ = try r.float() }
      if flags & 0x400 != 0 { _ = try r.v3() }; if flags & 0x800 != 0 { _ = try r.v3(); _ = try r.v3() }; if flags & 0x2000 != 0 { _ = try r.int() }
      if flags & 0x20 != 0 { _ = try r.int(g[5]); _ = try r.int(); _ = try r.float(); for _ in 0..<(try r.count(1024)) { _ = try r.int(g[5]); if try r.u8() == 1 { _ = try r.v3(); _ = try r.v3() } } }
      f.bones.append(.init(name: name.isEmpty ? english : name, parent: parent, point: point))
    }
    return f
  }

  // MARK: SMD
  static func smd(_ data: Data, _ file: URL) throws -> Figure {
    guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { throw Trouble("The SMD file can’t be read.") }
    var f = Figure(), part = "", frame = 0, local = [Int: (V3, V3)](), shelf = Shelf(file.deletingLastPathComponent()), groups = [(String, [Figure.Corner])](), place = [String: Int](), picture = "", left = 0
    for raw in text.split(whereSeparator: \.isNewline) {
      let line = raw.trimmingCharacters(in: .whitespaces); if line.isEmpty || line.hasPrefix("//") || line.hasPrefix("version") { continue }
      if line == "end" { part = ""; continue }
      if part.isEmpty { part = line; continue }
      switch part {
      case "nodes":
        guard let a = line.firstIndex(of: "\""), let b = line.lastIndex(of: "\""), a < b, let id = Int(line[..<a].trimmingCharacters(in: .whitespaces)), id == f.bones.count, let up = Int(line[line.index(after: b)...].trimmingCharacters(in: .whitespaces)) else { throw Trouble("The SMD file’s bones can’t be read.") }
        f.bones.append(.init(name: String(line[line.index(after: a)..<b]), parent: up, point: .zero))
      case "skeleton":
        if line.hasPrefix("time") { frame += 1; continue }; if frame > 1 { continue }
        let v = line.split(separator: " ").compactMap { Float($0) }; if v.count >= 7 { local[whole(v[0])] = (V3(v[1], v[2], v[3]), V3(v[4], v[5], v[6])) }
      case "triangles":
        if left == 0 { picture = line; left = 3; continue }; left -= 1
        let v = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).compactMap { Float($0) }; guard v.count >= 9 else { throw Trouble("The SMD file’s surface can’t be read.") }
        var b = SIMD4<Int32>(repeating: 0), w = V4.zero, sum: Float = 0
        if v.count > 9 { for k in 0..<max(0, min(4, whole(v[9]))) where 11 + 2 * k < v.count { b[k] = Int32(max(0, whole(v[10 + 2 * k]))); w[k] = v[11 + 2 * k]; sum += w[k] } }
        if sum < 0.999 { let k = w[0] == 0 ? 0 : 3; b[k] = Int32(max(0, whole(v[0]))); w[k] = 1 - sum }
        let c = Figure.Corner(p: V3(v[1], v[2], v[3]), n: V3(v[4], v[5], v[6]), uv: V2(v[7], 1 - v[8]), color: V3(repeating: 1), bones: b, weights: w)
        if let g = place[picture] { groups[g].1.append(c) } else { place[picture] = groups.count; groups.append((picture, [c])) }
      default: break
      }
    }
    var turns = [simd_float3x3](repeating: matrix_identity_float3x3, count: f.bones.count)
    for i in f.bones.indices {
      let (p, a) = local[i] ?? (.zero, .zero), own = axis(a.z, V3(0, 0, 1)) * axis(a.y, V3(0, 1, 0)) * axis(a.x, V3(1, 0, 0)), up = f.bones[i].parent
      if f.bones.indices.contains(up), up < i { f.bones[i].point = f.bones[up].point + turns[up] * p; turns[i] = turns[up] * own } else { f.bones[i].point = p; turns[i] = own }
    }
    guard !groups.isEmpty else { throw Trouble("This SMD file holds no surface. It may be a movement only.") }
    for (name, corners) in groups { let map = shelf.find(name); if map == nil { f.missing += 1 }; f.add(corners, Array(0..<UInt32(corners.count / 3 * 3))[...], V3(repeating: 1), map) }
    f.textures = shelf.pictures; return f
  }

  // MARK: GLB
  /// The reader was written for creatures and is strict. What characters often bring and a still pose doesn't need is taken
  /// out first: expressions, more than four weights, and ways to shine. Bone names keep their words.
  static func soften(_ data: Data) -> Data {
    guard data.count > 28, data.starts(with: "glTF".utf8) else { return data }; func word(_ o: Int) -> Int { (0..<4).reduce(0) { $0 | Int(data[data.startIndex + o + $1]) << (8 * $1) } }
    let n = word(12); guard n > 0, 20 + n + 8 <= data.count, var doc = (try? JSONSerialization.jsonObject(with: data.subdata(in: data.startIndex + 20..<data.startIndex + 20 + n))) as? [String: Any] else { return data }
    let needed: Set<String> = ["KHR_draco_mesh_compression", "KHR_mesh_quantization", "EXT_texture_webp", "KHR_texture_transform", "EXT_meshopt_compression", "KHR_texture_basisu"]
    for k in ["extensionsRequired", "extensionsUsed"] { if let l = doc[k] as? [String] { let left = l.filter(needed.contains); doc[k] = left.isEmpty ? nil : left } }
    for k in ["animations", "cameras", "extensions", "extras"] { doc[k] = nil }
    var clear = Set<Int>()
    if var l = doc["materials"] as? [[String: Any]] { for i in l.indices {
      if var b = l[i]["pbrMetallicRoughness"] as? [String: Any], var c = b["baseColorFactor"] as? [Double], c.count == 4 { if c[3] < 0.45 { clear.insert(i) }; c[3] = 1; b["baseColorFactor"] = c.map { min(1, max(0, $0)) }; l[i]["pbrMetallicRoughness"] = b }
      if l[i]["alphaMode"] as? String == "BLEND" { l[i]["alphaMode"] = "MASK" }; l[i]["extensions"] = nil }; doc["materials"] = l }
    if var l = doc["meshes"] as? [[String: Any]] { for i in l.indices { l[i]["weights"] = nil; if let ps = l[i]["primitives"] as? [[String: Any]] {
      // A surface of points is skipped by the reader, and a mesh without any surface is not allowed.
      l[i]["primitives"] = ps.map { p in var p = p; p["targets"] = nil; if var a = p["attributes"] as? [String: Any] { for k in 1..<4 { a["JOINTS_\(k)"] = nil; a["WEIGHTS_\(k)"] = nil }; p["attributes"] = a }; if let m = p["material"] as? Int, clear.contains(m) { p["mode"] = 0 }; return p } } }; doc["meshes"] = l }
    if var l = doc["nodes"] as? [[String: Any]] { for i in l.indices { l[i]["weights"] = nil; l[i]["extensions"] = nil; if let s = l[i]["name"] as? String { l[i]["name"] = String(s.map { ":/\\".contains($0) ? "_" : $0 }.prefix(60)) } }; doc["nodes"] = l }
    guard var json = try? JSONSerialization.data(withJSONObject: doc) else { return data }; while json.count % 4 != 0 { json.append(0x20) }
    func put(_ v: Int) -> [UInt8] { (0..<4).map { UInt8(truncatingIfNeeded: v >> (8 * $0)) } }
    let rest = data.subdata(in: data.startIndex + 20 + n..<data.startIndex + min(data.count, 20 + n + 8 + word(20 + n))); return Data("glTF".utf8) + put(2) + put(20 + json.count + rest.count) + put(json.count) + put(0x4e4f_534a) + json + rest
  }
  static func glb(_ data: Data) throws -> Figure {
    let input = try GLB.Input(soften(data)), mesh = try input.model(); var f = Figure(), budget = 16 << 20
    f.bones = mesh.joints.map { .init(name: $0.name, parent: $0.parent, point: $0.point) }
    for t in mesh.textures { let p = try input.pixels(t, allowance: budget); budget -= p.width * p.height; f.textures.append(Picture(width: p.width, height: p.height, rgba: p.rgba)) }
    // Parts without weights hang on a bone in the file, such as a hat on the head. The reader doesn't say which, so they go with what is nearest.
    let near = mesh.parts.contains { !$0.skinned } && !mesh.joints.isEmpty ? mesh.parts.filter(\.skinned).flatMap(\.vertices) : []
    for p in mesh.parts {
      var on: Int32 = 0; if !p.skinned, !near.isEmpty, !p.vertices.isEmpty { let c = p.vertices.reduce(V3.zero) { $0 + $1.point } / Float(p.vertices.count); var best = Float.infinity; for v in near { let d = simd_distance_squared(v.point, c); if d < best { best = d; on = Int32(v.skin[0]) } } }
      f.parts.append(.init(corners: p.vertices.map { v in
        var b = SIMD4<Int32>(on, 0, 0, 0), w = V4(1, 0, 0, 0); if p.skinned { for k in 0..<4 { b[k] = Int32(v.skin[k]); w[k] = Float(v.skin[k + 4]) / 255 } }
        return .init(p: v.point, n: v.normal, uv: v.uv, color: v.color, bones: b, weights: w)
      }, triangles: p.indices, texture: p.texture - 1))
    }
    return f
  }
}

func axis(_ a: Float, _ v: V3) -> simd_float3x3 {
  let c = cos(a), s = sin(a), t = 1 - c
  return simd_float3x3(V3(t * v.x * v.x + c, t * v.x * v.y + s * v.z, t * v.x * v.z - s * v.y), V3(t * v.x * v.y - s * v.z, t * v.y * v.y + c, t * v.y * v.z + s * v.x), V3(t * v.x * v.z + s * v.y, t * v.y * v.z - s * v.x, t * v.z * v.z + c))
}

extension Figure {
  /// Takes the corners that these triangles use, once each. Triangles with the same picture share a part.
  mutating func add(_ all: [Corner], _ triangles: ArraySlice<UInt32>, _ tint: V3, _ texture: Int?) {
    let t = texture ?? -1; var k = parts.firstIndex { $0.texture == t } ?? -1; if k < 0 { k = parts.count; parts.append(.init(corners: [], triangles: [], texture: t)) }
    struct Key: Hashable { let a: V3, b: V3, c: V2 }; var seen = [UInt32: UInt32](), same = [Key: UInt32]()
    for i in triangles {
      if let j = seen[i] { parts[k].triangles.append(j); continue }
      var c = all[Int(i)]; c.color = tint; let key = Key(a: c.p, b: c.n, c: c.uv)
      let j = same[key] ?? { parts[k].corners.append(c); let j = UInt32(parts[k].corners.count - 1); same[key] = j; return j }(); seen[i] = j; parts[k].triangles.append(j)
    }
  }
}

/// The pictures that lie near a model, found by the names the model uses for them.
struct Shelf {
  private var files = [String: URL](), loose = [String: URL](); private(set) var pictures = [Picture](); private var known = [URL: Int]()
  init(_ folder: URL) {
    func look(_ u: URL) -> [URL] { (FileManager.default.enumerator(at: u, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []).filter { Formats.pictures.contains($0.pathExtension.lowercased()) } }
    // Some archives keep models and pictures in two folders side by side.
    var all = look(folder), at = folder; for _ in 0..<2 where all.isEmpty && !at.lastPathComponent.hasPrefix(Formats.incoming) { at = at.deletingLastPathComponent(); all = look(at) }
    for u in all.sorted(by: { $0.path.count < $1.path.count }) {
      let n = u.lastPathComponent.lowercased(); if files[n] == nil { files[n] = u }; let s = Self.stem(n); if loose[s] == nil { loose[s] = u }
    }
  }
  private static func stem(_ s: String) -> String { let n = s.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? s, k = n.lastIndex(of: "."); return String(k.map { n[..<$0] } ?? n[...]).lowercased() }
  mutating func find(_ name: String) -> Int? {
    let last = (name.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? name).lowercased()
    guard let u = files[last] ?? loose[Self.stem(last)] ?? loose[last] else { return nil }; if let k = known[u] { return k }
    guard pictures.count < 40, let d = try? Data(contentsOf: u), let p = Picture(file: d) else { return nil }; pictures.append(p); known[u] = pictures.count - 1; return pictures.count - 1
  }
}

extension Picture {
  /// Decodes a picture and keeps its longer side at 1024 or less.
  init?(file d: Data) {
    guard var p = Self.tga(d) ?? Self.common(d) else { return nil }
    while max(p.width, p.height) > 1024 { p = p.half() }; self = p
  }
  private static func common(_ d: Data) -> Picture? {
    guard let s = CGImageSourceCreateWithData(d as CFData, nil), let i = CGImageSourceCreateImageAtIndex(s, 0, nil), i.width > 0, i.height > 0, i.width <= 8192, i.height <= 8192 else { return nil }
    var px = i.pixels; for k in stride(from: 0, to: px.count, by: 4) where px[k + 3] != 0 && px[k + 3] != 255 { let a = Int(px[k + 3]); for c in 0..<3 { px[k + c] = UInt8(min(255, (Int(px[k + c]) * 255 + a / 2) / a)) } }
    return Picture(width: i.width, height: i.height, rgba: px)
  }
  /// Targa has no mark of its own at the start, so its head has to make sense.
  private static func tga(_ d: Data) -> Picture? {
    let b = [UInt8](d); guard b.count > 18, [2, 3, 10, 11].contains(b[2]), b[1] == 0, [8, 24, 32].contains(b[16]), !d.starts(with: [0x89, 0x50]), !d.starts(with: [0xff, 0xd8]), !d.starts(with: "BM".utf8) else { return nil }
    let w = Int(b[12]) | Int(b[13]) << 8, h = Int(b[14]) | Int(b[15]) << 8, n = Int(b[16]) / 8, packed = b[2] >= 10; guard w > 0, h > 0, w <= 8192, h <= 8192 else { return nil }
    var px = [UInt8](repeating: 255, count: w * h * 4), at = 18 + Int(b[0]), i = 0; let down = b[17] & 0x20 != 0
    func put(_ i: Int, _ a: Int) { let y = i / w, o = ((down ? y : h - 1 - y) * w + i % w) * 4; if n == 1 { for c in 0..<3 { px[o + c] = b[a] } } else { px[o] = b[a + 2]; px[o + 1] = b[a + 1]; px[o + 2] = b[a]; if n == 4 { px[o + 3] = b[a + 3] } } }
    while i < w * h {
      if !packed { guard at + n <= b.count else { return nil }; put(i, at); at += n; i += 1; continue }
      guard at < b.count else { return nil }; let head = b[at], count = Int(head & 0x7f) + 1; at += 1
      if head & 0x80 != 0 { guard at + n <= b.count else { return nil }; for _ in 0..<count where i < w * h { put(i, at); i += 1 }; at += n }
      else { guard at + n * count <= b.count else { return nil }; for k in 0..<count where i < w * h { put(i, at + k * n); i += 1 }; at += n * count }
    }
    return Picture(width: w, height: h, rgba: px)
  }
  func half() -> Picture {
    let w = max(1, width / 2), h = max(1, height / 2); var o = [UInt8](repeating: 0, count: w * h * 4)
    for y in 0..<h { for x in 0..<w { for c in 0..<4 { var s = 2; for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] { s += Int(rgba[(min(height - 1, 2 * y + dy) * width + min(width - 1, 2 * x + dx)) * 4 + c]) }; o[(y * w + x) * 4 + c] = UInt8(s / 4) } } }
    return Picture(width: w, height: h, rgba: o)
  }
}

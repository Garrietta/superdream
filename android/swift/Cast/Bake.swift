// Writes a figure the way the game keeps its own people: every pose in full, one after the other.
import Foundation
import ModelImport
import simd

extension Body {
  public enum Act { case walk, pitch, ride(race: Bool) }
  private func stances(_ act: Act) -> [Stance] {
    switch act {
    case .walk: return [standing()] + (0..<12).map { walking(Float($0) / 12) }
    case .pitch: return (0..<13).map(pitching)
    case .ride(let race): return (0..<19).map { riding($0, race: race) }
    }
  }
  /// What someone holds or rides, from the game's own pack: the same number of poses in full.
  public struct Prop { public let stride: Int, body: Data, triangles: Data, chunk: [String: Any] }

  /// Writes a folder as the game expects it.
  public func write(to folder: URL, name: String, graphic: Int, act: Act = .walk, props: [Prop] = [], pictures: URL? = nil) throws {
    let poses = stances(act), shapes = poses.map(shape); let actor: Int; if case .pitch = act { actor = 410 } else { actor = 1 }
    let fm = FileManager.default; try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    var data = Data(), chunks = [[String: Any]](), at = 0; data.reserveCapacity(figure.corners * 20 * poses.count)
    func part(_ x: Float, _ k: Float) -> Int16 { Int16(simd_clamp((x * k).rounded(), -32767, 32767)) }
    func byte(_ x: Float) -> UInt8 { UInt8(simd_clamp(x.rounded(), 0, 255)) }
    for p in figure.parts {
      let first = data.count; var block = [UInt8](); block.reserveCapacity(p.corners.count * 20)
      for s in shapes { block.removeAll(keepingCapacity: true)
        for (i, c) in p.corners.enumerated() { let q = s.p[at + i], n = s.n[at + i]
          for v in [part(q.x, 768), part(q.y, 768), part(q.z, 768), part(c.uv.x, 1024), part(c.uv.y, 1024)] { let b = UInt16(bitPattern: v); block.append(UInt8(b & 255)); block.append(UInt8(b >> 8)) }
          block += [byte(n.x * 127 + 128), byte(n.y * 127 + 128), byte(n.z * 127 + 128), 0, byte(c.color.x.squareRoot() * 160), byte(c.color.y.squareRoot() * 160), byte(c.color.z.squareRoot() * 160), 0, 0, 0] }
        data.append(contentsOf: block) }
      chunks.append(["actor": actor, "material": 8, "vertex": first, "tex": p.texture + 1, "stride": p.corners.count * 20, "poses": poses.count, "start": 0, "count": p.triangles.count, "left": -1, "right": 1, "near": -1, "far": 1, "top": Double(height)]); at += p.corners.count
    }
    for (i, p) in figure.parts.enumerated() { chunks[i]["start"] = data.count; p.triangles.withUnsafeBytes { data.append(contentsOf: $0) } }
    for p in props where p.body.count == p.stride * poses.count { var c = p.chunk; c["actor"] = 1; c["tex"] = 0; c["vertex"] = data.count; data.append(p.body); c["start"] = data.count; data.append(p.triangles); chunks.append(c) }
    try data.write(to: folder.appendingPathComponent("scene.bin"))
    // Several looks of one person share their pictures on disk.
    for (i, t) in figure.textures.enumerated() { let name = "t\(i + 1).png", to = folder.appendingPathComponent(name), one = (pictures ?? folder).appendingPathComponent(name); try? fm.removeItem(at: to)
      if pictures == nil || !fm.fileExists(atPath: one.path) { var px = t.rgba; for k in stride(from: 3, to: px.count, by: 4) { px[k] = 255 }; try GLB.Pixels(width: t.width, height: t.height, rgba: px).png().write(to: one) }
      if pictures != nil { do { try fm.linkItem(at: one, to: to) } catch { try fm.copyItem(at: one, to: to) } } }
    let scene: [String: Any] = ["name": name, "graphics": graphic, "bytes": data.count, "textures": figure.textures.count + 1, "chunks": chunks]
    try JSONSerialization.data(withJSONObject: scene, options: .sortedKeys).write(to: folder.appendingPathComponent("scene.json"))
  }

  /// A small portrait for the list. `turn` looks from the side.
  public func portrait(_ s: Int = 0, width w: Int = 144, height h: Int = 192, turn: Float = 0.35, act: Act = .walk) -> Picture {
    let m = shape(stances(act)[s]), k = Float(h) * 0.86 / height, c = cos(turn), n = sin(turn); var px = [UInt8](repeating: 0, count: w * h * 4), deep = [Float](repeating: -.infinity, count: w * h), at = 0
    let see = { (p: V3) in V3(Float(w) / 2 + (p.x * c - p.z * n) * k, Float(h) * 0.95 - p.y * k, (p.z * c + p.x * n)) }, sun = simd_normalize(V3(-0.4, 0.7, 0.75))
    for p in figure.parts { let map = figure.textures.indices.contains(p.texture) ? figure.textures[p.texture] : nil
      for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let v = (0..<3).map { Int(p.triangles[i + $0]) }, q = v.map { see(m.p[at + $0]) }
        let area = (q[1].x - q[0].x) * (q[2].y - q[0].y) - (q[2].x - q[0].x) * (q[1].y - q[0].y); if abs(area) < 1e-6 { continue }
        let x0 = max(0, Int(min(q[0].x, q[1].x, q[2].x))), x1 = min(w - 1, Int(max(q[0].x, q[1].x, q[2].x)) + 1), y0 = max(0, Int(min(q[0].y, q[1].y, q[2].y))), y1 = min(h - 1, Int(max(q[0].y, q[1].y, q[2].y)) + 1); if x0 > x1 || y0 > y1 { continue }
        for y in y0...y1 { for x in x0...x1 { let fx = Float(x) + 0.5, fy = Float(y) + 0.5, b = ((fx - q[0].x) * (q[2].y - q[0].y) - (q[2].x - q[0].x) * (fy - q[0].y)) / area, d = ((q[1].x - q[0].x) * (fy - q[0].y) - (fx - q[0].x) * (q[1].y - q[0].y)) / area, a = 1 - b - d
          if a < -0.001 || b < -0.001 || d < -0.001 { continue }; let z = q[0].z * a + q[1].z * b + q[2].z * d, o = y * w + x; if z <= deep[o] { continue }; deep[o] = z
          let e = [p.corners[v[0]], p.corners[v[1]], p.corners[v[2]]], uv = e[0].uv * a + e[1].uv * b + e[2].uv * d, tone = e[0].color * a + e[1].color * b + e[2].color * d, normal = simd_normalize(m.n[at + v[0]] * a + m.n[at + v[1]] * b + m.n[at + v[2]] * d + V3(0, 1e-6, 0))
          let light = 0.62 + 0.45 * max(0, simd_dot(V3(normal.x * c - normal.z * n, normal.y, normal.z * c + normal.x * n), sun)), paint = (map?.color(uv) ?? V3(repeating: 1)) * V3(tone.x.squareRoot(), tone.y.squareRoot(), tone.z.squareRoot()) * light
          for j in 0..<3 { px[o * 4 + j] = UInt8(simd_clamp(paint[j] * 255, 0, 255)) }; px[o * 4 + 3] = 255 } } }
      at += p.corners.count }
    return Picture(width: w, height: h, rgba: px)
  }
}
public extension Picture { func png() throws -> Data { try GLB.Pixels(width: width, height: height, rgba: rgba).png() } }

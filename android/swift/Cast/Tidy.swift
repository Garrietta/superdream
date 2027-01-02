// Small repairs that the game's simple way of drawing people asks for.
import Foundation
import simd

extension Figure {
  /// The game draws people without holes, and neither repeats nor mirrors their pictures.
  mutating func tidy() {
    unfold(); var kept = [Part]()
    for var p in parts where p.triangles.count > 2 {
      if textures.indices.contains(p.texture) {
        // Layers that are mostly see-through, such as a shine over the eyes, would cover what is below.
        let t = textures[p.texture]
        if t.seeThrough { var left = [UInt32](); left.reserveCapacity(p.triangles.count)
          for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let q = p.triangles[i..<i + 3], uv = q.map { p.corners[Int($0)].uv }; var sum: Float = 0
            for w in [V3(1, 1, 1) / 3, V3(0.8, 0.1, 0.1), V3(0.1, 0.8, 0.1), V3(0.1, 0.1, 0.8), V3(0.45, 0.45, 0.1), V3(0.1, 0.45, 0.45), V3(0.45, 0.1, 0.45)] { sum += t.alpha(uv[0] * w.x + uv[1] * w.y + uv[2] * w.z) }
            if sum > 7 * 0.4 { left += q } }
          p.triangles = left }
      }
      // The game doesn't repeat pictures on people. Move each triangle to the copy that is the picture itself.
      struct Key: Hashable { let i: UInt32, x, y: Int32 }; var to = [Key: UInt32](), corners = [Corner](), order = [UInt32](); order.reserveCapacity(p.triangles.count); corners.reserveCapacity(p.corners.count)
      for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let q = p.triangles[i..<i + 3]; var m = V2.zero, inside = true; for k in q { let uv = p.corners[Int(k)].uv; m += uv / 3; if uv.min() < -0.006 || uv.max() > 1.006 { inside = false } }; if inside { m = .zero }; let cell = simd_clamp(V2(m.x.rounded(.down), m.y.rounded(.down)), V2(repeating: -1e6), V2(repeating: 1e6)), x = Int32(cell.x), y = Int32(cell.y)
        for k in q { let key = Key(i: k, x: x, y: y); if let j = to[key] { order.append(j); continue }; var c = p.corners[Int(k)]; c.uv -= cell; to[key] = UInt32(corners.count); order.append(UInt32(corners.count)); corners.append(c) } }
      p.corners = corners; p.triangles = order; if !corners.isEmpty { kept.append(p) }
    }
    parts = kept; let used = Set(parts.map(\.texture)).filter { textures.indices.contains($0) }.sorted(), to = Dictionary(uniqueKeysWithValues: used.enumerated().map { ($1, $0) }); textures = used.map { textures[$0] }; for i in parts.indices { parts[i].texture = to[parts[i].texture] ?? -1 }
    spread()
  }

  /// Triangles that still reach over an edge get a larger picture, in which the neighbouring copies are painted.
  private mutating func spread() {
    for t in textures.indices {
      let mine = parts.indices.filter { parts[$0].texture == t }; var lo = V2(repeating: 0), hi = V2(repeating: 1); for k in mine { for c in parts[k].corners { lo = simd_min(lo, c.uv); hi = simd_max(hi, c.uv) } }
      // A hair over the edge is rounding. Far beyond it is a surface that nobody can see properly anyway.
      for a in 0..<2 { if lo[a] > -0.006 { lo[a] = 0 }; if hi[a] < 1.006 { hi[a] = 1 } }; lo = simd_max(lo, V2(repeating: -3)); hi = simd_min(hi, V2(repeating: 4)); let size = hi - lo
      if size.x > 1 || size.y > 1 { textures[t] = textures[t].tiled(lo, size) }
      for k in mine { for i in parts[k].corners.indices { parts[k].corners[i].uv = simd_clamp((parts[k].corners[i].uv - lo) / size, .zero, V2(repeating: 1)) } }
    }
  }

  /// Handheld games often paint half a face and mirror it. The files don't say so, but the two halves of the body do: a
  /// point on the left and its twin on the right then show the same paint only if the picture is mirrored.
  private mutating func unfold() {
    func wave(_ x: Float) -> Float { let m = x - 2 * (x / 2).rounded(.down); return m > 1 ? 2 - m : m }
    func part(_ x: Float) -> Float { x - x.rounded(.down) }
    struct Key: Hashable { let x, y, z: Int32 }
    for t in textures.indices {
      let mine = parts.indices.filter { parts[$0].texture == t }; var votes = [V2.zero, V2.zero], size: Float = 0; for k in mine { for c in parts[k].corners { size = max(size, abs(c.p.x), abs(c.p.y), abs(c.p.z)) } }; if size <= 0 { continue }
      let grid = 4000 / size
      for k in mine { var right = [Key: V2](); let all = parts[k].corners; guard all.contains(where: { $0.uv.x < -0.01 || $0.uv.x > 1.01 || $0.uv.y < -0.01 || $0.uv.y > 1.01 }) else { continue }
        func key(_ p: V3, _ s: Float) -> Key? { let q = V3(p.x * s, p.y, p.z) * grid; return simd_length(q) < 1e6 ? Key(x: Int32(q.x.rounded()), y: Int32(q.y.rounded()), z: Int32(q.z.rounded())) : nil }
        for c in all where c.p.x < 0 { if let q = key(c.p, -1) { right[q] = c.uv } }
        for c in all where c.p.x > 0 { guard let q = key(c.p, 1), let u = right[q] else { continue }
          for a in 0..<2 where max(abs(c.uv[a] - 0.5), abs(u[a] - 0.5)) > 0.51 { let m = abs(wave(c.uv[a]) - wave(u[a])) < 0.004, r = abs(part(c.uv[a]) - part(u[a])) < 0.004; if m && !r { votes[0][a] += 1 } else if r && !m { votes[1][a] += 1 } } }
      }
      let x = votes[0].x > 3 && votes[0].x > votes[1].x * 2, y = votes[0].y > 3 && votes[0].y > votes[1].y * 2; if !x && !y { continue }
      textures[t] = textures[t].mirrored(x, y); for k in mine { for i in parts[k].corners.indices { if x { parts[k].corners[i].uv.x /= 2 }; if y { parts[k].corners[i].uv.y /= 2 } } }
    }
  }
}

extension Picture {
  var seeThrough: Bool { var n = 0; for i in stride(from: 3, to: rgba.count, by: 4) where rgba[i] < 128 { n += 1 }; return n * 500 > width * height }
  private func at(_ uv: V2) -> Int { let u = uv.x - uv.x.rounded(.down), v = uv.y - uv.y.rounded(.down); guard u.isFinite, v.isFinite else { return 0 }; return (min(height - 1, Int(v * Float(height))) * width + min(width - 1, Int(u * Float(width)))) * 4 }
  func alpha(_ uv: V2) -> Float { Float(rgba[at(uv) + 3]) / 255 }
  /// As the game paints people: nothing beyond the edge.
  func color(_ uv: V2) -> V3 { let i = at(simd_clamp(uv, .zero, V2(repeating: 0.99999))); return V3(Float(rgba[i]), Float(rgba[i + 1]), Float(rgba[i + 2])) / 255 }
  /// The part of the endlessly repeated picture that starts at `lo` and has this size.
  func tiled(_ lo: V2, _ size: V2) -> Picture {
    let w = min(2048, max(1, Int((Float(width) * size.x).rounded()))), h = min(2048, max(1, Int((Float(height) * size.y).rounded()))); var o = [UInt8](repeating: 0, count: w * h * 4)
    let xs = (0..<w).map { c -> Int in let u = lo.x + (Float(c) + 0.5) / Float(w) * size.x; return min(width - 1, Int((u - u.rounded(.down)) * Float(width))) }
    for r in 0..<h { let v = lo.y + (Float(r) + 0.5) / Float(h) * size.y, y = min(height - 1, Int((v - v.rounded(.down)) * Float(height))); for c in 0..<w { let a = (y * width + xs[c]) * 4, b = (r * w + c) * 4; for k in 0..<4 { o[b + k] = rgba[a + k] } } }
    return Picture(width: w, height: h, rgba: o)
  }
  func mirrored(_ x: Bool, _ y: Bool) -> Picture {
    let w = x ? width * 2 : width, h = y ? height * 2 : height; var o = [UInt8](repeating: 0, count: w * h * 4)
    for r in 0..<h { let sr = r < height ? r : 2 * height - 1 - r; for c in 0..<w { let sc = c < width ? c : 2 * width - 1 - c, a = (sr * width + sc) * 4, b = (r * w + c) * 4; for k in 0..<4 { o[b + k] = rgba[a + k] } } }
    return Picture(width: w, height: h, rgba: o)
  }
}

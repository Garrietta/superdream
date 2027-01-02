// Small repairs that the game's simple way of drawing people asks for.
import Foundation
import simd

extension Figure {
  /// The game draws people without holes, and repeats pictures instead of mirroring them.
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
      // Leave out corners that nothing uses any more, and keep picture places within what the file can say.
      var to = [UInt32: UInt32](), corners = [Corner](); p.triangles = p.triangles.map { i in to[i] ?? { corners.append(p.corners[Int(i)]); to[i] = UInt32(corners.count - 1); return UInt32(corners.count - 1) }() }
      if corners.isEmpty { continue }; var lo = V2(repeating: .infinity); for c in corners { lo = simd_min(lo, c.uv) }; let by = V2(lo.x.rounded(.down), lo.y.rounded(.down)); if by.x.isFinite, by.y.isFinite { for i in corners.indices { corners[i].uv = simd_clamp(corners[i].uv - by, V2(repeating: -31), V2(repeating: 31)) } }
      p.corners = corners; kept.append(p)
    }
    parts = kept; let used = Set(parts.map(\.texture)).filter { textures.indices.contains($0) }.sorted(), to = Dictionary(uniqueKeysWithValues: used.enumerated().map { ($1, $0) }); textures = used.map { textures[$0] }; for i in parts.indices { parts[i].texture = to[parts[i].texture] ?? -1 }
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
  func color(_ uv: V2) -> V3 { let i = at(uv); return V3(Float(rgba[i]), Float(rgba[i + 1]), Float(rgba[i + 2])) / 255 }
  func mirrored(_ x: Bool, _ y: Bool) -> Picture {
    let w = x ? width * 2 : width, h = y ? height * 2 : height; var o = [UInt8](repeating: 0, count: w * h * 4)
    for r in 0..<h { let sr = r < height ? r : 2 * height - 1 - r; for c in 0..<w { let sc = c < width ? c : 2 * width - 1 - c, a = (sr * width + sc) * 4, b = (r * w + c) * 4; for k in 0..<4 { o[b + k] = rgba[a + k] } } }
    return Picture(width: w, height: h, rgba: o)
  }
}

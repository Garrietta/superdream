// The land outside the maps. Each map's plants reach past its edges, as far as a camera can see, but the game leaves out
// those above and below the map. On a tall screen that is a wide strip of bare hills. Here they stand wherever no other map
// lies, and the gaps between them are filled with more of the nearest kind. Where the land turns into sea, sand or rock,
// nothing is planted: what is there already goes on.
import EmeraldC
import Foundation
import Metal
import simd

enum ReverieOutside {
  /// Off shows the maps as the original does.
  nonisolated(unsafe) static var open = true
  private struct Ground { let id: Int32, low, high: V2 }
  nonisolated(unsafe) private static var maps = [Ground](), others = [Ground](), own: Ground?
  nonisolated(unsafe) private static var woods = [Int32: (source: ObjectIdentifier, wood: Grove?)](), asked = Set<Int32>()

  /// Where the maps of this picture lie, in the tiles of the current one.
  static func survey(_ parts: [Horizon.Part], town: V2?) {
    maps = parts.filter { $0.map.ground != true }.map { Ground(id: $0.map.id, low: $0.offset - 0.5, high: $0.offset + V2(Float($0.map.width), Float($0.map.height)) - 0.5) }
    if let town { maps.append(Ground(id: Region.town, low: town - 0.5, high: town + 19.5)) }
  }
  /// The map whose plants come next, or none for a place that keeps the original's rule.
  static func turn(_ id: Int32?) { own = id.flatMap { id in maps.first { $0.id == id } }; others = id == nil ? [] : maps.filter { $0.id != id } }
  /// Whether a tree here stays out of the picture.
  static func hides(_ x: Float, _ z: Float, _ rows: ClosedRange<Float>, casting: Bool) -> Bool {
    if rows.contains(z) { return false }; guard open, let own else { return true }
    // Shadows out there fall on land that nobody walks on. Only the nearest matter.
    if casting, z < own.low.y - 5 || z > own.high.y + 5 { return true }
    return others.contains { x > $0.low.x - 0.4 && x < $0.high.x + 0.4 && z > $0.low.y - 0.4 && z < $0.high.y + 0.4 }
  }

  /// More trees for the land around a map. They are worked out once, beside the game, and appear when they are ready.
  static func wood(_ part: Horizon.Part, _ grove: Grove, _ device: MTLDevice) -> Grove? {
    let key = part.map.key; guard open, part.map.light != true, !part.map.indoor else { return nil }
    if let known = woods[key], known.source == ObjectIdentifier(grove) { return known.wood }
    guard asked.insert(key).inserted else { return nil }; let map = part.map, mesh = part.vertices
    DispatchQueue.global(qos: .utility).async {
      let spots = plant(map, mesh, grove.stand), wood = spots.isEmpty ? nil : Grove(grove, more: spots, device)
      DispatchQueue.main.async { asked.remove(key); if woods.count > 12 { woods = [:] }; woods[key] = (ObjectIdentifier(grove), wood) }
    }
    return nil
  }

  /// A number between 0 and 1 that is always the same for the same place.
  private static func chance(_ i: Int, _ j: Int, _ k: Int) -> Float { var h = UInt64(bitPattern: Int64(i &* 73_856_093 ^ j &* 19_349_663 ^ k &* 83_492_791)); h ^= h >> 31; h = h &* 0x9e37_79b9_7f4a_7c15; h ^= h >> 29; h = h &* 0xbf58_476d_1ce4_e5b9; h ^= h >> 32; return Float(h & 0xffff) / 65535 }

  /// Places for more trees: on green land outside the map, near trees that stand there, and not too close to any.
  static func plant(_ map: Region, _ mesh: MTLBuffer, _ trees: [(id: Int, at: V4)]) -> [(tree: Int, at: V4)] {
    guard trees.count > 8 else { return [] }; let from = V2(-26, -46), to = V2(Float(map.width) + 26, Float(map.height) + 22), size = to - from, w = Int(size.x * 2), h = Int(size.y * 2)
    var high = [Float](repeating: -99, count: w * h), green = [Bool](repeating: false, count: w * h); let raw = UnsafeRawPointer(mesh.contents()), length = min(mesh.length, map.bytes)
    for c in map.chunks where c.material == 1 && c.valid(length) && c.x + c.radius > from.x && c.x - c.radius < to.x && c.z + c.radius > from.y && c.z - c.radius < to.y {
      let index = (raw + c.start).assumingMemoryBound(to: UInt32.self), points = (c.start - c.vertex) / 20, k = c.scale / 768
      func corner(_ i: UInt32) -> (V3, V3) { let p = raw + c.vertex + 20 * Int(i), q = p.assumingMemoryBound(to: Int16.self), t = p.assumingMemoryBound(to: UInt8.self); return (V3((Float(q[0]) * k + c.x - from.x) * 2, Float(q[1]) * k + (c.y ?? 0), (Float(q[2]) * k + c.z - from.y) * 2), V3(Float(t[14]), Float(t[15]), Float(t[16]))) }
      for t in stride(from: 0, to: c.count - 2, by: 3) {
        guard index[t] < points, index[t + 1] < points, index[t + 2] < points else { continue }; let (a, ca) = corner(index[t]), (b, cb) = corner(index[t + 1]), (d, cd) = corner(index[t + 2])
        let l = max(0, Int(min(a.x, b.x, d.x).rounded(.up))), r = min(w - 1, Int(max(a.x, b.x, d.x).rounded(.down))), u = max(0, Int(min(a.z, b.z, d.z).rounded(.up))), v = min(h - 1, Int(max(a.z, b.z, d.z).rounded(.down))); if l > r || u > v { continue }
        let area = (b.x - a.x) * (d.z - a.z) - (d.x - a.x) * (b.z - a.z); if abs(area) < 1e-6 { continue }; let paint = (ca + cb + cd) / 3, grass = paint.y >= paint.x * 0.97 && paint.y > paint.z * 1.15
        for z in u...v { for x in l...r { let px = Float(x), pz = Float(z), m = ((px - a.x) * (d.z - a.z) - (d.x - a.x) * (pz - a.z)) / area, n = ((b.x - a.x) * (pz - a.z) - (px - a.x) * (b.z - a.z)) / area; if m < -0.01 || n < -0.01 || m + n > 1.01 { continue }
          let y = a.y * (1 - m - n) + b.y * m + d.y * n; if y > high[z * w + x] { high[z * w + x] = y; green[z * w + x] = grass } } }
      }
    }
    func ground(_ x: Float, _ z: Float) -> Int? { let i = Int(((x - from.x) * 2).rounded()), j = Int(((z - from.y) * 2).rounded()); guard i >= 0, j >= 0, i < w, j < h, high[j * w + i] > -50 else { return nil }; return j * w + i }
    // Trees by squares of eight tiles, so that looking for the nearest stays quick.
    func square(_ x: Float, _ z: Float) -> SIMD2<Int32> { SIMD2(Int32((x / 8).rounded(.down)), Int32((z / 8).rounded(.down))) }
    var near = [SIMD2<Int32>: [(id: Int, at: V4)]](); for t in trees { near[square(t.at.x, t.at.z), default: []].append(t) }; var out = [(tree: Int, at: V4)]()
    for j in 0..<Int(size.y / 2.1) { for i in 0..<Int(size.x / 2.4) where out.count < 900 {
      let x = from.x + 2.4 * (Float(i) + 0.5 * Float(j % 2)) + 0.9 * (chance(i, j, 1) - 0.5), z = from.y + 2.1 * Float(j) + 0.8 * (chance(i, j, 2) - 0.5)
      if x > -1.2, x < Float(map.width) + 0.2, z > -1.2, z < Float(map.height) + 0.2 { continue }; guard let g = ground(x, z), green[g] else { continue }
      var best: [(d: Float, id: Int, at: V4)] = [], tight = false; let s = square(x, z), grow = 0.85 + 0.3 * chance(i, j, 3)
      for dz in Int32(-1)...1 { for dx in Int32(-1)...1 { for t in near[s &+ SIMD2(dx, dz)] ?? [] { let d = simd_length(V2(t.at.x - x, t.at.z - z)); if d < 2.25 * t.at.w { tight = true }; best.append((d, t.id, t.at)) } } }
      if tight { continue }; best.sort { $0.d < $1.d }; guard let first = best.first, first.d < 8 else { continue }
      // One of the nearest few, for its kind and size. Trees stand a little above or below what the ground alone says.
      let like = best[min(best.count - 1, Int(chance(i, j, 4) * 4))]; if first.d < 1.15 * (first.at.w + like.at.w * grow) { continue }
      var lift: Float = 0, sum: Float = 0; for b in best.prefix(3) { guard let q = ground(b.at.x, b.at.z) else { continue }; let k = 1 / (b.d * b.d + 0.1); lift += (b.at.y - high[q]) * k; sum += k }
      let at = V4(x, high[g] + (sum > 0 ? simd_clamp(lift / sum, -0.6, 2.5) : 0), z, like.at.w * grow); out.append((like.id, at)); near[s, default: []].append((like.id, at))
    } }
    return out
  }
}

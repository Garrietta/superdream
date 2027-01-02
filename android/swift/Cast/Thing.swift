// Things: the balls that are thrown, the ones that lie on the ground, berries, rocks. They don't bend, so what matters is
// where up and front are, how large the game's own thing is, and for a ball that it can open.
import Foundation
import simd

public struct Thing {
  /// Corners that belong to the lid of a ball carry this mark, which the game's shader turns about the hinge.
  static let lid: UInt8 = 9
  public private(set) var figure: Figure
  private(set) var lids = [Bool]()      // For each part
  public private(set) var note = ""

  /// Anything that only has to stand or hang where the game's own thing does. `lo` and `hi` are that thing's corners.
  public init(_ f: Figure, lo: V3, hi: V3) throws {
    figure = f; let (a, b) = try Self.bounds(f), size = simd_max(b - a, V3(repeating: 1e-6)), room = hi - lo
    let k = min(room.y / size.y, 1.35 * max(room.x, room.z) / max(size.x, size.z)), from = (a + b) / 2, to = (lo + hi) / 2
    // Things on the ground stay on it, and things on a branch keep hanging from it.
    let rise = abs(hi.y) < 0.02 ? hi.y - size.y * k / 2 : lo.y + size.y * k / 2
    figure.each { ($0 - from) * k + V3(to.x, rise, to.z) }; figure.smooth(); face(); lids = figure.parts.map { _ in false }; note = "Fitted to the size of the game’s own"; miss(f)
  }

  /// A ball about its middle, with the button to the front, in two halves.
  public init(ball f: Figure, radius: Float) throws {
    figure = f; let (a, b) = try Self.bounds(f), size = b - a, wide = [size.x, size.y, size.z].sorted()
    guard wide[0] > 0 else { throw Trouble("This model is flat.") }; guard wide[2] < wide[0] * 1.5 else { throw Trouble("This doesn’t look like a closed ball. Its sides are \(Int((wide[2] / wide[0] * 100).rounded())) % as long as it is thick.") }
    let middle = (a + b) / 2, r = wide[1] / 2; figure.each { ($0 - middle) / r }; figure.smooth(); face()
    let m = Self.upright(figure); figure.turn(m); split(); figure.each { $0 * radius }; note = "Opens at the middle"; miss(f)
  }
  /// Some files name the corners of their faces the other way round, which turns the whole surface inwards. Light would then
  /// fall on the wrong side. A thing whose surface mostly looks at its own middle is turned about.
  private mutating func face() {
    guard let (a, b) = try? Self.bounds(figure) else { return }; let middle = (a + b) / 2; var sum: Float = 0, all: Float = 0
    for p in figure.parts { for i in stride(from: 0, to: p.triangles.count - 2, by: 3) {
      let c = (0..<3).map { p.corners[Int(p.triangles[i + $0])] }, area = simd_length(simd_cross(c[1].p - c[0].p, c[2].p - c[0].p)), m = (c[0].p + c[1].p + c[2].p) / 3 - middle, d = simd_length(m); if d < 1e-5 { continue }
      sum += area * simd_dot(m / d, (c[0].n + c[1].n + c[2].n) / 3); all += area
    } }
    guard sum < -0.15 * all else { return }; for k in figure.parts.indices { for i in figure.parts[k].corners.indices { figure.parts[k].corners[i].n = -figure.parts[k].corners[i].n } }
  }
  private mutating func miss(_ f: Figure) { if f.missing > 0 { note += f.textures.isEmpty ? ". Its pictures weren’t found, so it has no colours" : ". Some of its pictures weren’t found" } }

  static func bounds(_ f: Figure) throws -> (V3, V3) {
    var lo = V3(repeating: .infinity), hi = -lo; for p in f.parts { for c in p.corners { lo = simd_min(lo, c.p); hi = simd_max(hi, c.p) } }
    guard lo.x.isFinite, simd_length(hi - lo) > 1e-6 else { throw Trouble("The file holds no surface that could be shown.") }
    guard f.corners < 90_000 else { throw Trouble("This model has \(f.corners) points. Reverie takes up to 90,000.") }; return (lo, hi)
  }

  /// Balls have a white half below and a white button in front, in a dark band. Whatever way the file holds the ball, those
  /// two tell how it should stand. An all-white ball keeps the way it came.
  private static func upright(_ f: Figure) -> simd_float3x3 {
    struct Patch { var at: V3, white: Float, area: Float }
    var all = [Patch](); for p in f.parts { let map = f.textures.indices.contains(p.texture) ? f.textures[p.texture] : nil
      for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let c = (0..<3).map { p.corners[Int(p.triangles[i + $0])] }, m = (c[0].p + c[1].p + c[2].p) / 3; if simd_length(m) < 0.8 { continue }
        let t = c[0].color, paint = (map?.color((c[0].uv + c[1].uv + c[2].uv) / 3) ?? V3(repeating: 1)) * V3(t.x.squareRoot(), t.y.squareRoot(), t.z.squareRoot()); all.append(.init(at: simd_normalize(m), white: paint.min(), area: simd_length(simd_cross(c[1].p - c[0].p, c[2].p - c[0].p)) / 2)) } }
    let total = all.reduce(0) { $0 + $1.area }; if total <= 0 { return matrix_identity_float3x3 }
    let mean = all.reduce(0) { $0 + $1.white * $1.area } / total
    func near(_ v: V3, _ axes: [V3]) -> V3 { let n = simd_normalize(v), best = axes.max { simd_dot($0, n) < simd_dot($1, n) }!; return simd_dot(best, n) > 0.965 ? best : n }
    let six = [V3(1, 0, 0), V3(-1, 0, 0), V3(0, 1, 0), V3(0, -1, 0), V3(0, 0, 1), V3(0, 0, -1)]
    let pull = all.reduce(V3.zero) { $0 - $1.at * (($1.white - mean) * $1.area) } / total, up = simd_length(pull) > 0.02 ? near(pull, six) : V3(0, 1, 0)
    // The button is the one place on the band that differs from the rest of it.
    let band = all.filter { abs(simd_dot($0.at, up)) < 0.16 }, ground = band.reduce(0) { $0 + $1.area }, tone = ground > 0 ? band.reduce(0) { $0 + $1.white * $1.area } / ground : 0
    var front = band.reduce(V3.zero) { $0 + $1.at * (($1.white - tone) * $1.area) } / max(ground, 1e-9); front -= up * simd_dot(front, up)
    if simd_length(front) < 0.02 { front = all.filter { abs(simd_dot($0.at, up)) < 0.35 }.reduce(V3.zero) { $0 + $1.at } / Float(max(1, all.count)); front -= up * simd_dot(front, up) }
    if simd_length(front) < 0.004 { front = abs(up.z) < 0.9 ? V3(0, 0, 1) : V3(0, 1, 0); front -= up * simd_dot(front, up) }
    var z = near(front, six.filter { abs(simd_dot($0, up)) < 0.1 } + [simd_normalize(front)]); z = simd_normalize(z - up * simd_dot(z, up)); return simd_float3x3(simd_cross(up, z), up, z).transpose
  }

  /// Cuts the ball at the middle and closes both halves, so that an open ball isn't hollow.
  private mutating func split() {
    var out = [Figure.Part](), marks = [Bool](), rim: Float = 0
    for p in figure.parts { for upper in [false, true] {
      let s: Float = upper ? 1 : -1; var q = Figure.Part(corners: [], triangles: [], texture: p.texture), seen = [UInt32: UInt32]()
      func old(_ i: UInt32) -> UInt32 { seen[i] ?? { q.corners.append(p.corners[Int(i)]); seen[i] = UInt32(q.corners.count - 1); return UInt32(q.corners.count - 1) }() }
      func cut(_ i: UInt32, _ j: UInt32) -> UInt32 { let a = p.corners[Int(i)], b = p.corners[Int(j)], t = a.p.y / (a.p.y - b.p.y); var c = a; c.p = a.p + (b.p - a.p) * t; c.p.y = 0; c.n = a.n + (b.n - a.n) * t; c.uv = a.uv + (b.uv - a.uv) * t; c.color = a.color + (b.color - a.color) * t
        rim = max(rim, (c.p.x * c.p.x + c.p.z * c.p.z).squareRoot()); q.corners.append(c); return UInt32(q.corners.count - 1) }
      for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let t = Array(p.triangles[i..<i + 3]), y = t.map { p.corners[Int($0)].p.y * s }
        // A triangle that lies in the cut itself goes with the lower half.
        if y.allSatisfy({ $0 <= 1e-6 }) && !(y.allSatisfy { abs($0) <= 1e-6 } && !upper) { continue }
        if y.allSatisfy({ $0 >= -1e-6 }) { q.triangles += t.map(old); continue }
        var ring = [UInt32](); for k in 0..<3 { let (a, b) = (k, (k + 1) % 3); if y[a] >= 0 { ring.append(old(t[a])) }; if (y[a] > 0 && y[b] < 0) || (y[a] < 0 && y[b] > 0) { ring.append(cut(t[a], t[b])) } }
        for k in 2..<max(2, ring.count) { q.triangles += [ring[0], ring[k - 1], ring[k]] } }
      if q.triangles.isEmpty { continue }; out.append(q); marks.append(upper)
    } }
    let r = rim > 0.5 ? rim * 0.985 : 0.97
    for upper in [false, true] {   // The inside: a pale ring around a dark bowl
      let n = V3(0, upper ? -1 : 1, 0), y: Float = upper ? 0.004 : -0.004; var q = Figure.Part(corners: [], triangles: [], texture: -1); let steps = 40
      func at(_ d: Float, _ k: Int, _ tone: Float, _ deep: Float) { let a = Float(k) / Float(steps) * 2 * .pi; q.corners.append(.init(p: V3(cos(a) * d, y + deep * (upper ? 1 : -1), sin(a) * d), n: n, uv: .zero, color: V3(repeating: tone), bones: .zero, weights: V4(1, 0, 0, 0))) }
      for (d, tone, deep) in [(r, Float(0.42), Float(0)), (r * 0.86, 0.42, 0), (r * 0.86, 0.10, 0), (r * 0.5, 0.06, 0.30), (0, 0.04, 0.36)] { for k in 0...steps { at(d, k, tone, deep) } }
      for ring in [0, 2, 3] { for k in 0..<steps { let a = UInt32(ring * (steps + 1) + k), b = a + UInt32(steps + 1); q.triangles += upper ? [a, a + 1, b, a + 1, b + 1, b] : [a, b, a + 1, a + 1, b, b + 1] } }
      out.append(q); marks.append(upper)
    }
    figure.parts = out; lids = marks
  }

  /// Writes a folder as the game expects it. `frame` holds the sides that the game uses to skip what is out of sight.
  func write(to folder: URL, name: String, actor: Int, material: Int, frame: [String: Any], pictures: URL? = nil) throws {
    let fm = FileManager.default; try fm.createDirectory(at: folder, withIntermediateDirectories: true); var data = Data(), chunks = [[String: Any]]()
    for (k, p) in figure.parts.enumerated() { var c = frame; c["actor"] = actor; c["material"] = material; c["tex"] = p.texture + 1; c["poses"] = 1; c["stride"] = p.corners.count * 20; c["vertex"] = data.count; c["count"] = p.triangles.count; var block = [UInt8](); block.reserveCapacity(p.corners.count * 20)
      for q in p.corners { q.pack(q.p, q.n, mark: lids[k] ? Self.lid : 0, into: &block) }; data.append(contentsOf: block); chunks.append(c) }
    for (i, p) in figure.parts.enumerated() { chunks[i]["start"] = data.count; p.triangles.withUnsafeBytes { data.append(contentsOf: $0) } }
    try data.write(to: folder.appendingPathComponent("scene.bin")); try figure.store(in: folder, pictures: pictures)
    try JSONSerialization.data(withJSONObject: ["name": name, "graphics": 0, "bytes": data.count, "textures": figure.textures.count + 1, "chunks": chunks] as [String: Any], options: .sortedKeys).write(to: folder.appendingPathComponent("scene.json"))
  }

  public func portrait(width w: Int = 144, height h: Int = 192, open: Float = 0) -> Picture {
    var p = [V3](), n = [V3](), lo = V3(repeating: .infinity), hi = -lo; for c in figure.parts.flatMap(\.corners) { lo = simd_min(lo, c.p); hi = simd_max(hi, c.p) }; let r = (hi.y - lo.y) / 2, mid = (lo + hi) / 2, back = V3(0, 0, -r * 0.965), m = axis(-1.42 * open, V3(1, 0, 0))
    for (k, q) in figure.parts.enumerated() { for c in q.corners { if open > 0, lids[k] { p.append(m * (c.p - back) + back); n.append(m * c.n) } else { p.append(c.p); n.append(c.n) } } }
    return figure.draw(p, n, width: w, height: h, scale: Float(min(w, h)) * 0.84 / max(simd_length(hi - lo) * 0.72, hi.y - lo.y), turn: 0.45, down: 0.3, center: mid, at: V2(0.5, 0.52))
  }
}

extension Figure {
  mutating func each(_ f: (V3) -> V3) { for k in parts.indices { for i in parts[k].corners.indices { parts[k].corners[i].p = f(parts[k].corners[i].p) } } }
}

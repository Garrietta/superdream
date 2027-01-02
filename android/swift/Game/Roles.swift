// The player's models bring bones of their own. The game's hand-made animations are written for other skeletons, but the
// motion of its stand-ins only asks what a bone is: a head, an arm, a tail. Here the bones of a model get those roles, its
// arms come down from the T, and a model without bones gets a few simple ones.
#if canImport(ModelImport)
  import ModelImport
#endif
import Foundation
import simd

nonisolated enum ReverieRoles {
  typealias V = SIMD3<Float>
  /// The name of the first bone, which says that the others are named by role.
  static let mark = "Roles"
  /// National numbers of those whose arms are wings. They stay spread and beat.
  private static let winged: Set<Int> = [16, 17, 18, 21, 22, 41, 42, 83, 142, 144, 145, 146, 163, 164, 169, 177, 178, 198, 226, 227, 249, 250, 276, 277, 278, 279, 333, 334]

  static func marked(_ rig: [[String: Any]]) -> Bool { rig.first?["name"] as? String == mark }

  // MARK: Names
  enum Role { case spine, neck, head, jaw, tail, ear, crest, arm, fore, hand, thigh, shin, foot, wing }
  /// What a bone is, from names such as "014 LForeArm", "pm0001_00_Tail2_49", "left_leg_0" or "PG_Neck".
  static func role(_ raw: String) -> Role? {
    var s = Substring(raw)
    if let i = s.firstIndex(where: { !$0.isNumber }), i != s.startIndex, " _.".contains(s[i]) { s = s[s.index(after: i)...] }
    if s.lowercased().hasPrefix("pm"), let i = s.dropFirst(2).firstIndex(where: \.isLetter) { s = s[i...] }
    for p in ["PG_", "BN_", "bone_", "Bone_", "b_"] where s.hasPrefix(p) { s = s.dropFirst(p.count) }
    while let i = s.lastIndex(of: "_"), i != s.startIndex, s[s.index(after: i)...].allSatisfy(\.isNumber) { s = s[..<i] }
    if s.hasPrefix("End") || s.lowercased().hasSuffix("_end") || s.hasPrefix("Eff") || s.hasPrefix("PT_") { return nil }
    let low = s.lowercased()
    if low.contains("camera") || low.contains("light") || low.contains("mesh") || low.contains("skin") || low.contains("lid") { return nil }
    var sided = false
    for p in ["left", "right"] where low.hasPrefix(p) { s = s.dropFirst(p.count); sided = true }
    if !sided, let f = s.first, f == "L" || f == "R", let n = s.dropFirst().first, n == "_" || n.isUppercase { s = s.dropFirst(); sided = true }
    let key = s.lowercased().filter(\.isLetter)
    if key.hasPrefix("spine") || ["chest", "ribs", "torso", "upperbody"].contains(key) { return .spine }
    if key.hasPrefix("neck") { return .neck }
    if key == "head" || key.count == 5 && key.hasPrefix("head") { return .head }
    if !sided, key.hasPrefix("jaw") || key == "lowerjaw" || key == "lowerbeak" || key == "mouth" { return .jaw }
    if key.hasPrefix("tail") { return .tail }
    if key.hasPrefix("ear") { return .ear }
    if key.hasPrefix("feeler") || key.hasPrefix("hair") { return .crest }
    if key.hasPrefix("wing") { return .wing }
    switch key {
    case "arm", "upperarm": return .arm
    case "forearm", "lowerarm", "elbow": return .fore
    case "hand": return .hand
    case "thigh", "upperleg": return .thigh
    case "leg", "calf", "shin", "knee", "lowerleg": return .shin
    case "foot": return .foot
    default: return nil
    }
  }

  // MARK: Fitting
  private struct Bone { var name: String, parent: Int, point: V }
  private typealias Vertex = GLB.Vertex

  /// Leaves the model with bones that the shared motion understands, or with none.
  static func fit(_ model: inout PersonalGLB.Model, _ entry: [String: Any]) {
    let national = entry["national"] as? Int ?? 0; if ReverieTailor.fit(&model.mesh, entry) { return }
    let size = model.mesh.parts.reduce(0) { $0 + $1.vertices.count * 28 + $1.indices.count * 4 }, count = model.mesh.parts.reduce(0) { $0 + $1.vertices.count }
    guard size < 8 << 20, count > 0 else { model.mesh.joints.removeAll(); return }
    if !adopt(&model.mesh, national: national), !invent(&model.mesh, national: national) { model.mesh.joints.removeAll() }
  }

  private static func measure(_ m: inout GLB.Mesh) {
    m.low = V(repeating: .infinity); m.high = -m.low
    for p in m.parts { for v in p.vertices { m.low = simd_min(m.low, v.point); m.high = simd_max(m.high, v.point) } }
  }

  /// Keeps the bones with a role. All others only ever followed one of these, so their vertices go to the next one up.
  private static func adopt(_ mesh: inout GLB.Mesh, national: Int) -> Bool {
    let old = mesh.joints; guard !old.isEmpty, mesh.parts.contains(where: \.skinned) else { return false }
    let low = mesh.low, tall = mesh.high.y - mesh.low.y; guard tall > 0 else { return false }
    // Some files keep bones in places that have nothing to do with the shape. Nothing can turn around those.
    let room = (mesh.high - mesh.low) * 0.35, astray = old.map { any($0.point .< mesh.low - room) || any($0.point .> mesh.high + room) || !($0.point.x + $0.point.y + $0.point.z).isFinite }
    var roles = old.indices.map { astray[$0] ? nil : role(old[$0].name) }
    guard roles.indices.filter({ astray[$0] && role(old[$0].name) != nil }).count * 4 < old.count else { return false }
    func up(_ i: Int, _ test: (Int) -> Bool) -> Int? { var j = old[i].parent; while j >= 0 { if test(j) { return j }; j = old[j].parent }; return nil }
    // Where a set calls every link of a limb the same, the place in the chain tells them apart.
    for i in old.indices {
      if roles[i] == .shin, up(i, { roles[$0] == .thigh || roles[$0] == .shin }) == nil { roles[i] = .thigh }
      if roles[i] == .arm, let a = up(i, { roles[$0] == .arm || roles[$0] == .fore }) { roles[i] = roles[a] == .arm ? .fore : .hand }
    }
    var below = [Set<Role>](repeating: [], count: old.count)
    for i in old.indices.reversed() { if let r = roles[i] { below[i].insert(r) }; if old[i].parent >= 0 { below[old[i].parent].formUnion(below[i]) } }
    // Weight of each bone. Bones that move nothing need no role.
    var mass = [Int](repeating: 0, count: old.count)
    for p in mesh.parts where p.skinned { for v in p.vertices { for k in 0..<4 { mass[Int(v.skin[k])] += Int(v.skin[k + 4]) } } }
    for i in old.indices.reversed() where old[i].parent >= 0 { mass[old[i].parent] += mass[i] }

    var names = [Int: String](), taken = Set<String>([mark])
    func name(_ i: Int, _ base: String) { var n = base, k = 2; while !taken.insert(n).inserted { n = base + String(k); k += 1 }; names[i] = n }
    func side(_ i: Int) -> String { old[i].point.x < 0 ? "R" : "L" }
    /// The first bone below this one that has a role, on the way down a limb.
    func down(_ i: Int, _ r: Role) -> Int? { old.indices.first { $0 > i && roles[$0] == r && up($0, { $0 == i }) != nil && mass[$0] > 0 } }
    let feet = old.indices.filter { roles[$0] == .foot && old[$0].point.y < low.y + 0.3 * tall }, footZ = feet.isEmpty ? nil : feet.map { old[$0].point.z }.reduce(0, +) / Float(feet.count)
    var crests = 0, arms = [(Int, Int?, Int?)]()
    for i in old.indices {
      guard let r = roles[i], mass[i] > 0 else { continue }
      let first = up(i, { roles[$0] == r }) == nil
      switch r {
      case .spine:   // The lowest that does not carry the legs along.
        if !below[i].contains(.thigh), !below[i].contains(.foot), up(i, { names[$0]?.hasPrefix("Spine") == true }) == nil { name(i, "Spine1") }
      case .neck: if first { name(i, "Neck") }
      case .head: if first { name(i, "Head") }
      case .jaw: if first { name(i, "Jaw") }
      case .ear: if first { name(i, side(i) + "Ear1") }
      case .wing: if first { name(i, side(i) + "Wing1") }
      case .tail:   // At most four links move, spread over the length.
        var depth = 0, j = i; while let a = up(j, { roles[$0] == .tail }) { depth += 1; j = a }
        var length = 1, k = i; while let b = down(k, .tail) { length += 1; k = b }
        let all = depth + length, step = max(1, Int((Float(all) / 4).rounded(.up)))
        if depth % step == 0 { name(i, "Tail" + String(depth / step + 1) + (taken.contains("Tail" + String(depth / step + 1)) ? "n" + String(i) : "")) }
      case .crest: if first, crests < 14 { crests += 1; name(i, side(i) + "Crest1") }
      case .arm: arms.append((i, down(i, .fore), down(i, .hand)))
      case .thigh: if first { name(i, side(i) + "Thigh") }
      case .shin: if first { name(i, side(i) + "Knee") }
      case .foot: if first { name(i, side(i) + "Foot") }
      case .fore, .hand: break
      }
    }
    var lower = [(Int, Int?, Int?)]()
    for (a, f, h) in arms where names[a] == nil {
      let tip = old[h ?? f ?? a].point, s = side(a)
      if let footZ, tip.y < low.y + 0.24 * tall, tip.z > footZ + 0.12 * tall {   // Front legs
        name(a, s + "ForeThigh"); if let f { name(f, s + "ForeKnee") }; if let h { name(h, s + "ForeFoot") }
      } else if winged.contains(national) { name(a, s + "Wing1") }
      else { name(a, s + "Arm"); if let f { name(f, s + "Elbow") }; if let h { name(h, s + "Hand") }; lower.append((a, f, h)) }
    }
    guard names.count >= 2 else { return false }
    // Far more than any model has. The finest ones go first.
    var kept = old.indices.filter { names[$0] != nil }; while kept.count > 63 { let least = kept.min { mass[$0] < mass[$1] }!; kept.removeAll { $0 == least }; names[least] = nil }

    var to = [Int](repeating: 0, count: old.count), bones = [Bone(name: mark, parent: -1, point: V((mesh.low.x + mesh.high.x) / 2, low.y, (mesh.low.z + mesh.high.z) / 2))]
    for i in old.indices {
      let above = old[i].parent < 0 ? 0 : to[old[i].parent]
      if let n = names[i] { to[i] = bones.count; bones.append(Bone(name: n, parent: above, point: old[i].point)) } else { to[i] = above }
    }
    var parts = mesh.parts.map { p -> [Vertex] in
      guard p.skinned else { return p.vertices }
      return p.vertices.map { var v = $0; for k in 0..<4 { v.skin[k] = UInt8(to[Int(v.skin[k])]) }; return v }
    }
    attach(&parts, mesh.parts.map(\.skinned))
    relax(&parts, &bones, lower.filter { names[$0.0] != nil }.map { (to[$0.0], $0.1.flatMap { names[$0] == nil ? nil : to[$0] }, $0.2.flatMap { names[$0] == nil ? nil : to[$0] }) }, tall: tall)
    finish(&mesh, parts, bones); return true
  }

  /// Loose pieces, such as eyes, go with the nearest skin.
  static func attach(_ parts: inout [[GLB.Vertex]], _ skinned: [Bool]) {
    let skin = parts.indices.filter { skinned[$0] }.flatMap { parts[$0] }, near = stride(from: 0, to: skin.count, by: max(1, skin.count / 1500)).map { skin[$0] }
    for i in parts.indices where !skinned[i] && !near.isEmpty {
      let box = parts[i].reduce((V(repeating: .infinity), V(repeating: -.infinity))) { (simd_min($0.0, $1.point), simd_max($0.1, $1.point)) }, middle = (box.0 + box.1) / 2
      let row = near.min { simd_distance_squared($0.point, middle) < simd_distance_squared($1.point, middle) }!.skin
      for k in parts[i].indices { parts[i][k].skin = row }
    }
  }

  private static func finish(_ mesh: inout GLB.Mesh, _ parts: [[Vertex]], _ bones: [Bone]) {
    mesh.parts = zip(mesh.parts, parts).map { GLB.Part(vertices: $1, indices: $0.indices, skinned: true, texture: $0.texture) }
    mesh.joints = bones.map { GLB.Joint(name: $0.name, parent: $0.parent, point: $0.point) }; measure(&mesh)
  }

  // MARK: Arms
  /// Lowers arms that stick out to the sides until they would touch the body, and bends the elbows a little.
  private static func relax(_ parts: inout [[Vertex]], _ bones: inout [Bone], _ arms: [(Int, Int?, Int?)], tall: Float) {
    guard !arms.isEmpty else { return }
    var limb = [Bool](repeating: false, count: bones.count)
    for (a, _, _) in arms { limb[a] = true }
    for i in bones.indices where bones[i].parent >= 0 && limb[bones[i].parent] { limb[i] = true }
    for i in bones.indices where ["Tail", "Wing", "Crest"].contains(where: { bones[i].name.contains($0) }) { limb[i] = true }
    func main(_ v: Vertex) -> Int { var b = 0; for k in 1..<4 where v.skin[k + 4] > v.skin[b + 4] { b = k }; return Int(v.skin[b]) }
    // How wide the body is at each height, left and right.
    let floor = bones[0].point.y, bins = 32; var wide = [[Float]](repeating: [Float](repeating: -.infinity, count: bins), count: 2)
    func bin(_ y: Float) -> Int { min(bins - 1, max(0, Int((y - floor) / tall * Float(bins)))) }
    for p in parts { for v in p where !limb[main(v)] { let b = bin(v.point.y); wide[0][b] = max(wide[0][b], v.point.x); wide[1][b] = max(wide[1][b], -v.point.x) } }
    var turns = [Int: simd_quatf]()
    for (a, f, h) in arms {
      let root = bones[a].point; var tip = bones[h ?? f ?? a].point
      if h == nil { for p in parts { for v in p where main(v) == f ?? a && simd_distance(v.point, root) > simd_distance(tip, root) { tip = v.point } } }
      let d = tip - root, long = simd_length(d), s: Float = root.x < 0 ? -1 : 1
      guard long > 0.06 * tall, d.x * s > 0.5 * long else { continue }
      let rise = asin(max(-1, min(1, d.y / long))); guard rise > -0.75 else { continue }
      var thick: Float = 0, seen: Float = 0
      for p in parts { for v in p where main(v) == f ?? a { let w = v.point - root; thick += simd_length(w - d * (simd_dot(w, d) / (long * long))); seen += 1 } }
      thick = seen > 0 ? thick / seen : 0
      var angle: Float = -1.15
      while angle < rise {
        let clear = [0.45, 0.7, 0.95].allSatisfy { (t: Float) -> Bool in
          let x = s * root.x + cos(angle) * long * t, y = root.y + sin(angle) * long * t
          return y > floor + 0.02 * tall && x > wide[s < 0 ? 1 : 0][bin(y)] + 0.35 * thick
        }
        if clear { break }; angle += 0.08
      }
      guard angle < rise - 0.12 else { continue }
      turns[a] = simd_quatf(angle: s * (angle - rise), axis: V(0, 0, 1))
      if let f { turns[f] = simd_quatf(angle: -s * 0.32, axis: V(0, 1, 0)) }
    }
    guard !turns.isEmpty else { return }
    var pose = [simd_float4x4](); pose.reserveCapacity(bones.count)
    for (i, b) in bones.enumerated() {
      let q = turns[i] ?? simd_quatf(ix: 0, iy: 0, iz: 0, r: 1); var m = simd_float4x4(q); m.columns.3 = SIMD4(b.point - q.act(b.point), 1)
      pose.append(b.parent < 0 ? m : pose[b.parent] * m)
    }
    for i in bones.indices { let p = pose[i] * SIMD4(bones[i].point, 1); bones[i].point = V(p.x, p.y, p.z) }
    for i in parts.indices { for k in parts[i].indices {
      let v = parts[i][k]; var p = SIMD4<Float>.zero, n = SIMD4<Float>.zero
      for j in 0..<4 where v.skin[j + 4] > 0 { let w = Float(v.skin[j + 4]) / 255, m = pose[Int(v.skin[j])]; p += m * SIMD4(v.point, 1) * w; n += m * SIMD4(v.normal, 0) * w }
      parts[i][k].point = V(p.x, p.y, p.z); let l = simd_length(n); if l > 0 { parts[i][k].normal = V(n.x, n.y, n.z) / l }
    } }
  }

  // MARK: Models without bones
  /// A few soft bones from the shape alone: a body that breathes, a head end that looks around, and arms if they stick out.
  private static func invent(_ mesh: inout GLB.Mesh, national: Int) -> Bool {
    let low = mesh.low, size = mesh.high - mesh.low, c = (mesh.low + mesh.high) / 2; guard size.min() > 0 else { return false }
    func ramp(_ x: Float, _ a: Float, _ b: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
    let long = size.z > 1.15 * size.y
    var bones = [Bone(name: mark, parent: -1, point: V(c.x, low.y, c.z)), Bone(name: "Spine1", parent: 0, point: V(c.x, low.y + (long ? 0.35 : 0.28) * size.y, c.z - (long ? 0.1 * size.z : 0))),
      Bone(name: "Head", parent: 1, point: long ? V(c.x, low.y + 0.5 * size.y, c.z + 0.16 * size.z) : V(c.x, low.y + 0.62 * size.y, c.z))]
    // Arms: from some distance to the side on, the shape is thin.
    let bins = 40; var limbs = [(Float, Float, Float, Float, Float, Int)]()   // side, where it starts, its length, its lowest and highest point, its bone
    for s in [Float(1), -1] {
      var lo = [Float](repeating: .infinity, count: bins), hi = [Float](repeating: -.infinity, count: bins), z = [Float](repeating: 0, count: bins), n = [Float](repeating: 0, count: bins), far: Float = 0
      for p in mesh.parts { for v in p.vertices { let x = (v.point.x - c.x) * s; if x < 0 { continue }; far = max(far, x); let b = min(bins - 1, Int(x / (size.x / 2) * Float(bins))); lo[b] = min(lo[b], v.point.y); hi[b] = max(hi[b], v.point.y); z[b] += v.point.z; n[b] += 1 } }
      var b = bins; while b > 0, hi[b - 1] - lo[b - 1] < 0.36 * size.y { b -= 1 }   // An empty stretch counts as thin.
      let start = Float(b) / Float(bins) * size.x / 2; let used = (b..<bins).filter { n[$0] > 0 }; guard b > 0, far - start > 0.2 * size.y, let first = used.first else { continue }
      let bottom = used.map { lo[$0] }.min()!, top = used.map { hi[$0] }.max()!, y = (lo[first] + hi[first]) / 2
      guard y > low.y + 0.28 * size.y, y < low.y + 0.92 * size.y, top - bottom < 0.55 * size.y else { continue }
      limbs.append((s, start, far - start, bottom, top, 0)); bones.append(Bone(name: "", parent: 1, point: V(c.x + s * start, y, z[first] / n[first])))
    }
    if limbs.count == 2, abs(limbs[0].2 - limbs[1].2) < 0.3 * max(limbs[0].2, limbs[1].2) {
      for k in 0..<2 { limbs[k].5 = 3 + k; bones[3 + k].name = (limbs[k].0 > 0 ? "L" : "R") + (winged.contains(national) ? "Wing1" : "Arm") }
    } else { limbs = []; bones.removeLast(bones.count - 3) }
    var parts = mesh.parts.map(\.vertices)
    for i in parts.indices { for k in parts[i].indices {
      let p = parts[i][k].point, h = (p.y - low.y) / size.y; var w = [Float](repeating: 0, count: bones.count)
      let body = long ? ramp(h, 0.22, 0.6) : ramp(h, 0.1, 0.45), head = long ? ramp((p.z - c.z) / size.z, 0.1, 0.32) * ramp(h, 0.2, 0.45) : ramp(h, 0.52, 0.8)
      w[0] = 1 - body; w[1] = body * (1 - head); w[2] = body * head
      for l in limbs { let x = (p.x - c.x) * l.0, a = ramp(x, l.1 - 0.02 * size.x, l.1 + 0.05 * size.x) * (p.y > l.3 - 0.04 * size.y && p.y < l.4 + 0.04 * size.y ? 1 : 0); if a > 0 { for j in 0..<3 { w[j] *= 1 - a }; w[l.5] = a } }
      let best = w.indices.sorted { w[$0] > w[$1] }.prefix(4), sum = best.reduce(Float(0)) { $0 + w[$1] }; var skin = SIMD8<UInt8>(repeating: 0), left = 255
      for (j, b) in best.enumerated() { let q = j == best.count - 1 ? 0 : Int((w[b] / sum * 255).rounded()); skin[j] = UInt8(b); skin[j + 4] = UInt8(min(left, q)); left -= min(left, q) }
      skin[4] += UInt8(left); parts[i][k].skin = skin
    } }
    relax(&parts, &bones, limbs.filter { bones[$0.5].name.hasSuffix("Arm") }.map { ($0.5, nil, nil) }, tall: size.y)
    finish(&mesh, parts, bones); return true
  }
}

extension Array where Element == RescueJoint {
  /// Named by role, so the shared motion can play them.
  var sharesMotion: Bool { first?.name == ReverieRoles.mark }
}

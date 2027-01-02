// Stands a figure up in the game's way, and lets it walk and throw. The game doesn't bend people while it runs: each is a
// set of finished poses, one at rest and twelve that make up two steps. Here those are worked out once, when a model comes in.
import Foundation
import simd

private let same = matrix_identity_float3x3
/// The shortest turn from one direction to another.
private func aim(_ a: V3, _ b: V3) -> simd_float3x3 {
  let x = simd_normalize(a), y = simd_normalize(b), c = simd_dot(x, y); if c > 0.999999 { return same }
  if c < -0.9999 { let n = simd_normalize(simd_cross(x, abs(x.x) < 0.8 ? V3(1, 0, 0) : V3(0, 1, 0))); return axis(.pi, n) }
  let n = simd_cross(x, y); return axis(acos(simd_clamp(c, -1, 1)), simd_normalize(n))
}
private func tilt(_ a: Float) -> simd_float3x3 { axis(a, V3(1, 0, 0)) }   // Forward
private func yaw(_ a: Float) -> simd_float3x3 { axis(a, V3(0, 1, 0)) }     // To the figure's left
private func roll(_ a: Float) -> simd_float3x3 { axis(a, V3(0, 0, 1)) }

public struct Body {
  public private(set) var figure: Figure, height: Float = 1
  private var rest = Skeleton(), limbs = [SIMD4<UInt8>](), weights = [V4](), cloth = [Float]()
  private var legs: Float = 1, side: Float = 0.1, palm: Float = 0.1, sole: Float = 0.05, toe: Float = 0.1
  /// How it was understood, for the player.
  public private(set) var note = ""

  /// Turns the figure to face the game's way, puts its feet on the ground and gives it this height.
  public init(_ f: Figure, height: Float) throws {
    figure = f; self.height = height; guard figure.corners > 30 else { throw Trouble("The file holds no surface that could be shown.") }
    guard figure.corners < 90_000 else { throw Trouble("This model has \(figure.corners) points. Reverie takes people with up to 90,000.") }
    var place: [Int]?
    if let (s, p) = figure.read() {
      rest = s; place = p; let side = { (k: Int) in s.joints[Limb.left + k] - s.joints[Limb.right + k] }
      let up = s.joints[Limb.chest] - (s.joints[Limb.left + Limb.foot] + s.joints[Limb.right + Limb.foot]) / 2, left = side(Limb.thigh) + side(Limb.arm)
      func nearest(_ v: V3, not: V3 = .zero) -> V3 { let a = simd_abs(v) * (V3(repeating: 1) - simd_abs(not)); var o = V3.zero; let k = a.x >= a.y && a.x >= a.z ? 0 : a.y >= a.z ? 1 : 2; o[k] = v[k] < 0 ? -1 : 1; return o }
      let y = nearest(up); var x = nearest(left, not: y)
      // Toes tell the front. Some files call the left side what the viewer sees on the left.
      var z = simd_cross(x, y); let ahead = front(p, y); if abs(ahead[0]) + abs(ahead[1]) + abs(ahead[2]) > 0, simd_dot(ahead, z) < -0.25 { x = -x; z = -z; rest.swap(); place = p.map { $0 < Limb.left ? $0 : $0 < Limb.right ? $0 + 8 : $0 - 8 } }
      let m = simd_float3x3(x, y, z).transpose; figure.turn(m); rest.joints = rest.joints.map { m * $0 }
    }
    var lo = V3(repeating: .infinity), hi = -lo; for p in figure.parts { for c in p.corners { lo = simd_min(lo, c.p); hi = simd_max(hi, c.p) } }
    guard lo.x.isFinite, hi.y - lo.y > 1e-6 else { throw Trouble("The model has no height.") }
    let k = height / (hi.y - lo.y), mid = place == nil ? feet(lo, hi) : V3(rest.joints[Limb.hips].x, lo.y, (rest.joints[Limb.left + Limb.foot].z + rest.joints[Limb.right + Limb.foot].z) / 2)
    for i in figure.parts.indices { for j in figure.parts[i].corners.indices { figure.parts[i].corners[j].p = (figure.parts[i].corners[j].p - mid) * k } }
    rest.joints = rest.joints.map { ($0 - mid) * k }; figure.smooth()
    if let place { follow(place) } else { guess() }
    measure(); if f.missing > 0 { note += f.textures.isEmpty ? ". Its pictures weren’t found, so it has no colours" : ". Some of its pictures weren’t found" }
  }

  /// The middle between the feet. What someone carries on one side doesn't count.
  private func feet(_ lo: V3, _ hi: V3) -> V3 {
    var a = V2(repeating: .infinity), b = -a; for p in figure.parts { for c in p.corners where c.p.y < lo.y + 0.1 * (hi.y - lo.y) { a = simd_min(a, V2(c.p.x, c.p.z)); b = simd_max(b, V2(c.p.x, c.p.z)) } }
    return V3((a.x + b.x) / 2, lo.y, (a.y + b.y) / 2)
  }
  /// Which way the feet point, seen from above.
  private func front(_ place: [Int], _ up: V3) -> V3 {
    var sum = V3.zero; for s in [Limb.left, Limb.right] {
      if rest.toes { sum += rest.joints[s + Limb.toe] - rest.joints[s + Limb.foot]; continue }
      var c = V3.zero, n: Float = 0; for p in figure.parts { for v in p.corners { let b = Int(v.bones.x); if place.indices.contains(b), place[b] == s + Limb.foot || place[b] == s + Limb.toe { c += v.p; n += 1 } } }
      if n > 0 { sum += c / n - rest.joints[s + Limb.foot] }
    }
    sum -= up * simd_dot(sum, up); let l = simd_length(sum); return l > 1e-5 ? sum / l : .zero
  }

  private mutating func follow(_ place: [Int]) {
    // Loose bones that hang below the hips, such as those of a skirt, go half with the legs.
    let hip = rest.joints[Limb.left + Limb.thigh].y
    var hangs = [Bool](repeating: false, count: place.count); for (i, b) in figure.bones.enumerated() where place[i] == Limb.hips { if Names.split(b.name).words.contains(where: { ["skirt", "coat", "dress", "cloth", "apron"].contains($0) }) { hangs[i] = true } else if b.name.contains("スカート") || b.name.contains("コート") { hangs[i] = true } }
    for p in figure.parts { for c in p.corners {
      var l = SIMD4<UInt8>(repeating: 0), w = V4.zero, hang: Float = 0, sum: Float = 0
      for i in 0..<4 where c.weights[i] > 0 { let b = Int(c.bones[i]); l[i] = UInt8(place.indices.contains(b) ? place[b] : Limb.hips); w[i] = c.weights[i]; sum += w[i]; if hangs.indices.contains(b), hangs[b] { hang += w[i] } }
      if sum <= 0 { w = V4(1, 0, 0, 0); sum = 1 }; limbs.append(l); weights.append(w / sum); cloth.append(hang / sum * simd_clamp((hip - c.p.y) / (0.12 * height), 0, 1))
    } }
    note = "Walks with its own bones"
  }

  /// A figure without bones, or with names that say nothing. Its outline tells where the joints are.
  private mutating func guess() {
    let all = figure.parts.flatMap(\.corners).map(\.p), h = height; rest = Skeleton(); var j = rest.joints
    // No surface runs from one leg to the other, unless there is a robe or a skirt.
    let slices = 60; var across = [Bool](repeating: false, count: slices), crotch: Float = 0
    for p in figure.parts { for i in stride(from: 0, to: p.triangles.count - 2, by: 3) { let q = (0..<3).map { p.corners[Int(p.triangles[i + $0])].p }; if q.contains(where: { $0.x < -1e-4 * h }), q.contains(where: { $0.x > 1e-4 * h }) { let y = q.map { min(slices - 1, max(0, Int($0.y / h * Float(slices)))) }; for k in y.min()!...y.max()! { across[k] = true } } } }
    for k in 2..<34 { if across[k], across[k + 1] { break }; crotch = Float(k + 1) / Float(slices) * h }
    let robe = crotch < 0.2 * h; if robe { crotch = 0.44 * h }
    var far: Float = 0; for p in all where p.y > 0.35 * h { far = max(far, abs(p.x)) }
    let low = all.filter { $0.y < 0.25 * h && abs($0.x) > 0.01 * h }; let apart = simd_clamp(low.isEmpty ? 0.07 * h : low.reduce(0) { $0 + abs($1.x) } / Float(low.count), 0.03 * h, 0.14 * h), hip = crotch + 0.035 * h
    rest.arms = far > 0.25 * h; var shoulder = V3(0.1 * h, min(0.8 * h, hip + 0.33 * h), 0), tip = V3(0.14 * h, hip, 0)
    if rest.arms {
      // A line through the outer half of an arm leads to the shoulder.
      let arm = all.filter { abs($0.x) > far * 0.45 && $0.y > 0.3 * h }.map { V3(abs($0.x), $0.y, $0.z) }, n = Float(max(1, arm.count)), m = arm.reduce(V3.zero, +) / n
      var xx: Float = 1e-9, xy: Float = 0, xz: Float = 0; for p in arm { let d = p - m; xx += d.x * d.x; xy += d.x * d.y; xz += d.x * d.z }
      let at = { (x: Float) in V3(x, m.y + (x - m.x) * simd_clamp(xy / xx, -2.5, 0.3), m.z + (x - m.x) * simd_clamp(xz / xx, -0.4, 0.4)) }; shoulder = at(min(0.1 * h, far * 0.35)); tip = at(far)
    }
    let chest = V3(0, shoulder.y - 0.05 * h, shoulder.z); j[Limb.hips] = V3(0, hip, 0); j[Limb.chest] = chest; j[Limb.spine] = (j[Limb.hips] + chest) / 2; j[Limb.neck] = V3(0, shoulder.y + 0.03 * h, 0); j[Limb.head] = V3(0, shoulder.y + 0.06 * h, 0)
    for (s, x) in [(Limb.left, Float(1)), (Limb.right, Float(-1))] { let f = { (p: V3) in V3(p.x * x, p.y, p.z) }
      j[s] = f(V3(shoulder.x * 0.4, shoulder.y, shoulder.z)); j[s + Limb.arm] = f(shoulder); j[s + Limb.fore] = f(simd_mix(shoulder, tip, V3(repeating: 0.44))); j[s + Limb.hand] = f(simd_mix(shoulder, tip, V3(repeating: 0.82)))
      j[s + Limb.thigh] = f(V3(apart, hip, 0)); j[s + Limb.shin] = f(V3(apart, hip * 0.53, 0.01 * h)); j[s + Limb.foot] = f(V3(apart, 0.055 * h, -0.01 * h))
    }
    rest.joints = j; let arm = simd_normalize(tip - shoulder), long = simd_dot(tip - shoulder, arm), elbow = 0.44 * long, wrist = 0.82 * long
    func ramp(_ x: Float, _ a: Float, _ r: Float) -> Float { simd_clamp((x - a) / (2 * r) + 0.5, 0, 1) }
    for p in figure.parts { for c in p.corners { let q = V3(abs(c.p.x), c.p.y, c.p.z), s = c.p.x >= 0 ? Limb.left : Limb.right
      let u = simd_dot(q - shoulder, arm), off = simd_length(q - shoulder - arm * u)
      var l = SIMD4<UInt8>(repeating: 0), w = V4.zero; func set(_ a: Int, _ b: Int, _ t: Float) { l[0] = UInt8(a); l[1] = UInt8(b); w[0] = 1 - t; w[1] = t }
      if rest.arms, u > -0.02 * h, off < 0.11 * h, q.y > hip - 0.1 * h || u > elbow { if u < elbow * 0.5 { set(Limb.chest, s + Limb.arm, ramp(u, 0.015 * h, 0.03 * h)) } else if u < (elbow + wrist) / 2 { set(s + Limb.arm, s + Limb.fore, ramp(u, elbow, 0.03 * h)) } else { set(s + Limb.fore, s + Limb.hand, ramp(u, wrist, 0.02 * h)) } }
      else if c.p.y < hip + 0.03 * h { let y = c.p.y; if y > hip * 0.75 { set(Limb.hips, s + Limb.thigh, ramp(-y, -(hip - 0.02 * h), 0.04 * h)) } else if y > hip * 0.3 { set(s + Limb.thigh, s + Limb.shin, ramp(-y, -hip * 0.53, 0.035 * h)) } else { set(s + Limb.shin, s + Limb.foot, ramp(-y, -0.06 * h, 0.015 * h)) } }
      else if c.p.y < chest.y { let t = simd_clamp((c.p.y - hip) / max(1e-4, chest.y - hip), 0, 1) * 2; t < 1 ? set(Limb.hips, Limb.spine, t) : set(Limb.spine, Limb.chest, t - 1) }
      else { set(Limb.chest, Limb.head, ramp(c.p.y, shoulder.y + 0.045 * h, 0.025 * h)) }
      limbs.append(l); weights.append(w); cloth.append(robe && c.p.y < hip ? 1 : 0)
    } }
    note = rest.arms ? "Has no bones the app knows. Joints are estimated from its shape" : "Has no bones the app knows and its arms aren’t spread, so only the legs move"
  }

  private mutating func measure() {
    let j = rest.joints, L = Limb.left
    legs = simd_distance(j[L + Limb.thigh], j[L + Limb.shin]) + simd_distance(j[L + Limb.shin], j[L + Limb.foot]); sole = (j[L + Limb.foot].y + j[Limb.right + Limb.foot].y) / 2
    toe = rest.toes ? simd_distance(j[L + Limb.toe], j[L + Limb.foot]) : 0.07 * height
    // How wide the body is where the hands hang, and where the middle of a hand is.
    var wide = [Float](), hand = V3.zero, n: Float = 0, i = 0; let y = j[Limb.hips].y
    for p in figure.parts { for c in p.corners { let l = Int(limbs[i][0]); if weights[i][0] > 0.5 { if abs(c.p.y - y) < 0.06 * height, [Limb.hips, Limb.spine, L + Limb.thigh, Limb.right + Limb.thigh].contains(l) { wide.append(abs(c.p.x)) }; if l == Limb.right + Limb.hand { hand += c.p; n += 1 } }; i += 1 } }
    wide.sort(); side = wide.isEmpty ? 0.1 * height : wide[wide.count * 97 / 100]; palm = n > 0 ? min(0.12 * height, simd_distance(hand / n, j[Limb.right + Limb.hand])) : 0.05 * height
  }

  // MARK: Poses
  struct Stance { var turn = [simd_float3x3](repeating: same, count: Limb.count), shift = V3.zero, feet = [V3](repeating: .zero, count: 2) }

  private func places(_ s: Stance) -> [V3] {
    var o = rest.joints; o[0] += s.shift; for k in 1..<Limb.count { let p = Limb.parent[k]; o[k] = o[p] + s.turn[p] * (rest.joints[k] - rest.joints[p]) }; return o
  }
  private func bend(_ s: inout Stance, _ side: Int, _ a: Int, _ goal: V3, pole: V3) {
    let j = rest.joints, i = side + a, at = places(s)[i], one = simd_distance(j[i], j[i + 1]), two = simd_distance(j[i + 1], j[i + 2])
    var d = goal - at; let l = simd_clamp(simd_length(d), abs(one - two) * 1.02 + 1e-4, (one + two) * 0.998); d = simd_length(d) > 1e-5 ? simd_normalize(d) : V3(0, -1, 0)
    let c = simd_clamp((one * one + l * l - two * two) / (2 * one * l), -1, 1); var out = pole - d * simd_dot(pole, d); out = simd_length(out) > 1e-4 ? simd_normalize(out) : V3(0, 0, 1)
    let knee = d * (one * c) + out * (one * (1 - c * c).squareRoot()), up = s.turn[Limb.parent[i]]
    s.turn[i] = aim(up * (j[i + 1] - j[i]), knee) * up; s.turn[i + 1] = aim(s.turn[i] * (j[i + 2] - j[i + 1]), d * l - knee) * s.turn[i]
  }
  /// Lets an arm hang: how far it swings back, and how much the elbow bends.
  private func hang(_ s: inout Stance, _ side: Int, back: Float, elbow: Float) {
    guard rest.arms else { for k in 0...Limb.hand { s.turn[side + k] = s.turn[Limb.chest] }; return }
    let x: Float = side == Limb.left ? 1 : -1, j = rest.joints, c = s.turn[Limb.chest], long = simd_distance(j[side + 1], j[side + 2]) + simd_distance(j[side + 2], j[side + 3])
    let out = simd_clamp(asin(simd_clamp((self.side + 0.035 * height - abs(j[side + 1].x)) / max(1e-4, long), -1, 1)), 0.14, 0.75); s.turn[side] = c
    let high = V3(x * sin(out), -cos(out), 0.02), low = V3(x * sin(out * 0.55), -cos(out * 0.55), 0.02), upper: V3 = (c * tilt(back)) * high, lower: V3 = (c * tilt(back - elbow)) * low
    s.turn[side + 1] = aim(c * (j[side + 2] - j[side + 1]), upper) * c; s.turn[side + 2] = aim(s.turn[side + 1] * (j[side + 3] - j[side + 2]), lower) * s.turn[side + 1]; s.turn[side + 3] = s.turn[side + 2]
  }
  private func back(_ s: inout Stance, lean: Float, hips: Float, chest: Float, look: Float = 0) {
    s.turn[Limb.hips] = yaw(hips); s.turn[Limb.spine] = yaw((hips + chest) / 2) * tilt(lean * 0.6); s.turn[Limb.chest] = yaw(chest) * tilt(lean); s.turn[Limb.neck] = yaw(chest * 0.4) * tilt(lean * 0.5); s.turn[Limb.head] = tilt(look)
  }
  /// Puts both feet where they should be, and lowers the hips if the legs are too short for that.
  private func stand(_ s: inout Stance, _ feet: [(V3, Float)]) {
    let at = places(s), reach = legs * 0.995
    for (k, side) in [Limb.left, Limb.right].enumerated() { let h = at[side + Limb.thigh], f = feet[k].0, d = simd_length(V2(h.x - f.x, h.z - f.z)); let most = f.y + max(0, reach * reach - d * d).squareRoot(); s.feet[k] = V3(0, h.y - most, 0) }
    s.shift.y -= max(0, max(s.feet[0].y, s.feet[1].y))
    for (k, side) in [Limb.left, Limb.right].enumerated() { let x: Float = k == 0 ? 1 : -1; bend(&s, side, Limb.thigh, feet[k].0, pole: V3(x * 0.12, 0, 1)); let t = yaw(x * 0.1) * tilt(feet[k].1); s.turn[side + Limb.foot] = t; s.turn[side + Limb.toe] = feet[k].1 > 0 ? yaw(x * 0.1) * tilt(feet[k].1 * 0.25) : t }
  }
  private func ankle(_ k: Int, near: Float) -> V3 { let s = k == 0 ? Limb.left : Limb.right, f = rest.joints[s + Limb.foot], t = rest.joints[s + Limb.thigh]; return V3(f.x + (t.x - f.x) * near, f.y, 0) }

  func standing() -> Stance {
    var s = Stance(); back(&s, lean: 0, hips: 0, chest: 0); hang(&s, Limb.left, back: 0.02, elbow: 0.22); hang(&s, Limb.right, back: 0.02, elbow: 0.22); stand(&s, [(ankle(0, near: 0.35), 0), (ankle(1, near: 0.35), 0)]); return s
  }
  /// `t` runs from 0 to 1 over two steps and starts as the left foot lands.
  func walking(_ t: Float) -> Stance {
    var s = Stance(); let w = 2 * Float.pi * t, c = cos(w), long = min(0.124 * height, 0.42 * legs), high = 0.04 * height
    back(&s, lean: 0.06, hips: -0.10 * c, chest: 0.13 * c, look: 0.02); s.turn[Limb.hips] = s.turn[Limb.hips] * roll(0.035 * sin(w)); s.shift = V3(0.008 * height * sin(w), -0.009 * height - 0.017 * height * cos(2 * w), 0)
    hang(&s, Limb.left, back: 0.40 * c + 0.03, elbow: 0.42 - 0.26 * c); hang(&s, Limb.right, back: -0.40 * c + 0.03, elbow: 0.42 + 0.26 * c)
    func foot(_ k: Int) -> (V3, Float) {
      let u = (t + (k == 0 ? 0 : 0.5)).truncatingRemainder(dividingBy: 1); var p = ankle(k, near: 0.6)
      // Heel first, flat, then off the toes.
      let marks: [(Float, Float)] = [(0, -0.28), (0.07, 0), (0.32, 0), (0.5, 0.55), (0.58, 0.8), (0.74, 0.35), (0.88, -0.2), (1, -0.28)]; var turn: Float = 0
      for i in 1..<marks.count where u <= marks[i].0 { let (a, b) = (marks[i - 1], marks[i]), x = (u - a.0) / (b.0 - a.0), e = x * x * (3 - 2 * x); turn = a.1 + (b.1 - a.1) * e; break }
      p.z = long * cos(2 * .pi * u) + 0.1 * toe * max(0, sin(turn)); let swing = u > 0.5 ? sin((u - 0.5) * 2 * .pi) : 0
      p.y += max(0, sin(turn)) * toe * 0.85 + swing * high + max(0, -sin(turn)) * 0.25 * toe; return (p, turn)
    }
    stand(&s, [foot(0), foot(1)]); return s
  }
  /// Where the hand with the ball is in each of the thirteen pictures of the player's throw, and how far the head leans. From the game's own figure, which is 1.72 tall.
  private static let throwing: [(V3, Float)] = [(V3(-0.227, 1.165, 0.398), 0), (V3(-0.223, 1.081, 0.363), -0.04), (V3(-0.366, 1.054, 0.201), -0.08), (V3(-0.392, 1.086, 0.098), -0.12), (V3(-0.166, 1.369, -0.325), -0.08), (V3(0.164, 1.565, -0.045), 0.01), (V3(-0.096, 1.566, 0.438), 0.1), (V3(-0.483, 1.171, 0.473), 0.18), (V3(-0.493, 0.951, 0.363), 0.24), (V3(-0.407, 0.892, 0.376), 0.18), (V3(-0.355, 0.936, 0.427), 0.12), (V3(-0.313, 0.895, 0.412), 0.07), (V3(-0.318, 0.826, 0.355), 0.03)]
  func pitching(_ n: Int) -> Stance {
    let (hand, head) = Self.throwing[n], k = height / 1.72, goal = hand * k; var s = Stance(), push = V3.zero
    for _ in 0..<4 {
      let turned = simd_clamp(goal.z / height * 1.9, -0.6, 0.45) - (n == 0 || n > 9 ? 0.15 : 0); s = Stance(); s.shift = push
      back(&s, lean: 0.05 + head * 1.25, hips: turned * 0.45, chest: turned, look: 0.05 + head * 0.3)
      hang(&s, Limb.left, back: 0.25 * turned + 0.1, elbow: 0.45); hang(&s, Limb.right, back: 0, elbow: 0.3)
      if rest.arms {
        // The ball sits in the middle of the hand, a little beyond the wrist.
        let pole = goal.y > rest.joints[Limb.right + Limb.arm].y ? V3(-1, -0.35, -0.25) : V3(-0.7, -0.6, -0.6); var wrist = goal
        for _ in 0..<3 { bend(&s, Limb.right, Limb.arm, wrist, pole: pole); let p = places(s), d = p[Limb.right + Limb.hand] - p[Limb.right + Limb.fore]; wrist = goal - simd_normalize(d) * palm }
        s.turn[Limb.right + Limb.hand] = s.turn[Limb.right + Limb.fore]; let p = places(s), d = p[Limb.right + Limb.hand] - p[Limb.right + Limb.fore], gap = goal - (p[Limb.right + Limb.hand] + simd_normalize(d) * palm)
        push = simd_clamp(push + gap * 0.9, V3(-0.1, -0.06, -0.12) * height, V3(0.1, 0.02, 0.14) * height)
      }
      let a = ankle(0, near: 0.3), b = ankle(1, near: 0.3), step = 0.05 * height; stand(&s, [(a + V3(0, 0, step), 0), (b - V3(0, 0, step), 0)])
    }
    return s
  }
  /// On a bicycle: picture 0 rides, 1 to 5 get on, and 6 to 18 turn the pedals once round. Places are those of the game's own
  /// bicycles, for someone who stands 1.58 tall, and don't change with the figure.
  func riding(_ n: Int, race: Bool) -> Stance {
    let j = rest.joints, hip = (j[Limb.left + Limb.thigh] + j[Limb.right + Limb.thigh]) / 2, on = n == 0 ? 1 : simd_clamp(Float(n - 1) / 5, 0, 1), u = on * on * (3 - 2 * on), a = n < 6 ? 0 : Float(n - 6) * .pi / 6
    let low: Float = race ? 0.915 : 0.925, back: Float = race ? -0.01 : -0.04, tip: Float = race ? 0.54 : 0.40, bar = race ? V3(0.23, 0.77, 0.28) : V3(0.25, 0.82, 0.23); var s = Stance()
    let over = sin(.pi * simd_clamp(Float(n - 1) / 5, 0, 1)) * (n > 0 && n < 6 ? 1 : 0), seat = V3(0.022 * sin(a) - 0.045 * over, low + 0.04 * over, back)
    s.shift = (seat - hip) * V3(1, u, 1) + V3(0, hip.y * 0.02 * over, 0); self.back(&s, lean: tip * 0.38 * u, hips: 0, chest: 0, look: 0.07 * u); s.turn[Limb.hips] = roll(-0.035 * sin(a)) * tilt(tip * u); s.turn[Limb.spine] = tilt(tip * 0.7 * u)
    // The hips have tipped about their own middle. Bring the seat back to where it was.
    s.shift += hip + s.shift - (places(s)[Limb.left + Limb.thigh] + places(s)[Limb.right + Limb.thigh]) / 2
    for (k, side) in [Limb.left, Limb.right].enumerated() { let x: Float = k == 0 ? 1 : -1
      hang(&s, side, back: 0.02, elbow: 0.22)
      if rest.arms, u > 0 { let free = places(s)[side + Limb.hand], goal = simd_mix(free, V3(bar.x * x, bar.y, bar.z), V3(repeating: min(1, u * 1.35))); var wrist = goal
        for _ in 0..<3 { bend(&s, side, Limb.arm, wrist, pole: V3(x, -0.45, -0.5)); let p = places(s); wrist = goal - simd_normalize(p[side + Limb.hand] - p[side + Limb.fore]) * palm * 0.8 * u }; s.turn[side + Limb.hand] = s.turn[side + Limb.fore] }
      let ground = ankle(k, near: 0.35), pedal = V3(0.1 * x, 0.25 + sole - 0.11 * x * sin(a), -0.05 + 0.11 * x * cos(a)), start = k == 0 ? Float(1) : 3, w = n == 0 ? 1 : simd_clamp((Float(n) - start) / 3, 0, 1), e = w * w * (3 - 2 * w), arc = sin(.pi * e)
      bend(&s, side, Limb.thigh, simd_mix(ground, pedal, V3(repeating: e)) + V3(0.1 * x, 0.1, 0.06) * arc, pole: V3(x * 0.15, 0.3, 1)); s.turn[side + Limb.foot] = same; s.turn[side + Limb.toe] = same
    }
    return s
  }
  func reach(_ s: Stance) -> V3 { let p = places(s), d = p[Limb.right + Limb.hand] - p[Limb.right + Limb.fore]; return p[Limb.right + Limb.hand] + simd_normalize(d) * palm }

  /// The points and normals of all corners, part after part.
  func shape(_ s: Stance) -> (p: [V3], n: [V3]) {
    let to = places(s), j = rest.joints, drop = zip(to, j).enumerated().map { i, v in v.0 - s.turn[i] * v.1 }; var ps = [V3](), ns = [V3](), i = 0; ps.reserveCapacity(limbs.count); ns.reserveCapacity(limbs.count)
    let half = max(1e-4, abs(j[Limb.left + Limb.thigh].x) * 1.2)
    for part in figure.parts { for c in part.corners {
      var p = V3.zero, n = V3.zero; for k in 0..<4 where weights[i][k] > 0 { let l = Int(limbs[i][k]), w = weights[i][k]; p += (s.turn[l] * c.p + drop[l]) * w; n += s.turn[l] * c.n * w }
      if cloth[i] > 0 {
        let t = simd_clamp(c.p.x / half * 0.5 + 0.5, 0, 1), a = Limb.left + Limb.thigh, b = Limb.right + Limb.thigh, q = (s.turn[a] * c.p + drop[a]) * t + (s.turn[b] * c.p + drop[b]) * (1 - t), m = s.turn[a] * c.n * t + s.turn[b] * c.n * (1 - t)
        let hips = s.turn[0] * c.p + drop[0], w = 0.6 * cloth[i]; p = p * (1 - cloth[i]) + (hips * (1 - w) + q * w) * cloth[i]; n = n * (1 - w) + m * w
      }
      let l = simd_length(n); ps.append(p); ns.append(l > 1e-5 ? n / l : V3(0, 1, 0)); i += 1
    } }
    return (ps, ns)
  }
}

extension Skeleton { mutating func swap() { for k in 0..<8 { joints.swapAt(Limb.left + k, Limb.right + k) } } }

extension Figure {
  /// Makes normals where the file has none.
  mutating func smooth() {
    for k in parts.indices {
      let empty = parts[k].corners.reduce(0) { $0 + (simd_length_squared($1.n) < 0.01 ? 1 : 0) }; if empty * 10 < parts[k].corners.count { continue }
      var sum = [V3: V3](); let t = parts[k].triangles, c = parts[k].corners
      for i in stride(from: 0, to: t.count - 2, by: 3) { let (a, b, d) = (c[Int(t[i])].p, c[Int(t[i + 1])].p, c[Int(t[i + 2])].p), n = simd_cross(b - a, d - a); for p in [a, b, d] { sum[p, default: .zero] += n } }
      for i in c.indices { let n = sum[c[i].p] ?? .zero, l = simd_length(n); parts[k].corners[i].n = l > 0 ? n / l : V3(0, 1, 0) }
    }
  }
}

// A few of the game's hand-made animations were written for just the bones that some models have. Those models may use them.
#if canImport(ModelImport)
  import ModelImport
#endif
import Foundation
import simd

nonisolated enum ReverieTailor {
  typealias V = SIMD3<Float>
  /// By species: how many bones the animation moves, and the names of some that its author added behind the model's own, for
  /// eyelids and the like. Those are filled in and carry no skin. The counts also stand in PersonalMotion.expected.
  private static let added: [Int: [Int: String]] = [
    289: [:], 380: [:], 408: [:], 74: [:], 75: [44: "LLid", 45: "RLid"], 76: [32: "LUpperLid", 35: "RLowerLid"], 66: [51: "LUpperLid", 59: "Iris"],
    376: [48: "TailTip"], 203: [31: "Grin", 33: "LowerFangs"], 32: [30: "Quills", 34: "REar3", 36: "RQuill"], 384: [40: "LGreave", 49: "RLowerLid"],
  ]

  static func fit(_ mesh: inout GLB.Mesh, _ entry: [String: Any]) -> Bool {
    guard let species = entry["species"] as? Int, entry["form"] as? String == "normal", let more = added[species], let count = PersonalMotion.expected[Int32(species)], let height = entry["heightDm"] as? Int,
      mesh.every.count == more.keys.min() ?? count, mesh.parts.contains(where: \.skinned) else { return false }
    let size = mesh.high - mesh.low, room = size * 0.35; guard size.min() > 0 else { return false }
    guard mesh.every.allSatisfy({ !any($0.point .< mesh.low - room) && !any($0.point .> mesh.high + room) }) else { return false }
    var bones = mesh.every.map { GLB.Joint(name: $0.name.replacingOccurrences(of: " ", with: "_"), parent: $0.parent, point: $0.point) }
    func index(_ name: String) -> Int? { bones.firstIndex { $0.name.hasSuffix(name) } }
    for i in bones.count..<count {
      let name = more[i] ?? "Added\(i)", on = (name.hasPrefix("Tail") ? bones.lastIndex { $0.name.hasPrefix("Tail") } : name == "REar3" ? index("REar2") : name == "LGreave" ? index("LLeg") : nil) ?? index("Head") ?? index("Spine1") ?? 0
      bones.append(GLB.Joint(name: name, parent: on, point: bones[on].point))
    }
    var place = [String: Int](); for (i, j) in mesh.every.enumerated() { place[j.name] = i }
    let to = mesh.joints.map { place[$0.name] ?? 0 }; var parts = mesh.parts.map(\.vertices)
    for i in parts.indices where mesh.parts[i].skinned { for k in parts[i].indices { for c in 0..<4 { parts[i][k].skin[c] = UInt8(to[Int(parts[i][k].skin[c])]) } } }
    ReverieRoles.attach(&parts, mesh.parts.map(\.skinned)); let whole = zip(mesh.parts, parts).map { GLB.Part(vertices: $1, indices: $0.indices, skinned: true, texture: $0.texture) }

    // Try it before promising it, at the size that the game will use.
    let tall = min(2.65, 1.12 * pow(Float(height) / 4, 0.43)), scale = min(tall / size.y, max(2.55, tall * 1.85) / max(size.x, size.z)), middle = V((mesh.low.x + mesh.high.x) / 2, mesh.low.y, (mesh.low.z + mesh.high.z) / 2)
    let rooted = ArtworkCheck.requiresSingleRoot(species, count: count)
    let rig: [[String: Any]] = bones.enumerated().map { i, j in let p = (j.point - middle) * scale; return ["name": j.name, "parent": rooted && i > 0 && j.parent < 0 ? 0 : j.parent, "pivot": [p.x, p.y, p.z]] }
    guard PersonalMotion.supports(Int32(species), rig: rig, parts: whole), holds(Int32(species), rig, whole, middle, scale) else { return false }
    mesh.parts = whole; mesh.joints = bones; return true
  }

  /// Whether the skin stays in one piece while the animation plays.
  private static func holds(_ species: Int32, _ rig: [[String: Any]], _ parts: [GLB.Part], _ middle: V, _ scale: Float) -> Bool {
    guard let animator = PersonalMotion.animator(species), let data = try? JSONSerialization.data(withJSONObject: rig), let joints = try? JSONDecoder().decode([RescueJoint].self, from: data) else { return false }
    let event = PersonalMotion.idle(species), total = parts.reduce(0) { $0 + $1.indices.count / 3 }, step = max(1, total / 2500)
    for tick in [1, 34, 91] {
      event.tick = tick; let palette = animator(joints, species, event.performer(event.allySlot)); guard palette.count == joints.count else { return false }
      var edges = 0, torn = 0, seen = 0, low = V(repeating: .infinity), high = V(repeating: -.infinity), before = (V(repeating: Float.infinity), V(repeating: -Float.infinity))
      for p in parts { for f in stride(from: 0, to: p.indices.count - 2, by: 3) {
        seen += 1; if seen % step != 0 { continue }
        let rest = (0..<3).map { (p.vertices[Int(p.indices[f + $0])].point - middle) * scale }
        let now = (0..<3).map { k -> V in
          let v = p.vertices[Int(p.indices[f + k])]; var q = SIMD4<Float>.zero
          for c in 0..<4 where v.skin[c + 4] > 0 { q += palette[Int(v.skin[c])] * SIMD4(rest[k], 1) * (Float(v.skin[c + 4]) / 255) }
          return V(q.x, q.y, q.z)
        }
        for k in 0..<3 {
          before = (simd_min(before.0, rest[k]), simd_max(before.1, rest[k])); low = simd_min(low, now[k]); high = simd_max(high, now[k])
          edges += 1; if simd_distance(now[k], now[(k + 1) % 3]) > 2.5 * simd_distance(rest[k], rest[(k + 1) % 3]) + 0.03 { torn += 1 }
        }
      } }
      let was = (before.1 - before.0).max(), is_ = (high - low).max(); guard edges > 0, is_.isFinite, torn * 50 < edges, is_ > 0.45 * was, is_ < 1.8 * was else { return false }
    }
    return true
  }
}

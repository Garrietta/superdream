// What each bone of a person is. Model files name their bones in many ways: "LForeArm", "mixamorig:LeftForeArm",
// "J_Bip_L_LowerArm", "elbow.L" and "左ひじ" are all the same place.
import Foundation
import simd

/// The places a person moves at. Parents come before children.
enum Limb {
  static let hips = 0, spine = 1, chest = 2, neck = 3, head = 4, left = 5, right = 13, count = 21
  /// Added to `left` or `right`.
  static let collar = 0, arm = 1, fore = 2, hand = 3, thigh = 4, shin = 5, foot = 6, toe = 7
  static let parent = [-1, 0, 1, 2, 3, 2, 5, 6, 7, 0, 9, 10, 11, 2, 13, 14, 15, 0, 17, 18, 19]
}

struct Skeleton {
  var joints = [V3](repeating: .zero, count: Limb.count)   // At rest
  var toes = false, arms = true
}

enum Names {
  enum Side { case none, left, right }
  /// A name in lower-case pieces, without its side.
  static func split(_ raw: String) -> (side: Side, words: [String], text: String) {
    var side = Side.none, s = raw.precomposedStringWithCompatibilityMapping
    for (mark, which) in [("左", Side.left), ("右", .right)] where s.contains(mark) { side = which; s = s.replacingOccurrences(of: mark, with: "") }
    var words = [String](), now = ""; func flush() { if !now.isEmpty { words.append(now) }; now = "" }
    for c in s {
      if !c.isLetter { flush(); continue }
      if c.isUppercase, let l = now.last, l.isLowercase { flush() } else if c.isLowercase, now.count > 1, now.allSatisfy(\.isUppercase) { let last = now.removeLast(); flush(); now = String(last) }
      now.append(c)
    }
    flush(); words = words.map { $0.lowercased() }
    let known: Set<String> = ["arm", "upperarm", "forearm", "lowerarm", "elbow", "hand", "wrist", "leg", "thigh", "upleg", "upperleg", "lowerleg", "knee", "calf", "shin", "foot", "ankle", "toe", "toes", "shoulder", "clavicle"]
    if side == .none { for (i, w) in words.enumerated() {
      if ["l", "left", "lft"].contains(w) { side = .left } else if ["r", "right", "rgt"].contains(w) { side = .right } else if let p = ["left", "right", "l", "r"].first(where: { w.hasPrefix($0) && known.contains(String(w.dropFirst($0.count))) }) { side = p.first == "l" ? .left : .right; words[i] = String(w.dropFirst(p.count)); break } else { continue }
      words.remove(at: i); break
    } }
    let noise: Set<String> = ["mixamorig", "bip", "biped", "valvebiped", "valve", "j", "c", "cf", "bn", "bone", "def", "org", "jnt", "joint", "jt", "sk", "skl", "skel", "b", "pg", "pm", "tr", "chr", "char", "character", "armature", "rig", "ctrl", "s", "sec", "adj", "jj", "nw", "base"]
    let kept = words.filter { !noise.contains($0) }; return (side, kept, s)
  }

  enum Kind: Equatable { case hips, spine, neck, head, limb(Int), leg }   // `leg` is a thigh or a shin. Only the others tell
  static func kind(_ raw: String) -> (Side, Kind)? {
    let (side, words, text) = split(raw), key = words.joined(); if key.isEmpty { return nil }
    if !Set(words).isDisjoint(with: ["ik", "fk", "pole", "target", "end", "eff", "effector", "nub", "camera", "light", "twist", "roll", "goal", "helper", "mesh", "dummy", "attach", "weapon", "item", "ball", "skirt", "hair", "finger", "thumb", "index", "middle", "ring", "pinky", "sleeve", "cloth", "ribbon", "bag", "hat", "cap", "eye", "jaw", "mouth"]) { return nil }
    if text.contains("IK") || text.contains("捩") || text.contains("キャンセル") || text.contains("操作") || text.contains("先") && !text.contains("足先") && !text.contains("つま先") { return nil }
    if text.unicodeScalars.contains(where: { $0.value > 0x3000 }) {   // MikuMikuDance. Letters at the end mark helpers that carry the skin
      let k = text.filter { $0.unicodeScalars.first!.value > 0x3000 }
      if side != .none { switch k {
        case "肩", "肩P", "肩C": return (side, .limb(Limb.collar)); case "腕": return (side, .limb(Limb.arm)); case "ひじ", "肘": return (side, .limb(Limb.fore)); case "手首": return (side, .limb(Limb.hand))
        case "足": return (side, .limb(Limb.thigh)); case "ひざ", "膝": return (side, .limb(Limb.shin)); case "足首": return (side, .limb(Limb.foot)); case "つま先", "足先": return (side, .limb(Limb.toe)); default: return nil
      } }
      switch k { case "下半身", "センター", "グルーブ", "腰", "全ての親": return (side, .hips); case "上半身": return (side, .spine); case "首": return (side, .neck); case "頭": return (side, .head); default: return nil }
    }
    if side != .none { switch key {
      case "shoulder", "clavicle", "collar", "collarbone", "clav": return (side, .limb(Limb.collar))
      case "arm", "upperarm", "uparm", "uarm", "armupper", "bicep", "armup": return (side, .limb(Limb.arm))
      case "forearm", "lowerarm", "lowarm", "elbow", "armlower", "farm", "armlow", "armdown": return (side, .limb(Limb.fore))
      case "hand", "wrist", "palm": return (side, .limb(Limb.hand))
      case "thigh", "upleg", "upperleg", "legupper", "hip", "legup", "uleg": return (side, .limb(Limb.thigh))
      case "shin", "calf", "knee", "lowerleg", "lowleg", "leglower", "leglow", "legdown": return (side, .limb(Limb.shin))
      case "leg": return (side, .leg)
      case "foot", "ankle": return (side, .limb(Limb.foot))
      case "toe", "toes", "foottoe", "toebase": return (side, .limb(Limb.toe))
      default: return nil
    } }
    switch key {
    case "hips", "hip", "pelvis", "waist", "lowerbody", "center", "centre", "root", "groove", "cog", "origin": return (side, .hips)
    case "chest", "upperchest", "torso", "upperbody", "abdomen", "belly", "stomach", "body", "breast", "ribs", "ribcage": return (side, .spine)
    case "neck", "necklower", "neckupper": return (side, .neck)
    case "head", "skull": return (side, .head)
    default: return key.hasPrefix("spine") && key.count < 10 ? (side, .spine) : nil
    }
  }
}

extension Figure {
  /// The place each bone follows, by name or through the bone above it, and where the places are. Nil if the names say too little.
  func read() -> (Skeleton, [Int])? {
    guard bones.count > 8 else { return nil }
    let kinds = bones.map { Names.kind($0.name) }; var role = [Int?](repeating: nil, count: bones.count)
    func has(_ k: Int) -> Bool { kinds.contains { $0?.1 == .limb(k) } }
    let leg = has(Limb.shin) && !has(Limb.thigh) ? Limb.thigh : Limb.shin
    func above(_ i: Int) -> [Int] { var out = [Int](), k = bones[i].parent; while bones.indices.contains(k), out.count < 64 { out.append(k); k = bones[k].parent }; return out }
    for (i, k) in kinds.enumerated() { guard let (side, k) = k else { continue }; let s = side == .right ? Limb.right : Limb.left
      switch k { case .hips: role[i] = Limb.hips; case .neck: role[i] = Limb.neck; case .head: role[i] = Limb.head; case .limb(let n): role[i] = s + n; case .leg: role[i] = s + leg; case .spine: role[i] = Limb.spine }
    }
    // The last piece of the back before the neck or the shoulders is the chest.
    let backs = bones.indices.filter { role[$0] == Limb.spine }
    for end in bones.indices where role[end] == Limb.neck || role[end] == Limb.head || role[end] == Limb.left + Limb.arm || role[end] == Limb.left + Limb.collar { if let c = above(end).first(where: { backs.contains($0) }) { role[c] = Limb.chest; break } }
    if !role.contains(Limb.chest), let c = backs.last { role[c] = Limb.chest }
    for i in backs where role[i] == Limb.spine { if above(i).contains(where: { role[$0] == Limb.chest }) { role[i] = Limb.chest } }

    var s = Skeleton(), found = Set<Int>()
    for i in bones.indices { if let r = role[i], found.insert(r).inserted { s.joints[r] = bones[i].point } }
    for side in [Limb.left, Limb.right] { for k in [Limb.arm, Limb.fore, Limb.thigh, Limb.shin] where !found.contains(side + k) { return nil } }
    guard found.contains(Limb.head) || found.contains(Limb.neck) else { return nil }
    let j = s.joints, both = { (k: Int) in (j[Limb.left + k] + j[Limb.right + k]) / 2 }
    // The hips belong between the legs, whatever the file calls its root.
    let base = both(Limb.thigh), top = both(Limb.arm); s.joints[Limb.hips] = base + (top - base) * 0.08
    if !found.contains(Limb.chest) { s.joints[Limb.chest] = simd_mix(base, top, V3(repeating: 0.6)) }; if !found.contains(Limb.spine) { s.joints[Limb.spine] = simd_mix(s.joints[Limb.hips], s.joints[Limb.chest], V3(repeating: 0.5)) }
    if !found.contains(Limb.head) { s.joints[Limb.head] = j[Limb.neck] }; if !found.contains(Limb.neck) { s.joints[Limb.neck] = simd_mix(top, s.joints[Limb.head], V3(repeating: 0.6)) }
    for side in [Limb.left, Limb.right] {
      let a = s.joints[side + Limb.arm], f = s.joints[side + Limb.fore], t = s.joints[side + Limb.thigh], k = s.joints[side + Limb.shin]
      if !found.contains(side + Limb.collar) { s.joints[side] = simd_mix(top, a, V3(repeating: 0.4)) }; if !found.contains(side + Limb.hand) { s.joints[side + Limb.hand] = f + (f - a) * 0.95 }; if !found.contains(side + Limb.foot) { s.joints[side + Limb.foot] = k + (k - t) * 0.95 }
      guard simd_distance(a, f) > 1e-5, simd_distance(t, k) > 1e-5, simd_distance(f, s.joints[side + Limb.hand]) > 1e-5, simd_distance(k, s.joints[side + Limb.foot]) > 1e-5 else { return nil }
    }
    s.toes = found.contains(Limb.left + Limb.toe) && found.contains(Limb.right + Limb.toe) && simd_distance(s.joints[Limb.left + Limb.toe], s.joints[Limb.left + Limb.foot]) > 1e-5
    return (s, bones.indices.map { i in role[i] ?? above(i).lazy.compactMap { role[$0] }.first ?? Limb.hips })
  }
}

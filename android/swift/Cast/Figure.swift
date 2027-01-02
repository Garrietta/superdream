// A person from a model file, whatever the format: bones with names and places, and corners that follow up to four of them.
import Foundation
import simd

public typealias V2 = SIMD2<Float>
public typealias V3 = SIMD3<Float>
public typealias V4 = SIMD4<Float>

public struct Trouble: LocalizedError { public let errorDescription: String?; public init(_ s: String) { errorDescription = s } }

public struct Picture {
  public var width, height: Int, rgba: [UInt8]   // Colour as it is stored, not multiplied by alpha
  public init(width: Int, height: Int, rgba: [UInt8]) { (self.width, self.height, self.rgba) = (width, height, rgba) }
}

public struct Figure {
  public struct Bone { public var name: String, parent: Int, point: V3 }
  public struct Corner { public var p: V3, n: V3, uv: V2, color: V3, bones: SIMD4<Int32>, weights: V4 }
  public struct Part { public var corners: [Corner], triangles: [UInt32], texture: Int }   // -1 without a picture
  public var bones = [Bone](), parts = [Part](), textures = [Picture]()
  /// Pictures that the file names but that weren't there.
  public var missing = 0
  public init() {}
  var corners: Int { parts.reduce(0) { $0 + $1.corners.count } }

  /// Replaces numbers that are none, which damaged files hold and which nothing later could turn into a place or a colour.
  mutating func heal() {
    func good(_ x: Float) -> Bool { x.isFinite && abs(x) < 1e7 }; func good(_ v: V3) -> Bool { good(v.x) && good(v.y) && good(v.z) }
    for i in bones.indices where !good(bones[i].point) { bones[i].point = .zero }
    for k in parts.indices { for i in parts[k].corners.indices { var c = parts[k].corners[i]
      if !good(c.p) { c.p = .zero }; if !good(c.n) { c.n = .zero }; if !good(c.uv.x) || !good(c.uv.y) { c.uv = .zero }; c.color = good(c.color) ? simd_clamp(c.color, .zero, V3(repeating: 2.5)) : V3(repeating: 1)
      for w in 0..<4 where !good(c.weights[w]) || c.weights[w] < 0 || c.weights[w] > 100 { c.weights[w] = 0 }; parts[k].corners[i] = c } }
  }
  /// The same figure turned and moved. `m` keeps lengths and handedness.
  mutating func turn(_ m: simd_float3x3) {
    for i in bones.indices { bones[i].point = m * bones[i].point }
    for k in parts.indices { for i in parts[k].corners.indices { parts[k].corners[i].p = m * parts[k].corners[i].p; parts[k].corners[i].n = m * parts[k].corners[i].n } }
  }
}

/// A number from text as a whole one, or -1.
func whole(_ x: Float) -> Int { x.isFinite && abs(x) < 1e6 ? Int(x) : -1 }

/// Little-endian bytes with a limit.
struct Reader {
  let d: [UInt8]; var at = 0
  init(_ data: Data) { d = [UInt8](data) }
  mutating func need(_ n: Int) throws { if n < 0 || at + n > d.count { throw Trouble("The model file ends too early.") } }
  mutating func u8() throws -> Int { try need(1); at += 1; return Int(d[at - 1]) }
  mutating func bytes(_ n: Int) throws -> ArraySlice<UInt8> { try need(n); at += n; return d[at - n..<at] }
  mutating func int(_ n: Int = 4) throws -> Int { var v = 0, k = 0; for b in try bytes(n) { v |= Int(b) << k; k += 8 }; return v >= 1 << (n * 8 - 1) ? v - 1 << (n * 8) : v }
  mutating func float() throws -> Float { Float(bitPattern: UInt32(truncatingIfNeeded: try int())) }
  mutating func v2() throws -> V2 { V2(try float(), try float()) }
  mutating func v3() throws -> V3 { V3(try float(), try float(), try float()) }
  mutating func v4() throws -> V4 { V4(try float(), try float(), try float(), try float()) }
  mutating func count(_ most: Int) throws -> Int { let n = try int(); if n < 0 || n > most { throw Trouble("The model file is damaged or far too large.") }; return n }
}

// What the sun's depth map holds, in words, for the tests and for the light check on a phone.
import Foundation
import Metal
import simd

extension Renderer { nonisolated(unsafe) static weak var latest: Renderer? }

public enum ReverieSun {
  @MainActor public static func report() -> String {
    guard let r = Renderer.latest else { return "nothing drawn yet" }
    let m = r.studioLight, rows = (0..<4).map { c in String(format: "%.4f %.4f %.4f", m[c].x, m[c].y, m[c].z) }.joined(separator: " | ")
    return "map: " + describe(r.studioSun) + around(r) + "; kept: " + describe(r.studioStill) + "; light: " + rows
  }
  /// How much of the ground around the player the map itself puts in the sun, worked out here instead of on the graphics chip.
  @MainActor private static func around(_ r: Renderer) -> String {
    guard let t = r.studioSun else { return "" }; var px = [UInt16](repeating: 0, count: t.width * t.height), lit = 0, all = 0
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 2, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0) }
    for i in -10...10 { for j in -10...10 {
      let q = r.studioLight * SIMD4<Float>(r.studioHero.x + Float(i) * 0.3, 0.05, r.studioHero.y + Float(j) * 0.3, 1)
      let x = Int((q.x * 0.5 + 0.5) * Float(t.width)), y = Int((0.5 - q.y * 0.5) * Float(t.height)); guard (0..<t.width).contains(x), (0..<t.height).contains(y) else { continue }
      all += 1; if Float(px[y * t.width + x]) / 65535 >= q.z - 0.00048 { lit += 1 }
    } }
    return String(format: ", ground around the player %.0f %% in the sun", 100 * Double(lit) / Double(max(1, all)))
  }
  static func describe(_ t: MTLTexture?) -> String {
    guard let t else { return "none" }; var px = [UInt16](repeating: 0, count: t.width * t.height)
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 2, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0) }
    var hit = 0, low = UInt16.max, high = UInt16.min; for p in px where p < 65535 { hit += 1; low = min(low, p); high = max(high, p) }
    return String(format: "%d, covered %.1f %%, from %.3f to %.3f", t.width, 100 * Double(hit) / Double(px.count), Double(low) / 65535, Double(high) / 65535)
  }
}

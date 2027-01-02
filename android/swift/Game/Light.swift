// What the sun's depth map holds, in words, for the tests and for the light check on a phone.
import Foundation
import Metal
import simd

extension Renderer { nonisolated(unsafe) static weak var latest: Renderer? }

public enum ReverieSun {
  @MainActor public static func report() -> String {
    guard let r = Renderer.latest else { return "nothing drawn yet" }
    let m = r.studioLight, rows = (0..<4).map { c in String(format: "%.4f %.4f %.4f", m[c].x, m[c].y, m[c].z) }.joined(separator: " | ")
    return "map: " + describe(r.studioSun) + "; kept: " + describe(r.studioStill) + "; light: " + rows
  }
  static func describe(_ t: MTLTexture?) -> String {
    guard let t else { return "none" }; var px = [UInt16](repeating: 0, count: t.width * t.height)
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 2, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0) }
    var hit = 0, low = UInt16.max, high = UInt16.min; for p in px where p < 65535 { hit += 1; low = min(low, p); high = max(high, p) }
    return String(format: "%d, covered %.1f %%, from %.3f to %.3f", t.width, 100 * Double(hit) / Double(px.count), Double(low) / 65535, Double(high) / 65535)
  }
}

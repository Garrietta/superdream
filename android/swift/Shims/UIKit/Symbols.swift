import CPlutoVG

/// Icon outlines from the bundled symbol font.
enum SymbolArt {
  private static let lock = NSLock()
  nonisolated(unsafe) private static var face: OpaquePointer?, known = [String: CGPath]()
  static func has(_ n: String) -> Bool { symbolMap[n] != nil }
  /// In a unit square, y down.
  private static func unit(_ n: String) -> CGPath {
    lock.withLock {
      if let p = known[n] { return p }
      if face == nil { face = plutovg_font_face_load_from_file(ReverieFonts.directory.appendingPathComponent("Symbols.ttf").path, 0) }
      let out = CGMutablePath()
      if let face, let code = symbolMap[n], let g = plutovg_path_create() {
        plutovg_font_face_get_glyph_path(face, 1000, 0, 0, code, g); let p = CGPath(raw: g); plutovg_path_destroy(g); let b = p.boundingBoxOfPath
        if !b.isNull { let k = max(b.width, b.height); out.addPath(p, transform: CGAffineTransform(a: 1 / k, b: 0, c: 0, d: 1 / k, tx: -b.minX / k, ty: -b.minY / k)) }
      }
      known[n] = out; return out
    }
  }
  static func size(_ n: String, _ points: CGFloat) -> CGSize { let b = unit(n).boundingBoxOfPath; return b.isNull ? CGSize(width: points, height: points) : CGSize(width: (b.width * points * 1.05).rounded(.up), height: (b.height * points * 1.05).rounded(.up)) }
  static func path(_ n: String, in r: CGRect, heavy: Bool) -> CGPath {
    let p = unit(n), b = p.boundingBoxOfPath; if b.isNull || b.width == 0 || b.height == 0 { return p }
    let k = min(r.width / b.width, r.height / b.height), out = CGMutablePath(); out.addPath(p, transform: CGAffineTransform(a: k, b: 0, c: 0, d: k, tx: r.midX - b.width * k / 2, ty: r.midY - b.height * k / 2)); return out
  }
}

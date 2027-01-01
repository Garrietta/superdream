// One-line text set from TrueType outlines. Apple's typefaces are not free, so an open family stands in for them.
@_exported import CoreGraphics
import CPlutoVG

public enum ReverieFonts {
  /// The folder with the bundled fonts. Set once at launch.
  nonisolated(unsafe) public static var directory = URL(fileURLWithPath: ".")
  nonisolated(unsafe) static var faces = [String: OpaquePointer]()
  static let lock = NSLock()
  static func file(_ name: String) -> String {
    let n = name.lowercased(), narrow = n.contains("condensed"), slant = n.contains("italic") || n.contains("oblique")
    let weight = n.contains("heavy") || n.contains("black") ? "ExtraBold" : n.contains("demibold") || n.contains("semibold") ? "SemiBold" : n.contains("bold") ? "Bold" : n.contains("medium") ? "Medium" : n.contains("light") ? "Light" : "Regular"
    return (narrow ? "BarlowCondensed-" : "Barlow-") + (weight == "Regular" && slant ? "Italic" : weight + (slant ? "Italic" : ""))
  }
  static func face(_ file: String) -> OpaquePointer? {
    lock.withLock {
      if let f = faces[file] { return f }
      let f = plutovg_font_face_load_from_file(directory.appendingPathComponent(file + ".ttf").path, 0); if let f { faces[file] = f }; return f
    }
  }
  /// Symbols and scripts the main family lacks.
  static let fallbacks = ["Barlow-Extra", "NotoSansSymbols2-Subset", "NotoSansSymbols-Subset"]
  static func face(for c: UInt32, in first: OpaquePointer?) -> OpaquePointer? {
    // A missing character gets the same box as one that no font has.
    func box(_ f: OpaquePointer, _ c: UInt32) -> SIMD4<Float> { var r = plutovg_rect_t(), a: Float = 0; plutovg_font_face_get_glyph_metrics(f, 100, c, &a, nil, &r); return .init(r.x, r.y, r.w, a) }
    func has(_ f: OpaquePointer) -> Bool { let b = box(f, c); return b.z > 0 && b != box(f, 0x10fffe) }
    if c <= 0x20 || c == 0xa0 { return first }; if let first, has(first) { return first }
    for n in fallbacks { if let f = face(n), has(f) { return f } }
    return first
  }
}

public final class CTFont: NSObject, @unchecked Sendable {
  public let name: String, size: CGFloat; package let matrix: CGAffineTransform; let raw: OpaquePointer?
  public let ascent, descent, leading, capHeight, xHeight: CGFloat
  public init(name: String, size: CGFloat, matrix: CGAffineTransform = .identity) {
    (self.name, self.size, self.matrix) = (name, size, matrix); raw = ReverieFonts.face(ReverieFonts.file(name))
    var a: Float = 0, d: Float = 0, g: Float = 0, h = plutovg_rect_t(), x = plutovg_rect_t()
    if let raw { plutovg_font_face_get_metrics(raw, Float(size), &a, &d, &g, nil); plutovg_font_face_get_glyph_metrics(raw, Float(size), 72, nil, nil, &h); plutovg_font_face_get_glyph_metrics(raw, Float(size), 120, nil, nil, &x) }
    (ascent, descent, leading, capHeight, xHeight) = (CGFloat(a), CGFloat(abs(d)), CGFloat(g), CGFloat(h.h), CGFloat(x.h))
  }
  public override func isEqual(_ o: Any?) -> Bool { guard let o = o as? CTFont else { return false }; return o.name == name && o.size == size }
  public override var hash: Int { var h = Hasher(); h.combine(name); h.combine(size); return h.finalize() }
  package func advance(_ c: UInt32) -> CGFloat { guard let f = ReverieFonts.face(for: c, in: raw) else { return size * 0.5 }; var a: Float = 0; plutovg_font_face_get_glyph_metrics(f, Float(size), c, &a, nil, nil); return CGFloat(a) }
  /// With y up and the origin on the baseline.
  func outline(_ c: UInt32, at x: CGFloat, into p: CGMutablePath) {
    guard let f = ReverieFonts.face(for: c, in: raw), let g = plutovg_path_create() else { return }
    plutovg_font_face_get_glyph_path(f, Float(size), 0, 0, c, g); p.addPath(CGPath(raw: g), transform: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: x, ty: 0)); plutovg_path_destroy(g)
  }
}
public func CTFontCreateWithName(_ name: CFString, _ size: CGFloat, _ matrix: UnsafePointer<CGAffineTransform>?) -> CTFont { CTFont(name: name, size: size, matrix: matrix?.pointee ?? .identity) }
public func CTFontGetAscent(_ f: CTFont) -> CGFloat { f.ascent }
public func CTFontGetDescent(_ f: CTFont) -> CGFloat { f.descent }
public func CTFontGetLeading(_ f: CTFont) -> CGFloat { f.leading }
public func CTFontGetCapHeight(_ f: CTFont) -> CGFloat { f.capHeight }
public func CTFontGetXHeight(_ f: CTFont) -> CGFloat { f.xHeight }
public func CTFontGetSize(_ f: CTFont) -> CGFloat { f.size }

public let kCTFontAttributeName: CFString = "NSFont"
public let kCTForegroundColorAttributeName: CFString = "CTForegroundColor"
public let kCTForegroundColorFromContextAttributeName: CFString = "CTForegroundColorFromContext"
public let kCTKernAttributeName: CFString = "NSKern"
public let kCTStrokeWidthAttributeName: CFString = "NSStrokeWidth"
public let kCTStrokeColorAttributeName: CFString = "CTStrokeColor"
public let kCTParagraphStyleAttributeName: CFString = "NSParagraphStyle"
public typealias CFAttributedString = NSAttributedString

/// Anything UIKit puts in an attribute turns into these here.
package protocol CTFontSource { var coreTextFont: CTFont { get } }
package protocol CGColorSource { var coreGraphicsColor: CGColor { get } }

public struct CTLineBoundsOptions: OptionSet, Sendable {
  public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }
  public static let excludeTypographicLeading = Self(rawValue: 1), excludeTypographicShifts = Self(rawValue: 2), useHangingPunctuation = Self(rawValue: 4), useGlyphPathBounds = Self(rawValue: 8), useOpticalBounds = Self(rawValue: 16)
}
public final class CTLine: @unchecked Sendable {
  struct Glyph { let code: UInt32, x: CGFloat, font: CTFont, color: CGColor?, index: Int, advance: CGFloat }
  let glyphs: [Glyph]; package let width, ascent, descent, leading: CGFloat; let length: Int; package let strike: CGColor?
  package init(_ s: NSAttributedString) {
    if s.length > 0, number(s.attribute(.init("NSStrikethrough"), at: 0, effectiveRange: nil)) > 0 { strike = (s.attribute(.init("NSStrikethroughColor"), at: 0, effectiveRange: nil) as? CGColorSource)?.coreGraphicsColor ?? .black } else { strike = nil }
    var out = [Glyph](), x: CGFloat = 0, a: CGFloat = 0, d: CGFloat = 0, l: CGFloat = 0; let text = s.string as String, units = Array(text.utf16)
    s.enumerateAttributes(in: NSRange(location: 0, length: s.length), options: []) { at, range, _ in
      let f = at[.init(kCTFontAttributeName)], font = f as? CTFont ?? (f as? CTFontSource)?.coreTextFont ?? CTFont(name: "AvenirNext-Regular", size: 12), kern = number(at[.init(kCTKernAttributeName)])
      let c = at[.init(kCTForegroundColorAttributeName)] ?? at[.init("NSColor")], color = at[.init(kCTForegroundColorFromContextAttributeName)] != nil ? nil : c as? CGColor ?? (c as? CGColorSource)?.coreGraphicsColor ?? .black
      a = max(a, font.ascent); d = max(d, font.descent); l = max(l, font.leading); var i = range.location; let end = range.location + range.length
      while i < end {
        var code = UInt32(units[i]), n = 1
        if code & 0xfc00 == 0xd800, i + 1 < units.count { code = 0x10000 + (code & 0x3ff) << 10 + UInt32(units[i + 1]) & 0x3ff; n = 2 }
        if code == 0xfe0e || code == 0xfe0f || code == 0x200d { i += n; continue }
        let w = font.advance(code) + kern; out.append(Glyph(code: code, x: x, font: font, color: color, index: i, advance: w)); x += w; i += n
      }
    }
    (glyphs, width, ascent, descent, leading, length) = (out, x, a, d, l, s.length)
  }
  /// The outlines in runs of one colour.
  func runs() -> [(CGColor?, CGMutablePath)] {
    var out = [(CGColor?, CGMutablePath)]()
    for g in glyphs { if out.isEmpty || out.last!.0 != g.color { out.append((g.color, CGMutablePath())) }; if g.code > 0x20, g.code != 0xa0 { g.font.outline(g.code, at: g.x, into: out.last!.1) } }
    return out
  }
  package func draw(_ c: CGContext) {
    let keep = c.fillRGBA; c.saveGState(); c.concatenate(c.textMatrix)
    for (color, path) in runs() { if let color { c.fillRGBA = color.rgba }; c.draw(glyphs: path) }
    c.restoreGState(); c.fillRGBA = keep; c.textPosition.x += width
  }
}
private func number(_ v: Any?) -> CGFloat { switch v { case let v as CGFloat: v; case let v as Double: CGFloat(v); case let v as Float: CGFloat(v); case let v as Int: CGFloat(v); case let v as NSNumber: CGFloat(v.doubleValue); default: 0 } }
public func CTLineCreateWithAttributedString(_ s: CFAttributedString) -> CTLine { CTLine(s) }
public func CTLineDraw(_ l: CTLine, _ c: CGContext) { l.draw(c) }
@discardableResult public func CTLineGetTypographicBounds(_ l: CTLine, _ a: UnsafeMutablePointer<CGFloat>?, _ d: UnsafeMutablePointer<CGFloat>?, _ g: UnsafeMutablePointer<CGFloat>?) -> Double { a?.pointee = l.ascent; d?.pointee = l.descent; g?.pointee = l.leading; return Double(l.width) }
public func CTLineGetBoundsWithOptions(_ l: CTLine, _ o: CTLineBoundsOptions) -> CGRect {
  guard o.contains(.useGlyphPathBounds) else { return CGRect(x: 0, y: -l.descent, width: l.width, height: l.ascent + l.descent) }
  let r = l.runs().map { $0.1.boundingBoxOfPath }.filter { !$0.isNull }; return r.dropFirst().reduce(r.first ?? .zero) { $0.union($1) }
}
public func CTLineGetOffsetForStringIndex(_ l: CTLine, _ i: CFIndex, _ second: UnsafeMutablePointer<CGFloat>?) -> CGFloat { let x = l.glyphs.first { $0.index >= i }?.x ?? l.width; second?.pointee = x; return x }
public func CTLineGetStringIndexForPosition(_ l: CTLine, _ p: CGPoint) -> CFIndex { l.glyphs.first { $0.x + $0.advance / 2 > p.x }?.index ?? l.length }
public func CTLineGetGlyphCount(_ l: CTLine) -> Int { l.glyphs.count }

public final class CTTypesetter { let s: NSAttributedString; init(_ s: NSAttributedString) { self.s = s } }
public func CTTypesetterCreateWithAttributedString(_ s: CFAttributedString) -> CTTypesetter { CTTypesetter(s) }
public func CTTypesetterSuggestLineBreak(_ t: CTTypesetter, _ start: CFIndex, _ width: Double) -> CFIndex {
  let n = t.s.length - start; if n <= 0 { return 0 }
  let l = CTLine(t.s.attributedSubstring(from: NSRange(location: start, length: n))); var gap = 0
  for (i, g) in l.glyphs.enumerated() {
    if g.code == 10 { return g.index + 1 }
    if g.code > 0x20, Double(g.x + g.advance) > width, i > 0 { return gap > 0 ? gap : g.index }
    if g.code <= 0x20 || g.code == 0x2d || g.code > 0x3000 { gap = g.index + 1 }
  }
  return n
}
public func CTTypesetterCreateLine(_ t: CTTypesetter, _ r: CFRange) -> CTLine { CTLine(t.s.attributedSubstring(from: NSRange(location: r.location, length: r.length == 0 ? t.s.length - r.location : r.length))) }

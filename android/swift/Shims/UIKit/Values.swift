@_exported import CoreText
@_exported import ImageIO
@_exported import QuartzCore

// MARK: Colour
public final class UIColor: NSObject, CGColorSource, @unchecked Sendable {
  public let cgColor: CGColor; private let pick: ((UITraitCollection) -> UIColor)?
  package var coreGraphicsColor: CGColor { cgColor }
  public init(cgColor: CGColor) { self.cgColor = cgColor; pick = nil }
  public convenience init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { self.init(cgColor: CGColor(red: red, green: green, blue: blue, alpha: alpha)) }
  public convenience init(displayP3Red r: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { self.init(red: r, green: green, blue: blue, alpha: alpha) }
  public convenience init(white: CGFloat, alpha: CGFloat) { self.init(red: white, green: white, blue: white, alpha: alpha) }
  public convenience init(hue h: CGFloat, saturation s: CGFloat, brightness v: CGFloat, alpha: CGFloat) {
    let k = (h - h.rounded(.down)) * 6, i = Int(k), f = k - CGFloat(i), p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f)); let c: (CGFloat, CGFloat, CGFloat) = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][min(5, i)]
    self.init(red: c.0, green: c.1, blue: c.2, alpha: alpha)
  }
  public init(dynamicProvider: @escaping (UITraitCollection) -> UIColor) { pick = dynamicProvider; cgColor = dynamicProvider(UITraitCollection.current).cgColor }
  public func resolvedColor(with t: UITraitCollection) -> UIColor { pick?(t) ?? self }
  public func withAlphaComponent(_ a: CGFloat) -> UIColor { UIColor(cgColor: cgColor.copy(alpha: a)!) }
  @discardableResult public func getRed(_ r: UnsafeMutablePointer<CGFloat>?, green: UnsafeMutablePointer<CGFloat>?, blue: UnsafeMutablePointer<CGFloat>?, alpha: UnsafeMutablePointer<CGFloat>?) -> Bool { let c = cgColor.components!; r?.pointee = c[0]; green?.pointee = c[1]; blue?.pointee = c[2]; alpha?.pointee = c[3]; return true }
  public func setFill() { UIGraphicsGetCurrentContext()?.setFillColor(cgColor) }
  public func setStroke() { UIGraphicsGetCurrentContext()?.setStrokeColor(cgColor) }
  public func set() { setFill(); setStroke() }
  public override func isEqual(_ o: Any?) -> Bool { (o as? UIColor)?.cgColor == cgColor }
  public override var hash: Int { cgColor.hash }
  private static func of(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> UIColor { UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a) }
  public static let black = of(0, 0, 0), white = of(255, 255, 255), clear = of(0, 0, 0, 0), gray = of(128, 128, 128), lightGray = of(170, 170, 170), darkGray = of(85, 85, 85), red = of(255, 0, 0), green = of(0, 255, 0), blue = of(0, 0, 255), yellow = of(255, 255, 0), orange = of(255, 128, 0), cyan = of(0, 255, 255)
  public static let systemRed = of(255, 59, 48), systemOrange = of(255, 149, 0), systemYellow = of(255, 204, 0), systemGreen = of(52, 199, 89), systemTeal = of(48, 176, 199), systemCyan = of(50, 173, 230), systemMint = of(0, 199, 190), systemBrown = of(162, 132, 94), systemBlue = of(0, 122, 255), systemIndigo = of(88, 86, 214), systemPurple = of(175, 82, 222), systemPink = of(255, 45, 85), systemGray = of(142, 142, 147), tintColor = systemBlue
  public static let label = of(0, 0, 0), secondaryLabel = of(60, 60, 67, 0.6), systemBackground = of(255, 255, 255), secondarySystemBackground = of(242, 242, 247), separator = of(60, 60, 67, 0.29)
}

// MARK: Font
public struct UIFontDescriptor: Sendable {
  public enum SystemDesign: Sendable { case `default`, rounded, serif, monospaced }
  public struct SymbolicTraits: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let traitItalic = Self(rawValue: 1), traitBold = Self(rawValue: 2), traitCondensed = Self(rawValue: 64) }
  var name: String, size: CGFloat
  public func withDesign(_ d: SystemDesign) -> UIFontDescriptor? { self }
  public func withSymbolicTraits(_ t: SymbolicTraits) -> UIFontDescriptor? { var d = self; if t.contains(.traitBold) { d.name += "-Bold" }; if t.contains(.traitItalic) { d.name += "Italic" }; if t.contains(.traitCondensed) { d.name = "Condensed" + d.name }; return d }
}
public final class UIFont: NSObject, CTFontSource, @unchecked Sendable {
  public struct Weight: Hashable, Sendable { public let rawValue: CGFloat; public init(rawValue: CGFloat) { self.rawValue = rawValue }; public init(_ r: CGFloat) { rawValue = r }; public static let ultraLight = Self(-0.8), thin = Self(-0.6), light = Self(-0.4), regular = Self(0), medium = Self(0.23), semibold = Self(0.3), bold = Self(0.4), heavy = Self(0.56), black = Self(0.62) }
  public struct TextStyle: Hashable, Sendable { let size: CGFloat; public static let largeTitle = Self(size: 34), title1 = Self(size: 28), title2 = Self(size: 22), title3 = Self(size: 20), headline = Self(size: 17), body = Self(size: 17), callout = Self(size: 16), subheadline = Self(size: 15), footnote = Self(size: 13), caption1 = Self(size: 12), caption2 = Self(size: 11) }
  package let ct: CTFont; package var coreTextFont: CTFont { ct }
  private init(ct: CTFont) { self.ct = ct }
  public convenience init?(name: String, size: CGFloat) { self.init(ct: CTFont(name: name, size: size)) }
  public convenience init(descriptor: UIFontDescriptor, size: CGFloat) { self.init(ct: CTFont(name: descriptor.name, size: size == 0 ? descriptor.size : size)) }
  private static func word(_ w: Weight) -> String { w.rawValue >= 0.5 ? "Heavy" : w.rawValue >= 0.35 ? "Bold" : w.rawValue >= 0.27 ? "DemiBold" : w.rawValue >= 0.1 ? "Medium" : w.rawValue <= -0.3 ? "Light" : "Regular" }
  public static func systemFont(ofSize s: CGFloat, weight: Weight = .regular) -> UIFont { UIFont(ct: CTFont(name: "System-" + word(weight), size: s)) }
  public static func boldSystemFont(ofSize s: CGFloat) -> UIFont { systemFont(ofSize: s, weight: .bold) }
  public static func italicSystemFont(ofSize s: CGFloat) -> UIFont { UIFont(ct: CTFont(name: "System-Italic", size: s)) }
  public static func monospacedDigitSystemFont(ofSize s: CGFloat, weight: Weight) -> UIFont { systemFont(ofSize: s, weight: weight) }
  public static func monospacedSystemFont(ofSize s: CGFloat, weight: Weight) -> UIFont { systemFont(ofSize: s, weight: weight) }
  public static func preferredFont(forTextStyle t: TextStyle) -> UIFont { systemFont(ofSize: t.size, weight: t == .headline ? .semibold : .regular) }
  public var ctFont: CTFont { ct }
  public var pointSize: CGFloat { ct.size }; public var fontName: String { ct.name }; public var familyName: String { ct.name }
  public var ascender: CGFloat { ct.ascent }; public var descender: CGFloat { -ct.descent }; public var lineHeight: CGFloat { ct.ascent + ct.descent + ct.leading }; public var leading: CGFloat { ct.leading }; public var capHeight: CGFloat { ct.capHeight }; public var xHeight: CGFloat { ct.xHeight }
  public func withSize(_ s: CGFloat) -> UIFont { UIFont(ct: CTFont(name: ct.name, size: s)) }
  public var fontDescriptor: UIFontDescriptor { UIFontDescriptor(name: ct.name, size: ct.size) }
  public override func isEqual(_ o: Any?) -> Bool { (o as? UIFont)?.ct.isEqual(ct) ?? false }
  public override var hash: Int { ct.hash }
}
public final class UIFontMetrics: Sendable {
  public static let `default` = UIFontMetrics(forTextStyle: .body); public init(forTextStyle: UIFont.TextStyle) {}
  private var k: CGFloat { UITraitCollection.textScale }
  public func scaledFont(for f: UIFont) -> UIFont { k == 1 ? f : f.withSize(f.pointSize * k) }
  public func scaledFont(for f: UIFont, maximumPointSize m: CGFloat) -> UIFont { f.withSize(min(m, f.pointSize * k)) }
  public func scaledFont(for f: UIFont, maximumPointSize m: CGFloat, compatibleWith: UITraitCollection?) -> UIFont { scaledFont(for: f, maximumPointSize: m) }
  public func scaledValue(for v: CGFloat) -> CGFloat { v * k }
  public func scaledValue(for v: CGFloat, compatibleWith: UITraitCollection?) -> CGFloat { v * k }
}
extension NSAttributedString.Key { public static let font = Self("NSFont"), foregroundColor = Self("NSColor"), kern = Self("NSKern"), paragraphStyle = Self("NSParagraphStyle"), backgroundColor = Self("NSBackgroundColor"), strokeColor = Self("NSStrokeColor"), strokeWidth = Self("NSStrokeWidth"), baselineOffset = Self("NSBaselineOffset"), underlineStyle = Self("NSUnderline"), shadow = Self("NSShadow") }
public enum NSTextAlignment: Int, Sendable { case left = 0, center, right, justified, natural }
public enum NSLineBreakMode: Int, Sendable { case byWordWrapping = 0, byCharWrapping, byClipping, byTruncatingHead, byTruncatingTail, byTruncatingMiddle }
public struct NSUnderlineStyle: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let single = Self(rawValue: 1) }
public class NSParagraphStyle: NSObject { public var alignment = NSTextAlignment.natural, lineSpacing: CGFloat = 0, lineBreakMode = NSLineBreakMode.byWordWrapping, lineHeightMultiple: CGFloat = 0, minimumLineHeight: CGFloat = 0, maximumLineHeight: CGFloat = 0, paragraphSpacing: CGFloat = 0 }
public final class NSMutableParagraphStyle: NSParagraphStyle {}
public struct NSStringDrawingOptions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let usesLineFragmentOrigin = Self(rawValue: 1), usesFontLeading = Self(rawValue: 2), truncatesLastVisibleLine = Self(rawValue: 32) }

/// Wrapped text, top down.
struct TextBlock {
  var lines = [(CTLine, CGFloat)](), size = CGSize.zero   // Baselines from the top
  let align: NSTextAlignment
  init(_ s: NSAttributedString, width: CGFloat, limit: Int = 0, align: NSTextAlignment = .natural, spacing: CGFloat = 0, breaks: Bool = true) {
    var spacing = spacing, align = align; if s.length > 0, let p = s.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle { spacing = p.lineSpacing; if p.alignment != .natural { align = p.alignment } }
    self.align = align; var at = 0, y: CGFloat = 0, w: CGFloat = 0; let setter = CTTypesetterCreateWithAttributedString(s)
    while at < s.length {
      var n = breaks ? CTTypesetterSuggestLineBreak(setter, at, Double(width)) : s.length; if n <= 0 { n = 1 }; let last = limit > 0 && lines.count == limit - 1; if last { n = s.length - at }
      var line = CTLine(s.attributedSubstring(from: NSRange(location: at, length: min(n, s.length - at))).trimmed)
      if last || !breaks, line.width > width + 0.5 { line = Self.shorten(s.attributedSubstring(from: NSRange(location: at, length: s.length - at)), width) }
      if !lines.isEmpty { y += spacing }; lines.append((line, y + line.ascent)); y += line.ascent + line.descent + line.leading; w = max(w, line.width); at += n
    }
    size = CGSize(width: w.rounded(.up), height: y.rounded(.up))
  }
  static func shorten(_ s: NSAttributedString, _ width: CGFloat) -> CTLine {
    var n = s.length; while n > 1 { n -= 1; let m = NSMutableAttributedString(attributedString: s.attributedSubstring(from: NSRange(location: 0, length: n)).trimmed); m.append(NSAttributedString(string: "…", attributes: s.attributes(at: 0, effectiveRange: nil))); let l = CTLine(m); if l.width <= width { return l } }; return CTLine(s)
  }
  func draw(_ c: CGContext, in r: CGRect) {
    for (l, y) in lines { let x = align == .center ? r.midX - l.width / 2 : align == .right ? r.maxX - l.width : r.minX; c.saveGState(); c.translateBy(x: x, y: r.minY + y); c.scaleBy(x: 1, y: -1); let t = c.textMatrix; c.textMatrix = .identity; CTLineDraw(l, c); c.textMatrix = t; if let s = l.strike { c.setStrokeColor(s); c.setLineWidth(max(1, l.ascent * 0.07)); c.strokeLineSegments(between: [CGPoint(x: 0, y: l.ascent * 0.3), CGPoint(x: l.width, y: l.ascent * 0.3)]) }; c.restoreGState() }
  }
}
extension NSAttributedString {
  var trimmed: NSAttributedString { var n = length; let u = Array((string as String).utf16); while n > 0, u[n - 1] == 32 || u[n - 1] == 10 { n -= 1 }; return n == length ? self : attributedSubstring(from: NSRange(location: 0, length: n)) }
  public func size() -> CGSize { TextBlock(self, width: 1e6).size }
  public func draw(at p: CGPoint) { if let c = UIGraphicsGetCurrentContext() { TextBlock(self, width: 1e6).draw(c, in: CGRect(origin: p, size: .zero)) } }
  public func draw(in r: CGRect) { if let c = UIGraphicsGetCurrentContext() { TextBlock(self, width: r.width).draw(c, in: r) } }
  public func draw(with r: CGRect, options: NSStringDrawingOptions, context: Any?) { draw(in: r) }
  public func boundingRect(with s: CGSize, options: NSStringDrawingOptions, context: Any?) -> CGRect { CGRect(origin: .zero, size: TextBlock(self, width: s.width <= 0 ? 1e6 : s.width).size) }
}
extension String {
  public func size(withAttributes a: [NSAttributedString.Key: Any]?) -> CGSize { NSAttributedString(string: self, attributes: a).size() }
  public func draw(at p: CGPoint, withAttributes a: [NSAttributedString.Key: Any]?) { NSAttributedString(string: self, attributes: a).draw(at: p) }
  public func draw(in r: CGRect, withAttributes a: [NSAttributedString.Key: Any]?) { NSAttributedString(string: self, attributes: a).draw(in: r) }
  public func boundingRect(with s: CGSize, options: NSStringDrawingOptions, attributes a: [NSAttributedString.Key: Any]?, context: Any?) -> CGRect { NSAttributedString(string: self, attributes: a).boundingRect(with: s, options: options, context: context) }
}

extension NSString {
  public func size(withAttributes a: [NSAttributedString.Key: Any]?) -> CGSize { NSAttributedString(string: "\(self)", attributes: a).size() }
  public func draw(at p: CGPoint, withAttributes a: [NSAttributedString.Key: Any]?) { NSAttributedString(string: "\(self)", attributes: a).draw(at: p) }
  public func draw(in r: CGRect, withAttributes a: [NSAttributedString.Key: Any]?) { NSAttributedString(string: "\(self)", attributes: a).draw(in: r) }
  public func boundingRect(with s: CGSize, options: NSStringDrawingOptions, attributes a: [NSAttributedString.Key: Any]?, context: Any?) -> CGRect { NSAttributedString(string: "\(self)", attributes: a).boundingRect(with: s, options: options, context: context) }
}
extension NSAttributedString.Key { public static let strikethroughStyle = Self("NSStrikethrough"), strikethroughColor = Self("NSStrikethroughColor") }

// MARK: Geometry
@frozen public struct UIEdgeInsets: Equatable, Sendable { public var top, left, bottom, right: CGFloat; public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) { (self.top, self.left, self.bottom, self.right) = (top, left, bottom, right) }; public static let zero = UIEdgeInsets() }
@frozen public struct NSDirectionalEdgeInsets: Equatable, Sendable { public var top, leading, bottom, trailing: CGFloat; public init(top: CGFloat = 0, leading: CGFloat = 0, bottom: CGFloat = 0, trailing: CGFloat = 0) { (self.top, self.leading, self.bottom, self.trailing) = (top, leading, bottom, trailing) }; public static let zero = NSDirectionalEdgeInsets() }
@frozen public struct UIOffset: Equatable, Sendable { public var horizontal, vertical: CGFloat; public init(horizontal: CGFloat = 0, vertical: CGFloat = 0) { (self.horizontal, self.vertical) = (horizontal, vertical) } }
extension CGRect { public func inset(by i: UIEdgeInsets) -> CGRect { CGRect(x: minX + i.left, y: minY + i.top, width: width - i.left - i.right, height: height - i.top - i.bottom) } }
extension NSValue { public convenience init(cgPoint: CGPoint) { var p = cgPoint; self.init(bytes: &p, objCType: "{CGPoint=dd}") }; public var cgPointValue: CGPoint { var p = CGPoint.zero; getValue(&p); return p } }
public struct UIRectEdge: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let top = Self(rawValue: 1), left = Self(rawValue: 2), bottom = Self(rawValue: 4), right = Self(rawValue: 8), all = Self(rawValue: 15) }
public struct UIRectCorner: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let topLeft = Self(rawValue: 1), topRight = Self(rawValue: 2), bottomLeft = Self(rawValue: 4), bottomRight = Self(rawValue: 8), allCorners = Self(rawValue: 15) }

// MARK: Path
public final class UIBezierPath: NSObject, @unchecked Sendable {
  private var path: CGMutablePath
  public var cgPath: CGPath { get { path } set { path = newValue.mutableCopy()! } }
  public var lineWidth: CGFloat = 1, lineCapStyle = CGLineCap.butt, lineJoinStyle = CGLineJoin.miter, miterLimit: CGFloat = 10, usesEvenOddFillRule = false; private var dash: (CGFloat, [CGFloat]) = (0, [])
  public override init() { path = CGMutablePath() }
  public convenience init(cgPath: CGPath) { self.init(); self.cgPath = cgPath }
  public convenience init(rect: CGRect) { self.init(); path.addRect(rect) }
  public convenience init(ovalIn r: CGRect) { self.init(); path.addEllipse(in: r) }
  public convenience init(roundedRect r: CGRect, cornerRadius: CGFloat) { self.init(); path.addRoundedRect(in: r, cornerWidth: cornerRadius, cornerHeight: cornerRadius) }
  public convenience init(roundedRect r: CGRect, byRoundingCorners c: UIRectCorner, cornerRadii s: CGSize) {
    self.init(); let k = min(s.width, r.width / 2, r.height / 2); path.move(to: CGPoint(x: r.midX, y: r.minY))
    func turn(_ on: Bool, _ a: CGPoint, _ b: CGPoint) { if on { path.addArc(tangent1End: a, tangent2End: b, radius: k) } else { path.addLine(to: a) } }
    turn(c.contains(.topRight), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY)); turn(c.contains(.bottomRight), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)); turn(c.contains(.bottomLeft), CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.minY)); turn(c.contains(.topLeft), CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY)); path.closeSubpath()
  }
  public convenience init(arcCenter c: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool) { self.init(); addArc(withCenter: c, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: clockwise) }
  public func move(to p: CGPoint) { path.move(to: p) }
  public func addLine(to p: CGPoint) { path.addLine(to: p) }
  public func addCurve(to p: CGPoint, controlPoint1 a: CGPoint, controlPoint2 b: CGPoint) { path.addCurve(to: p, control1: a, control2: b) }
  public func addQuadCurve(to p: CGPoint, controlPoint c: CGPoint) { path.addQuadCurve(to: p, control: c) }
  public func addArc(withCenter c: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool) { path.addArc(center: c, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: !clockwise) }
  public func append(_ p: UIBezierPath) { path.addPath(p.path) }
  public func close() { path.closeSubpath() }
  public func removeAllPoints() { path = CGMutablePath() }
  public func apply(_ t: CGAffineTransform) { var t = t; path = path.copy(using: &t) as! CGMutablePath }
  public var bounds: CGRect { let b = path.boundingBoxOfPath; return b.isNull ? .zero : b }
  public var isEmpty: Bool { path.isEmpty }; public var currentPoint: CGPoint { path.currentPoint }
  public func contains(_ p: CGPoint) -> Bool { path.contains(p, using: usesEvenOddFillRule ? .evenOdd : .winding) }
  public func reversing() -> UIBezierPath { let b = UIBezierPath(); for ring in path.flattened(16) { let r = Array(ring.reversed()); b.path.addLines(between: r); b.path.closeSubpath() }; return b }
  public func setLineDash(_ p: UnsafePointer<CGFloat>?, count: Int, phase: CGFloat) { dash = (phase, p.map { q in (0..<count).map { q[$0] } } ?? []) }
  public func fill() { UIGraphicsGetCurrentContext()?.draw(path, usesEvenOddFillRule ? .eoFill : .fill) }
  public func stroke() { guard let c = UIGraphicsGetCurrentContext() else { return }; c.saveGState(); c.setLineWidth(lineWidth); c.setLineCap(lineCapStyle); c.setLineJoin(lineJoinStyle); c.setMiterLimit(miterLimit); c.setLineDash(phase: dash.0, lengths: dash.1); c.draw(path, .stroke); c.restoreGState() }
  public func fill(with m: CGBlendMode, alpha: CGFloat) { guard let c = UIGraphicsGetCurrentContext() else { return }; c.saveGState(); c.setBlendMode(m); c.setAlpha(alpha); fill(); c.restoreGState() }
  public func addClip() { UIGraphicsGetCurrentContext()?.clip(path, usesEvenOddFillRule ? .evenOdd : .winding) }
}

// MARK: Drawing
private final class ContextStack: @unchecked Sendable { var items = [CGContext]() }
private let contextKey = { var k = pthread_key_t(); pthread_key_create(&k, { Unmanaged<ContextStack>.fromOpaque($0!).release() }); return k }()
private var contexts: ContextStack { if let p = pthread_getspecific(contextKey) { return Unmanaged<ContextStack>.fromOpaque(p).takeUnretainedValue() }; let s = ContextStack(); pthread_setspecific(contextKey, Unmanaged.passRetained(s).toOpaque()); return s }
public func UIGraphicsGetCurrentContext() -> CGContext? { contexts.items.last }
public func UIGraphicsPushContext(_ c: CGContext) { contexts.items.append(c) }
public func UIGraphicsPopContext() { _ = contexts.items.popLast() }
public func UIRectFill(_ r: CGRect) { UIGraphicsGetCurrentContext()?.fill(r) }
public func UIRectClip(_ r: CGRect) { UIGraphicsGetCurrentContext()?.clip(to: r) }
public final class UIGraphicsImageRendererFormat: @unchecked Sendable { public var scale: CGFloat, opaque = false, preferredRange = Range.standard; public enum Range: Sendable { case automatic, extended, standard }; public init() { scale = UIScreen.density }; public static func `default`() -> UIGraphicsImageRendererFormat { .init() }; public static func preferred() -> UIGraphicsImageRendererFormat { .init() } }
public final class UIGraphicsImageRendererContext { public let cgContext: CGContext, format: UIGraphicsImageRendererFormat; let size: CGSize; init(_ c: CGContext, _ f: UIGraphicsImageRendererFormat, _ s: CGSize) { (cgContext, format, size) = (c, f, s) }; public func fill(_ r: CGRect) { cgContext.fill(r) }; public func clip(to r: CGRect) { cgContext.clip(to: r) }; public var currentImage: UIImage { UIImage(cgImage: cgContext.makeImage()!, scale: format.scale, orientation: .up) } }
public final class UIGraphicsImageRenderer {
  let bounds: CGRect, format: UIGraphicsImageRendererFormat
  public init(size: CGSize, format: UIGraphicsImageRendererFormat = .init()) { (bounds, self.format) = (CGRect(origin: .zero, size: size), format) }
  public init(bounds: CGRect, format: UIGraphicsImageRendererFormat = .init()) { (self.bounds, self.format) = (bounds, format) }
  public func image(actions: (UIGraphicsImageRendererContext) -> Void) -> UIImage { let c = CGContext(size: bounds.size, scale: format.scale, opaque: format.opaque); c.translateBy(x: -bounds.minX, y: -bounds.minY); UIGraphicsPushContext(c); let r = UIGraphicsImageRendererContext(c, format, bounds.size); actions(r); UIGraphicsPopContext(); return r.currentImage }
}

// MARK: Image
public final class UIImage: NSObject, @unchecked Sendable {
  public enum Orientation: Int, Sendable { case up = 0, down, left, right, upMirrored, downMirrored, leftMirrored, rightMirrored }
  public enum RenderingMode: Int, Sendable { case automatic = 0, alwaysOriginal, alwaysTemplate }
  public enum ResizingMode: Int, Sendable { case tile = 0, stretch }
  public enum SymbolScale: Int, Sendable { case `default` = -1, unspecified = 0, small, medium, large }
  public enum SymbolWeight: Int, Sendable { case unspecified = 0, ultraLight, thin, light, regular, medium, semibold, bold, heavy, black }
  public final class SymbolConfiguration: @unchecked Sendable {
    var size: CGFloat?, heavy: Bool?, palette: [UIColor]?
    public init(pointSize: CGFloat, weight: SymbolWeight = .regular, scale: SymbolScale = .default) { size = pointSize; heavy = weight.rawValue >= 6 }
    public init(weight: SymbolWeight) { heavy = weight.rawValue >= 6 }; public init(scale: SymbolScale) {}; public init(font: UIFont, scale: SymbolScale = .default) { size = font.pointSize }; public init(textStyle: UIFont.TextStyle, scale: SymbolScale = .default) { size = textStyle.size }
    public init(paletteColors: [UIColor]) { palette = paletteColors }; public init(hierarchicalColor c: UIColor) { palette = [c] }
    public func applying(_ o: SymbolConfiguration) -> SymbolConfiguration { let r = SymbolConfiguration(scale: .default); (r.size, r.heavy, r.palette) = (o.size ?? size, o.heavy ?? heavy, o.palette ?? palette); return r }
  }
  /// Symbols are kept as outlines and drawn at any size.
  let bitmap: CGImage?, symbol: String?; var config: SymbolConfiguration?; public private(set) var renderingMode = RenderingMode.automatic; public private(set) var scale: CGFloat; var tint: UIColor?; public var accessibilityLabel: String?
  private var drawn: CGImage?; public let imageOrientation = Orientation.up; public private(set) var capInsets = UIEdgeInsets.zero
  private init(bitmap: CGImage?, symbol: String?, config: SymbolConfiguration?, scale: CGFloat) { (self.bitmap, self.symbol, self.config, self.scale) = (bitmap, symbol, config, scale) }
  public convenience override init() { self.init(bitmap: nil, symbol: nil, config: nil, scale: 1) }
  public convenience init(cgImage: CGImage) { self.init(bitmap: cgImage, symbol: nil, config: nil, scale: 1) }
  public convenience init(cgImage: CGImage, scale: CGFloat, orientation: Orientation) { self.init(bitmap: cgImage, symbol: nil, config: nil, scale: scale) }
  public convenience init?(systemName n: String) { self.init(systemName: n, withConfiguration: nil) }
  public convenience init?(systemName n: String, withConfiguration c: SymbolConfiguration?) { guard SymbolArt.has(n) else { NSLog("No symbol %@", n); return nil }; self.init(bitmap: nil, symbol: n, config: c, scale: UIScreen.density) }
  public convenience init?(named: String) { nil }
  public convenience init?(data: Data) { self.init(data: data, scale: 1) }
  public convenience init?(data: Data, scale: CGFloat) { guard let i = CGImageSourceCreateWithData(data, nil).flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) else { return nil }; self.init(bitmap: i, symbol: nil, config: nil, scale: scale) }
  public convenience init?(contentsOfFile p: String) { guard let d = try? Data(contentsOf: URL(fileURLWithPath: p)) else { return nil }; self.init(data: d) }
  private var side: CGFloat { config?.size ?? 17 }
  public var size: CGSize { bitmap.map { CGSize(width: CGFloat($0.width) / scale, height: CGFloat($0.height) / scale) } ?? symbol.map { SymbolArt.size($0, side) } ?? .zero }
  public var isSymbolImage: Bool { symbol != nil }
  public var cgImage: CGImage? { if let bitmap { return bitmap }; guard symbol != nil else { return nil }; if drawn == nil { let s = size, c = CGContext(size: s, scale: scale); UIGraphicsPushContext(c); draw(in: CGRect(origin: .zero, size: s)); UIGraphicsPopContext(); drawn = c.makeImage() }; return drawn }
  private func copied() -> UIImage { let i = UIImage(bitmap: bitmap, symbol: symbol, config: config, scale: scale); (i.renderingMode, i.tint, i.capInsets) = (renderingMode, tint, capInsets); return i }
  public func withRenderingMode(_ m: RenderingMode) -> UIImage { let i = copied(); i.renderingMode = m; return i }
  public func withTintColor(_ c: UIColor) -> UIImage { let i = copied(); i.tint = c; return i }
  public func withTintColor(_ c: UIColor, renderingMode: RenderingMode) -> UIImage { let i = withTintColor(c); i.renderingMode = renderingMode; return i }
  public func withConfiguration(_ c: SymbolConfiguration) -> UIImage { let i = copied(); i.config = config?.applying(c) ?? c; return i }
  public func applyingSymbolConfiguration(_ c: SymbolConfiguration) -> UIImage? { withConfiguration(c) }
  public func resizableImage(withCapInsets i: UIEdgeInsets, resizingMode: ResizingMode = .stretch) -> UIImage { let m = copied(); m.capInsets = i; return m }
  public func pngData() -> Data? { cgImage?.pngData() }
  public func preparingForDisplay() -> UIImage? { self }
  public func draw(at p: CGPoint) { draw(in: CGRect(origin: p, size: size)) }
  public func draw(in r: CGRect) { draw(in: r, blendMode: .normal, alpha: 1) }
  public func draw(in r: CGRect, blendMode: CGBlendMode, alpha: CGFloat) { draw(in: r, tint: tint, blendMode, alpha) }
  func draw(in r: CGRect, tint color: UIColor?, _ mode: CGBlendMode = .normal, _ alpha: CGFloat = 1) {
    guard let c = UIGraphicsGetCurrentContext() else { return }; c.saveGState(); defer { c.restoreGState() }; c.setBlendMode(mode); c.setAlpha(alpha)
    if let symbol { c.setFillColor((color ?? config?.palette?.first ?? .black).cgColor); c.draw(SymbolArt.path(symbol, in: r, heavy: config?.heavy ?? false), .eoFill); return }
    guard let bitmap else { return }
    func put() { c.translateBy(x: r.minX, y: r.maxY); c.scaleBy(x: 1, y: -1); c.draw(bitmap, in: CGRect(x: 0, y: 0, width: r.width, height: r.height)) }
    if let color, renderingMode == .alwaysTemplate { c.beginTransparencyLayer(auxiliaryInfo: nil); c.saveGState(); put(); c.restoreGState(); c.setBlendMode(.sourceIn); c.setFillColor(color.cgColor); c.fill(r); c.endTransparencyLayer() } else { put() }
  }
}

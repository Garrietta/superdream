// CGContext over PlutoVG. Red and blue trade places on the way in, so memory holds RGBA like the textures do.
import CPlutoVG

public enum CGBlendMode: Int32, Sendable {
  case normal = 0, multiply, screen, overlay, darken, lighten, colorDodge, colorBurn, softLight, hardLight, difference, exclusion, hue, saturation, color, luminosity, clear, copy, sourceIn, sourceOut, sourceAtop, destinationOver, destinationIn, destinationOut, destinationAtop, xor, plusDarker, plusLighter
  var direct: plutovg_operator_t? {
    switch self {
    case .normal: PLUTOVG_OPERATOR_SRC_OVER; case .clear: PLUTOVG_OPERATOR_CLEAR; case .copy: PLUTOVG_OPERATOR_SRC; case .sourceIn: PLUTOVG_OPERATOR_SRC_IN; case .sourceOut: PLUTOVG_OPERATOR_SRC_OUT; case .sourceAtop: PLUTOVG_OPERATOR_SRC_ATOP
    case .destinationOver: PLUTOVG_OPERATOR_DST_OVER; case .destinationIn: PLUTOVG_OPERATOR_DST_IN; case .destinationOut: PLUTOVG_OPERATOR_DST_OUT; case .destinationAtop: PLUTOVG_OPERATOR_DST_ATOP; case .xor: PLUTOVG_OPERATOR_XOR
    default: nil
    }
  }
}
public enum CGInterpolationQuality: Int32, Sendable { case `default` = 0, none, low, high, medium }
public enum CGTextDrawingMode: Int32, Sendable { case fill = 0, stroke, fillStroke, invisible, fillClip, strokeClip, fillStrokeClip, clip }

private final class Layer {
  let surface: OpaquePointer, canvas: OpaquePointer, width: Int, height: Int
  init(_ w: Int, _ h: Int) { (width, height) = (w, h); surface = plutovg_surface_create(Int32(w), Int32(h)); canvas = plutovg_canvas_create(surface) }
  init(_ p: UnsafeMutableRawPointer, _ w: Int, _ h: Int, _ stride: Int) { (width, height) = (w, h); surface = plutovg_surface_create_for_data(p.assumingMemoryBound(to: UInt8.self), Int32(w), Int32(h), Int32(stride)); canvas = plutovg_canvas_create(surface) }
  deinit { plutovg_canvas_destroy(canvas); plutovg_surface_destroy(surface) }
  var data: UnsafeMutablePointer<UInt8> { plutovg_surface_get_data(surface) }
  var stride: Int { Int(plutovg_surface_get_stride(surface)) }
}
private func matrix(_ t: CGAffineTransform) -> plutovg_matrix_t { plutovg_matrix_t(a: Float(t.a), b: Float(t.b), c: Float(t.c), d: Float(t.d), e: Float(t.tx), f: Float(t.ty)) }

public final class CGContext: @unchecked Sendable {
  private struct State {
    var ctm: CGAffineTransform, fill = SIMD4<Double>(0, 0, 0, 1), stroke = SIMD4<Double>(0, 0, 0, 1), width: CGFloat = 1, cap = CGLineCap.butt, join = CGLineJoin.miter, miter: CGFloat = 10, dash = [CGFloat](), phase: CGFloat = 0
    var alpha: CGFloat = 1, shadow: (offset: CGSize, blur: CGFloat, color: SIMD4<Double>)?, blend = CGBlendMode.normal, quality = CGInterpolationQuality.default, mode = CGTextDrawingMode.fill, mask: [UInt8]?
  }
  public let width, height: Int
  private let bgra: Bool, gray: Bool
  private var layers: [Layer], held = [(State, [State])](), state: State, saved = [State](), grayBytes: UnsafeMutablePointer<UInt8>?
  private var path = CGMutablePath()
  package let base: CGAffineTransform
  /// How many pixels one shadow unit covers, and which way is down.
  private let unit: CGSize
  public var textMatrix = CGAffineTransform.identity
  public var textPosition: CGPoint { get { CGPoint(x: textMatrix.tx, y: textMatrix.ty) } set { textMatrix.tx = newValue.x; textMatrix.ty = newValue.y } }

  public init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {
    guard width > 0, height > 0, bitsPerComponent == 8 else { return nil }
    (self.width, self.height) = (width, height); gray = space.numberOfComponents == 1; bgra = bitmapInfo & 0x7000 == 2 << 12
    if let data, !gray { layers = [Layer(data, width, height, bytesPerRow == 0 ? width * 4 : bytesPerRow)] } else { layers = [Layer(width, height)] }
    base = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: CGFloat(height)); unit = CGSize(width: 1, height: -1); state = State(ctm: base)
  }
  /// Top left origin in points, the way UIKit hands them out.
  package init(size: CGSize, scale: CGFloat, opaque: Bool = false) {
    width = max(1, Int((size.width * scale).rounded(.up))); height = max(1, Int((size.height * scale).rounded(.up))); (gray, bgra) = (false, false)
    layers = [Layer(width, height)]; base = CGAffineTransform(scaleX: scale, y: scale); unit = CGSize(width: scale, height: scale); state = State(ctm: base)
    if opaque { var c = plutovg_color_t(r: 0, g: 0, b: 0, a: 1); plutovg_surface_clear(layers[0].surface, &c) }
  }
  deinit { grayBytes?.deallocate() }
  private var top: Layer { layers[layers.count - 1] }
  public var bytesPerRow: Int { gray ? width : layers[0].stride }
  public var data: UnsafeMutableRawPointer? {
    guard gray else { return UnsafeMutableRawPointer(layers[0].data) }
    let g = grayBytes ?? .allocate(capacity: width * height), p = layers[0].data, s = layers[0].stride; grayBytes = g
    for y in 0..<height { for x in 0..<width { let q = p + y * s + x * 4; g[y * width + x] = UInt8((Int(q[0]) * 54 + Int(q[1]) * 183 + Int(q[2]) * 19) >> 8) } }
    return UnsafeMutableRawPointer(g)
  }
  public func makeImage() -> CGImage? {
    let l = layers[0]; var out = [UInt8](repeating: 0, count: width * height * 4)
    out.withUnsafeMutableBytes { to in for y in 0..<height { memcpy(to.baseAddress! + y * width * 4, l.data + y * l.stride, width * 4) } }
    if bgra { for i in stride(from: 0, to: out.count, by: 4) { out.swapAt(i, i + 2) } }
    return CGImage(width: width, height: height, pixels: out)
  }
  public func flush() {}

  // MARK: State
  public func saveGState() { saved.append(state); plutovg_canvas_save(top.canvas) }
  public func restoreGState() { guard let s = saved.popLast() else { return }; state = s; plutovg_canvas_restore(top.canvas) }
  public var ctm: CGAffineTransform { state.ctm }
  public func concatenate(_ t: CGAffineTransform) { state.ctm = t.concatenating(state.ctm) }
  public func translateBy(x: CGFloat, y: CGFloat) { concatenate(.init(translationX: x, y: y)) }
  public func scaleBy(x: CGFloat, y: CGFloat) { concatenate(.init(scaleX: x, y: y)) }
  public func rotate(by r: CGFloat) { concatenate(.init(rotationAngle: r)) }
  public func setFillColor(_ c: CGColor) { state.fill = c.rgba }
  public func setStrokeColor(_ c: CGColor) { state.stroke = c.rgba }
  public func setFillColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { state.fill = .init(Double(red), Double(green), Double(blue), Double(alpha)) }
  public func setStrokeColor(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { state.stroke = .init(Double(red), Double(green), Double(blue), Double(alpha)) }
  public func setFillColor(gray: CGFloat, alpha: CGFloat) { setFillColor(red: gray, green: gray, blue: gray, alpha: alpha) }
  public func setStrokeColor(gray: CGFloat, alpha: CGFloat) { setStrokeColor(red: gray, green: gray, blue: gray, alpha: alpha) }
  package var fillRGBA: SIMD4<Double> { get { state.fill } set { state.fill = newValue } }
  public func setLineWidth(_ w: CGFloat) { state.width = w }
  public func setLineCap(_ c: CGLineCap) { state.cap = c }
  public func setLineJoin(_ j: CGLineJoin) { state.join = j }
  public func setMiterLimit(_ m: CGFloat) { state.miter = m }
  public func setLineDash(phase: CGFloat, lengths: [CGFloat]) { (state.phase, state.dash) = (phase, lengths) }
  public func setAlpha(_ a: CGFloat) { state.alpha = a }
  public func setBlendMode(_ m: CGBlendMode) { state.blend = m }
  public func setShouldAntialias(_ b: Bool) {}
  public func setAllowsAntialiasing(_ b: Bool) {}
  public func setShouldSmoothFonts(_ b: Bool) {}
  public func setTextDrawingMode(_ m: CGTextDrawingMode) { state.mode = m }
  public var interpolationQuality: CGInterpolationQuality { get { state.quality } set { state.quality = newValue } }
  public func setShadow(offset: CGSize, blur: CGFloat, color: CGColor?) { state.shadow = color.map { (offset, blur, $0.rgba) } }
  public func setShadow(offset: CGSize, blur: CGFloat) { state.shadow = (offset, blur, .init(0, 0, 0, 1 / 3)) }

  // MARK: Path
  public func beginPath() { path = CGMutablePath() }
  public func move(to p: CGPoint) { path.move(to: p) }
  public func addLine(to p: CGPoint) { path.addLine(to: p) }
  public func addLines(between p: [CGPoint]) { path.addLines(between: p) }
  public func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint) { path.addCurve(to: p, control1: control1, control2: control2) }
  public func addQuadCurve(to p: CGPoint, control: CGPoint) { path.addQuadCurve(to: p, control: control) }
  public func addRect(_ r: CGRect) { path.addRect(r) }
  public func addRects(_ r: [CGRect]) { path.addRects(r) }
  public func addEllipse(in r: CGRect) { path.addEllipse(in: r) }
  public func addArc(center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool) { path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: clockwise) }
  public func addArc(tangent1End: CGPoint, tangent2End: CGPoint, radius: CGFloat) { path.addArc(tangent1End: tangent1End, tangent2End: tangent2End, radius: radius) }
  public func addPath(_ p: CGPath) { path.addPath(p) }
  public func closePath() { path.closeSubpath() }
  public var isPathEmpty: Bool { path.isEmpty }
  public var boundingBoxOfPath: CGRect { path.boundingBoxOfPath }
  private func take() -> CGPath { defer { path = CGMutablePath() }; return path }
  public func replacePathWithStrokedPath() { let p = take().copy(strokingWithWidth: state.width, lineCap: state.cap, lineJoin: state.join, miterLimit: state.miter); path.addPath(p) }

  // MARK: Painting
  private func ink(_ c: OpaquePointer, _ v: SIMD4<Double>) { if bgra { plutovg_canvas_set_rgba(c, Float(v.x), Float(v.y), Float(v.z), Float(v.w)) } else { plutovg_canvas_set_rgba(c, Float(v.z), Float(v.y), Float(v.x), Float(v.w)) } }
  /// Runs one drawing operation. Shadows, masks and the richer blend modes need it on a sheet of its own first.
  /// How many drawing operations ran, so that an empty picture need not be kept.
  package private(set) var operations = 0
  private func render(_ body: (OpaquePointer) -> Void) {
    operations += 1
    let plain = state.blend.direct
    if state.shadow == nil, state.mask == nil, let plain {
      let c = top.canvas; plutovg_canvas_save(c); var m = matrix(state.ctm); plutovg_canvas_set_matrix(c, &m); plutovg_canvas_set_operator(c, plain); plutovg_canvas_set_opacity(c, Float(state.alpha)); body(c); plutovg_canvas_restore(c); return
    }
    let sheet = Layer(width, height); var m = matrix(state.ctm); plutovg_canvas_set_matrix(sheet.canvas, &m); body(sheet.canvas); put(sheet)
  }
  private func put(_ sheet: Layer) {
    if let mask = state.mask { let p = sheet.data, s = sheet.stride; for y in 0..<height { for x in 0..<width { let k = Int(mask[y * width + x]); if k == 255 { continue }; let q = p + y * s + x * 4; for i in 0..<4 { q[i] = UInt8(Int(q[i]) * k / 255) } } } }
    if let s = state.shadow, s.color.w > 0 { stamp(shade(sheet, s.blur * abs(unit.height) / 2, s.color), CGPoint(x: s.offset.width * unit.width, y: s.offset.height * unit.height), PLUTOVG_OPERATOR_SRC_OVER) }
    if let op = state.blend.direct { stamp(sheet, .zero, op) } else { mixIn(sheet, state.blend) }
  }
  private func stamp(_ sheet: Layer, _ at: CGPoint, _ op: plutovg_operator_t) {
    let c = top.canvas; plutovg_canvas_save(c); plutovg_canvas_reset_matrix(c); plutovg_canvas_translate(c, Float(at.x), Float(at.y)); plutovg_canvas_set_operator(c, op); plutovg_canvas_set_texture(c, sheet.surface, PLUTOVG_TEXTURE_TYPE_PLAIN, Float(state.alpha), nil)
    plutovg_canvas_fill_rect(c, 0, 0, Float(width), Float(height)); plutovg_canvas_restore(c)
  }
  private func shade(_ from: Layer, _ sigma: CGFloat, _ v: SIMD4<Double>) -> Layer {
    let out = Layer(width, height), w = width, h = height; var a = [Float](repeating: 0, count: w * h); let p = from.data, s = from.stride
    for y in 0..<h { for x in 0..<w { a[y * w + x] = Float(p[y * s + x * 4 + 3]) } }
    blurAlpha(&a, w, h, Float(sigma)); let q = out.data, t = out.stride, k = v.w, c = bgra ? SIMD3(v.z, v.y, v.x) : SIMD3(v.x, v.y, v.z)
    for y in 0..<h { for x in 0..<w { let m = Double(a[y * w + x]) * k; if m < 0.5 { continue }; let o = q + y * t + x * 4; o[0] = UInt8(min(255, c.x * m)); o[1] = UInt8(min(255, c.y * m)); o[2] = UInt8(min(255, c.z * m)); o[3] = UInt8(min(255, m)) } }
    return out
  }
  private func mixIn(_ sheet: Layer, _ mode: CGBlendMode) {
    // The clip is applied by drawing the finished colours back through the canvas.
    let d = top.data, ds = top.stride, s = sheet.data, ss = sheet.stride, alpha = Float(state.alpha) / 255
    for y in 0..<height { for x in 0..<width {
      let p = s + y * ss + x * 4; if p[3] == 0 { continue }
      let q = d + y * ds + x * 4, sa = Float(p[3]) * alpha, da = Float(q[3]) / 255, inv = 1 / max(Float(p[3]), 1), din = 1 / max(Float(q[3]), 1)
      let a = SIMD3<Float>(Float(p[0]), Float(p[1]), Float(p[2])) * inv, b = SIMD3<Float>(Float(q[0]), Float(q[1]), Float(q[2])) * din, r = blendColors(mode, b, a)
      let both = a * (1 - da) + r * da   // What the source shows where nothing lies below
      for i in 0..<3 { p[i] = UInt8(max(0, min(255, both[i] * sa * 255))) }; p[3] = UInt8(max(0, min(255, sa * 255)))
    } }
    let keep = state.alpha; state.alpha = 1; stamp(sheet, .zero, PLUTOVG_OPERATOR_SRC_OVER); state.alpha = keep
  }
  public func drawPath(using mode: CGPathDrawingMode) { draw(take(), mode) }
  package func draw(_ p: CGPath, _ mode: CGPathDrawingMode) {
    if p.isEmpty { return }
    render { c in
      if mode != .stroke { ink(c, state.fill); plutovg_canvas_set_fill_rule(c, mode == .eoFill || mode == .eoFillStroke ? PLUTOVG_FILL_RULE_EVEN_ODD : PLUTOVG_FILL_RULE_NON_ZERO); plutovg_canvas_fill_path(c, p.raw) }
      if mode == .stroke || mode == .fillStroke || mode == .eoFillStroke { ink(c, state.stroke); pen(c); plutovg_canvas_stroke_path(c, p.raw) }
    }
  }
  private func pen(_ c: OpaquePointer) {
    plutovg_canvas_set_line_width(c, Float(state.width)); plutovg_canvas_set_line_cap(c, state.cap == .round ? PLUTOVG_LINE_CAP_ROUND : state.cap == .square ? PLUTOVG_LINE_CAP_SQUARE : PLUTOVG_LINE_CAP_BUTT)
    plutovg_canvas_set_line_join(c, state.join == .round ? PLUTOVG_LINE_JOIN_ROUND : state.join == .bevel ? PLUTOVG_LINE_JOIN_BEVEL : PLUTOVG_LINE_JOIN_MITER); plutovg_canvas_set_miter_limit(c, Float(state.miter))
    let d = state.dash.map { Float($0) }; d.withUnsafeBufferPointer { plutovg_canvas_set_dash(c, Float(state.phase), $0.baseAddress, Int32($0.count)) }
  }
  public func fillPath(using r: CGPathFillRule = .winding) { drawPath(using: r == .evenOdd ? .eoFill : .fill) }
  public func strokePath() { drawPath(using: .stroke) }
  public func fill(_ r: CGRect) { draw(CGPath(rect: r, transform: nil), .fill) }
  public func fill(_ r: [CGRect]) { let p = CGMutablePath(); p.addRects(r); draw(p, .fill) }
  public func fillEllipse(in r: CGRect) { draw(CGPath(ellipseIn: r, transform: nil), .fill) }
  public func stroke(_ r: CGRect) { draw(CGPath(rect: r, transform: nil), .stroke) }
  public func stroke(_ r: CGRect, width: CGFloat) { let w = state.width; state.width = width; stroke(r); state.width = w }
  public func strokeEllipse(in r: CGRect) { draw(CGPath(ellipseIn: r, transform: nil), .stroke) }
  public func strokeLineSegments(between p: [CGPoint]) { let q = CGMutablePath(); for i in stride(from: 0, to: p.count - 1, by: 2) { q.move(to: p[i]); q.addLine(to: p[i + 1]) }; draw(q, .stroke) }
  package var pixels: (UnsafeMutablePointer<UInt8>, Int) { (layers[0].data, layers[0].stride) }
  public func clear(_ r: CGRect) { let c = top.canvas; plutovg_canvas_save(c); var m = matrix(state.ctm); plutovg_canvas_set_matrix(c, &m); plutovg_canvas_set_operator(c, PLUTOVG_OPERATOR_CLEAR); plutovg_canvas_fill_rect(c, Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)); plutovg_canvas_restore(c) }

  public func clip(using rule: CGPathFillRule = .winding) { clip(take(), rule) }
  package func clip(_ p: CGPath, _ rule: CGPathFillRule = .winding) {
    let c = top.canvas; var m = matrix(state.ctm); plutovg_canvas_set_matrix(c, &m); plutovg_canvas_set_fill_rule(c, rule == .evenOdd ? PLUTOVG_FILL_RULE_EVEN_ODD : PLUTOVG_FILL_RULE_NON_ZERO)
    if p.isEmpty { plutovg_canvas_clip_rect(c, 0, 0, 0, 0) } else { plutovg_canvas_clip_path(c, p.raw) }
  }
  public func clip(to r: CGRect) { clip(CGPath(rect: r, transform: nil)) }
  public func clip(to r: [CGRect]) { let p = CGMutablePath(); p.addRects(r); clip(p) }
  public func clip(to r: CGRect, mask: CGImage) {
    let sheet = Layer(width, height), keep = state; state.shadow = nil; state.mask = nil; state.alpha = 1; var m = matrix(state.ctm); plutovg_canvas_set_matrix(sheet.canvas, &m); paste(sheet.canvas, mask, r); state = keep
    var k = [UInt8](repeating: 0, count: width * height); let p = sheet.data, s = sheet.stride
    for y in 0..<height { for x in 0..<width { let v = p[y * s + x * 4 + (mask.isMask ? 0 : 3)]; k[y * width + x] = state.mask.map { UInt8(Int($0[y * width + x]) * Int(v) / 255) } ?? v } }
    state.mask = k
  }
  public func resetClip() { plutovg_canvas_restore(top.canvas); plutovg_canvas_save(top.canvas) }
  public var boundingBoxOfClipPath: CGRect { var r = plutovg_rect_t(); plutovg_canvas_clip_extents(top.canvas, &r); return CGRect(x: CGFloat(r.x), y: CGFloat(r.y), width: CGFloat(r.w), height: CGFloat(r.h)).applying(state.ctm.inverted()) }

  private func stops(_ g: CGGradient) -> [plutovg_gradient_stop_t] {
    g.stops.map { at, v in plutovg_gradient_stop_t(offset: Float(at), color: bgra ? plutovg_color_t(r: Float(v.x), g: Float(v.y), b: Float(v.z), a: Float(v.w)) : plutovg_color_t(r: Float(v.z), g: Float(v.y), b: Float(v.x), a: Float(v.w))) }
  }
  public func drawLinearGradient(_ g: CGGradient, start a: CGPoint, end b: CGPoint, options: CGGradientDrawingOptions) {
    render { c in
      plutovg_canvas_save(c)
      let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = hypot(d.x, d.y)
      if l > 0, options != [.drawsBeforeStartLocation, .drawsAfterEndLocation] {
        let far: CGFloat = 1e5, u = CGPoint(x: d.x / l, y: d.y / l), from = options.contains(.drawsBeforeStartLocation) ? -far : 0, to = options.contains(.drawsAfterEndLocation) ? far : l, p = CGMutablePath()
        func at(_ s: CGFloat, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + u.x * s - u.y * t, y: a.y + u.y * s + u.x * t) }
        p.addLines(between: [at(from, -far), at(to, -far), at(to, far), at(from, far)]); p.closeSubpath(); plutovg_canvas_clip_path(c, p.raw)
      }
      let s = stops(g); plutovg_canvas_set_linear_gradient(c, Float(a.x), Float(a.y), Float(b.x), Float(b.y), PLUTOVG_SPREAD_METHOD_PAD, s, Int32(s.count), nil); cover(c); plutovg_canvas_restore(c)
    }
  }
  public func drawRadialGradient(_ g: CGGradient, startCenter a: CGPoint, startRadius r0: CGFloat, endCenter b: CGPoint, endRadius r1: CGFloat, options: CGGradientDrawingOptions) {
    render { c in
      plutovg_canvas_save(c); var s = stops(g), (p, q, i, o) = (a, b, r0, r1)
      if r1 < r0 { (p, q, i, o) = (b, a, r1, r0); s = s.reversed().map { plutovg_gradient_stop_t(offset: 1 - $0.offset, color: $0.color) } }
      if !options.contains(r1 < r0 ? .drawsBeforeStartLocation : .drawsAfterEndLocation) { plutovg_canvas_clip_path(c, CGPath(ellipseIn: CGRect(x: q.x - o, y: q.y - o, width: 2 * o, height: 2 * o), transform: nil).raw) }
      plutovg_canvas_set_radial_gradient(c, Float(q.x), Float(q.y), Float(max(o, 1e-3)), Float(p.x), Float(p.y), Float(i), PLUTOVG_SPREAD_METHOD_PAD, s, Int32(s.count), nil); cover(c); plutovg_canvas_restore(c)
    }
  }
  /// Everything in reach of the current transform.
  private func cover(_ c: OpaquePointer) { let r = CGRect(x: 0, y: 0, width: width, height: height).applying(state.ctm.inverted()).insetBy(dx: -1, dy: -1); plutovg_canvas_fill_rect(c, Float(r.minX), Float(r.minY), Float(r.width), Float(r.height)) }

  private func paste(_ c: OpaquePointer, _ image: CGImage, _ r: CGRect) {
    var px = image.pixels; if bgra { for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2) } }
    px.withUnsafeMutableBufferPointer { p in
      let s = plutovg_surface_create_for_data(p.baseAddress!, Int32(image.width), Int32(image.height), Int32(image.width * 4)); defer { plutovg_surface_destroy(s) }
      plutovg_canvas_save(c); var m = matrix(CGAffineTransform(a: r.width / CGFloat(image.width), b: 0, c: 0, d: -r.height / CGFloat(image.height), tx: r.minX, ty: r.maxY)); plutovg_canvas_transform(c, &m)
      plutovg_canvas_set_texture(c, s, PLUTOVG_TEXTURE_TYPE_PLAIN, 1, nil); plutovg_canvas_fill_rect(c, 0, 0, Float(image.width), Float(image.height)); plutovg_canvas_restore(c)
    }
  }
  /// The top of the picture goes to the larger y, as in Apple's upright coordinates.
  public func draw(_ image: CGImage, in r: CGRect, byTiling: Bool = false) { render { paste($0, reduced(image, r), r) } }
  /// Halving first keeps small drawings of large pictures smooth.
  private func reduced(_ image: CGImage, _ r: CGRect) -> CGImage {
    if state.quality == .none { return image }
    let w = hypot(state.ctm.a, state.ctm.b) * abs(r.width), h = hypot(state.ctm.c, state.ctm.d) * abs(r.height); var i = image
    while CGFloat(i.width) > 2 * max(w, 1), CGFloat(i.height) > 2 * max(h, 1), i.width > 1, i.height > 1 { i = halved(i) }
    return i
  }

  public func convertToDeviceSpace(_ r: CGRect) -> CGRect { r.applying(state.ctm) }
  public func convertToDeviceSpace(_ p: CGPoint) -> CGPoint { p.applying(state.ctm) }
  /// Stamps a prepared sheet at its own size.
  public func draw(_ l: CGLayer, at p: CGPoint) { draw(l, in: CGRect(origin: p, size: l.size)) }
  public func draw(_ l: CGLayer, in r: CGRect) { guard let i = l.context?.makeImage() else { return }; saveGState(); translateBy(x: 0, y: r.minY + r.maxY); scaleBy(x: 1, y: -1); draw(i, in: r); restoreGState() }

  public func beginTransparencyLayer(auxiliaryInfo: CFDictionary?) { held.append((state, saved)); saved = []; layers.append(Layer(width, height)); state.alpha = 1; state.shadow = nil; state.blend = .normal; state.mask = nil }
  public func beginTransparencyLayer(in r: CGRect, auxiliaryInfo: CFDictionary?) { beginTransparencyLayer(auxiliaryInfo: auxiliaryInfo); clip(to: r) }
  public func endTransparencyLayer() { guard let (s, k) = held.popLast() else { return }; let sheet = layers.removeLast(); let ctm = state.ctm; state = s; saved = k; state.ctm = s.ctm; _ = ctm; put(sheet) }

  // MARK: Text, for CoreText
  package func draw(glyphs: CGPath) {
    if glyphs.isEmpty { return }
    switch state.mode { case .stroke, .strokeClip: draw(glyphs, .stroke); case .fillStroke, .fillStrokeClip: draw(glyphs, .fillStroke); case .invisible, .clip: break; default: draw(glyphs, .fill) }
  }
}

/// A sheet with the same scale as the context it is made for.
public final class CGLayer {
  public let size: CGSize, context: CGContext?
  public init?(_ c: CGContext, size: CGSize, auxiliaryInfo: CFDictionary?) { if size.width <= 0 || size.height <= 0 { return nil }; self.size = size; context = CGContext(size: size, scale: hypot(c.ctm.a, c.ctm.b)) }
}
package func halved(_ i: CGImage) -> CGImage {
  let w = i.width / 2, h = i.height / 2; var out = [UInt8](repeating: 0, count: w * h * 4)
  i.pixels.withUnsafeBufferPointer { s in out.withUnsafeMutableBufferPointer { d in for y in 0..<h { for x in 0..<w { let a = (2 * y * i.width + 2 * x) * 4, b = a + i.width * 4, o = (y * w + x) * 4; for k in 0..<4 { var n = Int(s[a + k]); n += Int(s[a + 4 + k]); n += Int(s[b + k]); n += Int(s[b + 4 + k]); d[o + k] = UInt8((n + 2) / 4) } } } } }
  return CGImage(width: w, height: h, pixels: out, isMask: i.isMask)
}
/// Three box passes come close to a Gaussian.
package func blurAlpha(_ a: inout [Float], _ w: Int, _ h: Int, _ sigma: Float) {
  let r = Int((sigma * 0.94 + 0.5).rounded(.down)); if r < 1 { return }
  var b = a; let k = 1 / Float(2 * r + 1)
  func pass(_ s: UnsafePointer<Float>, _ d: UnsafeMutablePointer<Float>, _ n: Int, _ step: Int) {
    var sum: Float = 0; for i in 0...min(r, n - 1) { sum += s[i * step] }
    for i in 0..<n { d[i * step] = sum * k; if i + r + 1 < n { sum += s[(i + r + 1) * step] }; if i - r >= 0 { sum -= s[(i - r) * step] } }
  }
  for _ in 0..<3 {
    a.withUnsafeBufferPointer { s in b.withUnsafeMutableBufferPointer { d in for y in 0..<h { pass(s.baseAddress! + y * w, d.baseAddress! + y * w, w, 1) } } }
    b.withUnsafeBufferPointer { s in a.withUnsafeMutableBufferPointer { d in for x in 0..<w { pass(s.baseAddress! + x, d.baseAddress! + x, h, w) } } }
  }
}
private func blendColors(_ m: CGBlendMode, _ b: SIMD3<Float>, _ s: SIMD3<Float>) -> SIMD3<Float> {
  func each(_ f: (Float, Float) -> Float) -> SIMD3<Float> { .init(f(b.x, s.x), f(b.y, s.y), f(b.z, s.z)) }
  func lum(_ c: SIMD3<Float>) -> Float { 0.3 * c.x + 0.59 * c.y + 0.11 * c.z }
  func set(_ c: SIMD3<Float>, _ l: Float) -> SIMD3<Float> {
    var c = c + (l - lum(c)); let n = c.min(), x = c.max(), k = lum(c)
    if n < 0 { c = SIMD3(repeating: k) + (c - k) * (k / (k - n)) }; if x > 1 { c = SIMD3(repeating: k) + (c - k) * ((1 - k) / (x - k)) }; return c
  }
  func hard(_ b: Float, _ s: Float) -> Float { s <= 0.5 ? 2 * b * s : 1 - 2 * (1 - b) * (1 - s) }
  switch m {
  case .multiply: return b * s
  case .screen: return b + s - b * s
  case .overlay: return each { hard($1, $0) }
  case .hardLight: return each(hard)
  case .softLight: return each { b, s in if s <= 0.5 { return b - (1 - 2 * s) * b * (1 - b) }; let d = b <= 0.25 ? ((16 * b - 12) * b + 4) * b : b.squareRoot(); return b + (2 * s - 1) * (d - b) }
  case .darken: return each(min)
  case .lighten: return each(max)
  case .difference: return each { abs($0 - $1) }
  case .color: return set(s, lum(b))
  case .luminosity: return set(b, lum(s))
  case .plusLighter: return each { min(1, $0 + $1) }
  default: return s
  }
}

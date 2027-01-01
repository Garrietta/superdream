import CPlutoVG

public enum CGPathElementType: Int32, Sendable { case moveToPoint, addLineToPoint, addQuadCurveToPoint, addCurveToPoint, closeSubpath }
public struct CGPathElement { public let type: CGPathElementType; public let points: UnsafeMutablePointer<CGPoint> }
public enum CGPathFillRule: Int, Sendable { case winding, evenOdd }
public enum CGLineCap: Int32, Sendable { case butt, round, square }
public enum CGLineJoin: Int32, Sendable { case miter, round, bevel }
public enum CGPathDrawingMode: Int32, Sendable { case fill, eoFill, stroke, fillStroke, eoFillStroke }

public class CGPath: NSObject, @unchecked Sendable {
  package enum Step: Equatable { case move(CGPoint), line(CGPoint), curve(CGPoint, CGPoint, CGPoint), close }
  package fileprivate(set) var steps = [Step]()
  private var cached: OpaquePointer?, start = CGPoint.zero
  public fileprivate(set) var currentPoint = CGPoint.zero
  public override init() { super.init() }
  deinit { if let cached { plutovg_path_destroy(cached) } }
  public convenience init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) { self.init(); rectangle(rect, transform?.pointee ?? .identity) }
  public convenience init(ellipseIn r: CGRect, transform: UnsafePointer<CGAffineTransform>?) { self.init(); ellipse(r, transform?.pointee ?? .identity) }
  public convenience init(roundedRect r: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform: UnsafePointer<CGAffineTransform>?) { self.init(); rounded(r, cornerWidth, cornerHeight, transform?.pointee ?? .identity) }
  public var isEmpty: Bool { steps.isEmpty }
  /// A copy that later changes to this path do not reach. An unchangeable path is its own.
  package var settled: CGPath { if !(self is CGMutablePath) { return self }; let p = CGPath(); p.steps = steps; p.currentPoint = currentPoint; p.start = start; return p }

  fileprivate func add(_ s: Step) { steps.append(s); if let c = cached { plutovg_path_destroy(c); cached = nil } }
  fileprivate func moveTo(_ p: CGPoint) { add(.move(p)); (start, currentPoint) = (p, p) }
  fileprivate func lineTo(_ p: CGPoint) { if steps.isEmpty { moveTo(p) } else { add(.line(p)); currentPoint = p } }
  fileprivate func curveTo(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) { if steps.isEmpty { moveTo(a) }; add(.curve(a, b, p)); currentPoint = p }
  fileprivate func quadTo(_ p: CGPoint, _ c: CGPoint) {
    let q = currentPoint; curveTo(p, CGPoint(x: q.x + 2 / 3 * (c.x - q.x), y: q.y + 2 / 3 * (c.y - q.y)), CGPoint(x: p.x + 2 / 3 * (c.x - p.x), y: p.y + 2 / 3 * (c.y - p.y)))
  }
  fileprivate func shut() { if !steps.isEmpty { add(.close); currentPoint = start } }
  fileprivate func rectangle(_ r: CGRect, _ t: CGAffineTransform) {
    let r = r.standardized; moveTo(CGPoint(x: r.minX, y: r.minY).applying(t)); lineTo(CGPoint(x: r.maxX, y: r.minY).applying(t)); lineTo(CGPoint(x: r.maxX, y: r.maxY).applying(t)); lineTo(CGPoint(x: r.minX, y: r.maxY).applying(t)); shut()
  }
  fileprivate func ellipse(_ r: CGRect, _ t: CGAffineTransform) {
    let u = CGAffineTransform(a: r.width / 2, b: 0, c: 0, d: r.height / 2, tx: r.midX, ty: r.midY).concatenating(t); arc(.zero, 1, 0, 2 * .pi, false, u, fresh: true); shut()
  }
  fileprivate func rounded(_ r: CGRect, _ w: CGFloat, _ h: CGFloat, _ t: CGAffineTransform) {
    let w = max(0, min(w, r.width / 2)), h = max(0, min(h, r.height / 2)), k: CGFloat = 0.5522847498
    if w == 0 || h == 0 { return rectangle(r, t) }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y).applying(t) }
    let (l, a, m, b) = (r.minX, r.minY, r.maxX, r.maxY)
    moveTo(p(m, r.midY)); lineTo(p(m, b - h)); curveTo(p(m - w, b), p(m, b - h + k * h), p(m - w + k * w, b)); lineTo(p(l + w, b)); curveTo(p(l, b - h), p(l + w - k * w, b), p(l, b - h + k * h))
    lineTo(p(l, a + h)); curveTo(p(l + w, a), p(l, a + h - k * h), p(l + w - k * w, a)); lineTo(p(m - w, a)); curveTo(p(m, a + h), p(m - w + k * w, a), p(m, a + h - k * h)); shut()
  }
  fileprivate func arc(_ c: CGPoint, _ r: CGFloat, _ from: CGFloat, _ to: CGFloat, _ clockwise: Bool, _ t: CGAffineTransform, fresh: Bool = false) {
    var sweep = to - from; let full = 2 * CGFloat.pi
    if clockwise { if sweep <= -full { sweep = -full } else { while sweep > 0 { sweep -= full } } } else { if sweep >= full { sweep = full } else { while sweep < 0 { sweep += full } } }
    func at(_ a: CGFloat) -> CGPoint { CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a)) }
    let first = at(from).applying(t); if steps.isEmpty || fresh { moveTo(first) } else { lineTo(first) }
    let n = max(1, Int((abs(sweep) / (.pi / 2)).rounded(.up))), d = sweep / CGFloat(n), k = 4 / 3 * tan(d / 4)
    for i in 0..<n {
      let a = from + CGFloat(i) * d, b = a + d, p = at(a), q = at(b)
      curveTo(q.applying(t), CGPoint(x: p.x - k * r * sin(a), y: p.y + k * r * cos(a)).applying(t), CGPoint(x: q.x + k * r * sin(b), y: q.y - k * r * cos(b)).applying(t))
    }
  }
  fileprivate func arcTo(_ a: CGPoint, _ b: CGPoint, _ r: CGFloat, _ t: CGAffineTransform) {
    let p = currentPoint.applying(t.inverted()), u = CGPoint(x: p.x - a.x, y: p.y - a.y), v = CGPoint(x: b.x - a.x, y: b.y - a.y), lu = hypot(u.x, u.y), lv = hypot(v.x, v.y)
    let crossed = u.x * v.y - u.y * v.x; guard lu > 0, lv > 0, abs(crossed) > 1e-9 * lu * lv, r > 0 else { return lineTo(a.applying(t)) }
    let angle = acos(max(-1, min(1, (u.x * v.x + u.y * v.y) / (lu * lv)))), reach = r / tan(angle / 2)
    let from = CGPoint(x: a.x + u.x / lu * reach, y: a.y + u.y / lu * reach), to = CGPoint(x: a.x + v.x / lv * reach, y: a.y + v.y / lv * reach)
    let mid = CGPoint(x: u.x / lu + v.x / lv, y: u.y / lu + v.y / lv), m = hypot(mid.x, mid.y), far = r / sin(angle / 2)
    let c = CGPoint(x: a.x + mid.x / m * far, y: a.y + mid.y / m * far)
    lineTo(from.applying(t)); let s = atan2(from.y - c.y, from.x - c.x), e = atan2(to.y - c.y, to.x - c.x); arc(c, r, s, e, crossed > 0, t)
  }
  fileprivate func append(_ o: CGPath, _ t: CGAffineTransform) {
    for s in o.steps { switch s { case .move(let p): moveTo(p.applying(t)); case .line(let p): lineTo(p.applying(t)); case .curve(let a, let b, let p): curveTo(p.applying(t), a.applying(t), b.applying(t)); case .close: shut() } }
  }
  package var raw: OpaquePointer {
    if let cached { return cached }
    let p = plutovg_path_create()!
    for s in steps { switch s { case .move(let a): plutovg_path_move_to(p, Float(a.x), Float(a.y)); case .line(let a): plutovg_path_line_to(p, Float(a.x), Float(a.y)); case .curve(let a, let b, let c): plutovg_path_cubic_to(p, Float(a.x), Float(a.y), Float(b.x), Float(b.y), Float(c.x), Float(c.y)); case .close: plutovg_path_close(p) } }
    cached = p; return p
  }
  package convenience init(raw: OpaquePointer) {
    self.init()
    let box = Unmanaged.passUnretained(self).toOpaque()
    plutovg_path_traverse(raw, { box, command, p, _ in
      let me = Unmanaged<CGPath>.fromOpaque(box!).takeUnretainedValue(); func at(_ i: Int) -> CGPoint { CGPoint(x: CGFloat(p![i].x), y: CGFloat(p![i].y)) }
      switch command { case PLUTOVG_PATH_COMMAND_MOVE_TO: me.moveTo(at(0)); case PLUTOVG_PATH_COMMAND_LINE_TO: me.lineTo(at(0)); case PLUTOVG_PATH_COMMAND_CUBIC_TO: me.curveTo(at(2), at(0), at(1)); default: me.shut() }
    }, box)
  }
  public var boundingBox: CGRect {
    var lo = CGPoint(x: CGFloat.infinity, y: .infinity), hi = CGPoint(x: -CGFloat.infinity, y: -.infinity)
    func see(_ p: CGPoint) { lo = CGPoint(x: min(lo.x, p.x), y: min(lo.y, p.y)); hi = CGPoint(x: max(hi.x, p.x), y: max(hi.y, p.y)) }
    for s in steps { switch s { case .move(let p), .line(let p): see(p); case .curve(let a, let b, let p): see(a); see(b); see(p); case .close: break } }
    return steps.isEmpty ? .null : CGRect(x: lo.x, y: lo.y, width: hi.x - lo.x, height: hi.y - lo.y)
  }
  public var boundingBoxOfPath: CGRect {
    if steps.isEmpty { return .null }
    var r = plutovg_rect_t(); plutovg_path_extents(raw, &r, true); return CGRect(x: CGFloat(r.x), y: CGFloat(r.y), width: CGFloat(r.w), height: CGFloat(r.h))
  }
  /// The corners of the path with its curves made of short lines.
  package func flattened(_ parts: Int = 12) -> [[CGPoint]] {
    var out = [[CGPoint]](), at = CGPoint.zero
    for s in steps { switch s {
      case .move(let p): out.append([p]); at = p
      case .line(let p): if out.isEmpty { out.append([at]) }; out[out.count - 1].append(p); at = p
      case .curve(let a, let b, let p):
        if out.isEmpty { out.append([at]) }
        for i in 1...parts { let t = CGFloat(i) / CGFloat(parts), u = 1 - t, (k0, k1, k2, k3) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t); out[out.count - 1].append(CGPoint(x: k0 * at.x + k1 * a.x + k2 * b.x + k3 * p.x, y: k0 * at.y + k1 * a.y + k2 * b.y + k3 * p.y)) }
        at = p
      case .close: if let f = out.last?.first { out[out.count - 1].append(f); at = f; out.append([f]) }
    } }
    return out.filter { $0.count > 1 }
  }
  public func contains(_ p: CGPoint, using rule: CGPathFillRule = .winding, transform: CGAffineTransform = .identity) -> Bool {
    let p = transform.isIdentity ? p : p.applying(transform); var wind = 0
    for ring in flattened() { for i in ring.indices { let a = ring[i], b = ring[(i + 1) % ring.count]; if (a.y <= p.y) != (b.y <= p.y) { let x = a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x); if x > p.x { wind += b.y > a.y ? 1 : -1 } } } }
    return rule == .evenOdd ? wind % 2 != 0 : wind != 0
  }
  public func copy(using t: UnsafePointer<CGAffineTransform>?) -> CGPath? { let p = CGMutablePath(); p.append(self, t?.pointee ?? .identity); return p }
  /// Outlines that overlap stay separate here, where Apple merges them into one.
  public func normalized(using rule: CGPathFillRule = .winding) -> CGPath { copy(using: nil)! }
  public func mutableCopy() -> CGMutablePath? { let p = CGMutablePath(); p.append(self, .identity); return p }
  /// The outline is approximated by capsules, which is enough for hit areas and fills.
  public func copy(strokingWithWidth w: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, miterLimit: CGFloat, transform: CGAffineTransform = .identity) -> CGPath {
    let out = CGMutablePath(), h = w / 2
    for ring in flattened() { for (a, b) in zip(ring, ring.dropFirst()) {
      let d = hypot(b.x - a.x, b.y - a.y); if d == 0 { continue }
      let n = CGPoint(x: -(b.y - a.y) / d * h, y: (b.x - a.x) / d * h)
      out.moveTo(CGPoint(x: a.x + n.x, y: a.y + n.y).applying(transform)); out.lineTo(CGPoint(x: a.x - n.x, y: a.y - n.y).applying(transform)); out.lineTo(CGPoint(x: b.x - n.x, y: b.y - n.y).applying(transform)); out.lineTo(CGPoint(x: b.x + n.x, y: b.y + n.y).applying(transform)); out.shut()
      if lineJoin == .round || lineCap == .round { for p in [a, b] { out.ellipse(CGRect(x: p.x - h, y: p.y - h, width: w, height: w), transform) } }
    } }
    return out
  }
  public func applyWithBlock(_ f: (UnsafePointer<CGPathElement>) -> Void) {
    for s in steps {
      var pts: [CGPoint], kind: CGPathElementType
      switch s { case .move(let p): (pts, kind) = ([p], .moveToPoint); case .line(let p): (pts, kind) = ([p], .addLineToPoint); case .curve(let a, let b, let p): (pts, kind) = ([a, b, p], .addCurveToPoint); case .close: (pts, kind) = ([.zero], .closeSubpath) }
      pts.withUnsafeMutableBufferPointer { var e = CGPathElement(type: kind, points: $0.baseAddress!); withUnsafePointer(to: &e, f) }
    }
  }
}
public final class CGMutablePath: CGPath, @unchecked Sendable {
  public override init() { super.init() }
  public func move(to p: CGPoint, transform t: CGAffineTransform = .identity) { moveTo(p.applying(t)) }
  public func addLine(to p: CGPoint, transform t: CGAffineTransform = .identity) { lineTo(p.applying(t)) }
  public func addLines(between p: [CGPoint], transform t: CGAffineTransform = .identity) { guard let f = p.first else { return }; moveTo(f.applying(t)); for q in p.dropFirst() { lineTo(q.applying(t)) } }
  public func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint, transform t: CGAffineTransform = .identity) { curveTo(p.applying(t), a.applying(t), b.applying(t)) }
  public func addQuadCurve(to p: CGPoint, control c: CGPoint, transform t: CGAffineTransform = .identity) { quadTo(p.applying(t), c.applying(t)) }
  public func addRect(_ r: CGRect, transform t: CGAffineTransform = .identity) { rectangle(r, t) }
  public func addRects(_ r: [CGRect], transform t: CGAffineTransform = .identity) { for r in r { rectangle(r, t) } }
  public func addEllipse(in r: CGRect, transform t: CGAffineTransform = .identity) { ellipse(r, t) }
  public func addRoundedRect(in r: CGRect, cornerWidth: CGFloat, cornerHeight: CGFloat, transform t: CGAffineTransform = .identity) { rounded(r, cornerWidth, cornerHeight, t) }
  public func addArc(center: CGPoint, radius: CGFloat, startAngle: CGFloat, endAngle: CGFloat, clockwise: Bool, transform t: CGAffineTransform = .identity) { arc(center, radius, startAngle, endAngle, clockwise, t) }
  public func addRelativeArc(center: CGPoint, radius: CGFloat, startAngle: CGFloat, delta: CGFloat, transform t: CGAffineTransform = .identity) { arc(center, radius, startAngle, startAngle + delta, delta < 0, t) }
  public func addArc(tangent1End a: CGPoint, tangent2End b: CGPoint, radius: CGFloat, transform t: CGAffineTransform = .identity) { arcTo(a, b, radius, t) }
  public func addPath(_ p: CGPath, transform t: CGAffineTransform = .identity) { append(p, t) }
  public func closeSubpath() { shut() }
}

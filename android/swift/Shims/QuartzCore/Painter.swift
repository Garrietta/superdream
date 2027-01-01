// Draws layers into a bitmap with the processor. Used for pictures of the interface, for groups that need a
// mask, and to fill the textures the compositor puts on screen.

/// A rectangle whose named corners are round.
package func cornered(_ r: CGRect, _ radius: CGFloat, _ c: CACornerMask) -> CGPath {
  let k = min(radius, min(r.width, r.height) / 2); if k <= 0 || c.isEmpty { return CGPath(rect: r, transform: nil) }
  if c.rawValue & 15 == 15 { return CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil) }
  let p = CGMutablePath(); p.move(to: CGPoint(x: r.midX, y: r.minY))
  func turn(_ at: CGPoint, _ next: CGPoint, _ on: CACornerMask) { if c.contains(on) { p.addArc(tangent1End: at, tangent2End: next, radius: k) } else { p.addLine(to: at) } }
  turn(CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.midY), .layerMaxXMinYCorner); turn(CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.midX, y: r.maxY), .layerMaxXMaxYCorner)
  turn(CGPoint(x: r.minX, y: r.maxY), CGPoint(x: r.minX, y: r.midY), .layerMinXMaxYCorner); turn(CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.midX, y: r.minY), .layerMinXMinYCorner)
  p.closeSubpath(); return p
}
extension CGPath {
  /// The part of every outline between two shares of its length.
  package func trimmed(_ from: CGFloat, _ to: CGFloat) -> CGPath {
    if from <= 0 && to >= 1 { return self }; let out = CGMutablePath(), lines = flattened(24); if to <= from { return out }
    func long(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }
    let total = lines.reduce(0) { s, l in s + zip(l, l.dropFirst()).reduce(0) { $0 + long($1.0, $1.1) } }, a = max(0, from) * total, b = min(1, to) * total; var at: CGFloat = 0
    for l in lines { var down = false; for (p, q) in zip(l, l.dropFirst()) {
      let d = long(p, q), s = max(a, at), e = min(b, at + d)
      if d > 0, e > s { func on(_ t: CGFloat) -> CGPoint { let k = (t - at) / d; return CGPoint(x: p.x + (q.x - p.x) * k, y: p.y + (q.y - p.y) * k) }; if !down { out.move(to: on(s)); down = true }; out.addLine(to: on(e)) }
      at += d
    } }
    return out
  }
}

extension CALayer {
  /// What a layer shows by itself, without the layers on it, in its own coordinates.
  package func paint(_ c: CGContext, _ v: Values) {
    let b = v.bounds; if b.width <= 0 || b.height <= 0, !(self is CAShapeLayer) { return }
    let edge = cornered(b, v.corner, maskedCorners), shadow = v.shadowOpacity > 0 ? v.shadowColor?.copy(alpha: (v.shadowColor?.alpha ?? 1) * CGFloat(v.shadowOpacity)) : nil
    c.saveGState(); defer { c.restoreGState() }
    if let shadow, let path = v.shadowPath {
      // Only the shadow: the shape that casts it is rubbed out again.
      c.beginTransparencyLayer(auxiliaryInfo: nil); c.saveGState(); c.setShadow(offset: v.shadowOffset, blur: v.shadowRadius * 2, color: shadow); c.setFillColor(.black); c.draw(path, .fill); c.restoreGState()
      if let g = v.background, g.alpha > 0.99 { c.setBlendMode(.clear); c.setFillColor(.black); c.draw(path, .fill); c.setBlendMode(.normal) } else { c.setBlendMode(.clear); c.setFillColor(.black); c.draw(path, .fill); c.setBlendMode(.normal) }
      c.endTransparencyLayer()
    }
    let cast = shadow != nil && v.shadowPath == nil; if cast { c.setShadow(offset: v.shadowOffset, blur: v.shadowRadius * 2, color: shadow); c.beginTransparencyLayer(auxiliaryInfo: nil) }
    if let g = v.background, g.alpha > 0 { c.setFillColor(g); c.draw(edge, .fill) }
    c.saveGState(); if masksToBounds { c.clip(edge) }
    if let g = self as? CAGradientLayer { g.sweep(c, v) }
    if let any = v.contents, let i = picture(any) { place(c, i, b) }
    if let s = self as? CAShapeLayer, let p = v.path { s.trace(c, v, p) }
    if draws() { draw(in: c) }
    c.restoreGState()
    if v.border > 0, let g = v.borderColor, g.alpha > 0 { c.setStrokeColor(g); c.setLineWidth(v.border); c.draw(cornered(b.insetBy(dx: v.border / 2, dy: v.border / 2), max(0, v.corner - v.border / 2), maskedCorners), .stroke) }
    if cast { c.endTransparencyLayer() }
  }
  private func picture(_ any: Any) -> CGImage? { (any as? CGImage) ?? (any as? CAValue).flatMap { if case .image(let i) = $0 { i } else { nil } } }
  private func place(_ c: CGContext, _ i: CGImage, _ b: CGRect) {
    var image = i; if contentsRect != CGRect(x: 0, y: 0, width: 1, height: 1) { let w = CGFloat(i.width), h = CGFloat(i.height); image = i.cropping(to: CGRect(x: contentsRect.minX * w, y: contentsRect.minY * h, width: contentsRect.width * w, height: contentsRect.height * h)) ?? i }
    let s = CGSize(width: CGFloat(image.width) / contentsScale, height: CGFloat(image.height) / contentsScale); var q = b
    switch contentsGravity {
    case .resize: break
    case .resizeAspect, .resizeAspectFill: let x = b.width / s.width, y = b.height / s.height, k = contentsGravity == .resizeAspect ? min(x, y) : max(x, y); q = CGRect(x: b.midX - s.width * k / 2, y: b.midY - s.height * k / 2, width: s.width * k, height: s.height * k)
    default:
      let g = contentsGravity; q = CGRect(x: b.midX - s.width / 2, y: b.midY - s.height / 2, width: s.width, height: s.height)
      if g == .left || g == .topLeft || g == .bottomLeft { q.origin.x = b.minX } else if g == .right || g == .topRight || g == .bottomRight { q.origin.x = b.maxX - s.width }
      if g == .top || g == .topLeft || g == .topRight { q.origin.y = b.minY } else if g == .bottom || g == .bottomLeft || g == .bottomRight { q.origin.y = b.maxY - s.height }
    }
    c.saveGState(); if magnificationFilter == .nearest { c.interpolationQuality = .none }; c.translateBy(x: 0, y: q.minY + q.maxY); c.scaleBy(x: 1, y: -1); c.draw(image, in: q); c.restoreGState()
  }
  /// Draws the layer and all that lies on it, as it stands at a time, or as it will end without one.
  package func paintTree(_ c: CGContext, at t: Double?, root: Bool = true) {
    let v = t.map { now($0) } ?? model; if !root && (isHidden || v.opacity <= 0.001) { return }
    let kids = (sublayers ?? []).enumerated().sorted { ($0.element.model.z, $0.offset) < ($1.element.model.z, $1.offset) }.map(\.element), group = (!root && v.opacity < 0.999 && !kids.isEmpty) || mask != nil
    c.saveGState(); defer { c.restoreGState() }; if !root { c.setAlpha(CGFloat(v.opacity)) }; if group { c.beginTransparencyLayer(auxiliaryInfo: nil) }
    paint(c, v)
    c.saveGState(); if masksToBounds { c.clip(cornered(v.bounds, v.corner, maskedCorners)) }
    c.concatenate(forChildren(v)); for k in kids { c.saveGState(); c.concatenate(k.toParent(t.map { k.now($0) } ?? k.model)); k.paintTree(c, at: t, root: false); c.restoreGState() }
    c.restoreGState()
    if let mask { c.setBlendMode(.destinationIn); c.beginTransparencyLayer(auxiliaryInfo: nil); c.concatenate(mask.toParent(t.map { mask.now($0) } ?? mask.model)); mask.paintTree(c, at: t, root: false); c.endTransparencyLayer() }
    if group { c.endTransparencyLayer() }
  }
  /// What `sublayerTransform` does to the layers on this one, about its anchor.
  package func forChildren(_ v: Values) -> CGAffineTransform { if CATransform3DIsIdentity(sublayerTransform) { return .identity }; let x = v.bounds.minX + v.bounds.width * v.anchor.x, y = v.bounds.minY + v.bounds.height * v.anchor.y; return CGAffineTransform(translationX: -x, y: -y).concatenating(CATransform3DGetAffineTransform(sublayerTransform)).concatenating(.init(translationX: x, y: y)) }
  package func toParent(_ v: Values) -> CGAffineTransform { CGAffineTransform(translationX: -v.bounds.minX - v.bounds.width * v.anchor.x, y: -v.bounds.minY - v.bounds.height * v.anchor.y).concatenating(CATransform3DGetAffineTransform(v.transform)).concatenating(.init(translationX: v.position.x, y: v.position.y)) }
  public func render(in c: CGContext) { paintTree(c, at: nil) }
  public func convert(_ r: CGRect, from l: CALayer?) -> CGRect { boxed(r) { convert($0, from: l) } }
  public func convert(_ r: CGRect, to l: CALayer?) -> CGRect { boxed(r) { convert($0, to: l) } }
  private func boxed(_ r: CGRect, _ f: (CGPoint) -> CGPoint) -> CGRect { let p = [f(CGPoint(x: r.minX, y: r.minY)), f(CGPoint(x: r.maxX, y: r.minY)), f(CGPoint(x: r.minX, y: r.maxY)), f(CGPoint(x: r.maxX, y: r.maxY))], x = p.map(\.x), y = p.map(\.y); return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!) }
}
extension CAShapeLayer {
  package func trace(_ c: CGContext, _ v: Values, _ path: CGPath) {
    if let f = v.fill, f.alpha > 0 { c.setFillColor(f); c.draw(path, fillRule == .evenOdd ? .eoFill : .fill) }
    guard let s = v.stroke, s.alpha > 0, v.line > 0 else { return }
    c.setStrokeColor(s); c.setLineWidth(v.line); c.setLineCap(lineCap.cap); c.setLineJoin(lineJoin.join); c.setMiterLimit(miterLimit); c.setLineDash(phase: v.dashPhase, lengths: lineDashPattern?.map { CGFloat($0.doubleValue) } ?? []); c.draw(path.trimmed(v.from, v.to), .stroke)
  }
}
extension CAGradientLayer {
  package func sweep(_ c: CGContext, _ v: Values) {
    guard let colors = v.colors, !colors.isEmpty else { return }; let b = v.bounds; if v.corner > 0 { c.clip(cornered(b, v.corner, maskedCorners)) } else { c.clip(to: b) }
    if colors.count == 1 { c.setFillColor(colors[0]); c.fill(b); return }
    let at = v.locations.map { $0.map { CGFloat($0) } } ?? colors.indices.map { CGFloat($0) / CGFloat(colors.count - 1) }; guard at.count == colors.count, let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: at) else { return }
    let p = CGPoint(x: b.minX + v.start.x * b.width, y: b.minY + v.start.y * b.height), q = CGPoint(x: b.minX + v.end.x * b.width, y: b.minY + v.end.y * b.height)
    if type == .radial { let rx = max(1e-3, abs(q.x - p.x)), ry = max(1e-3, abs(q.y - p.y)); c.saveGState(); c.translateBy(x: p.x, y: p.y); c.scaleBy(x: 1, y: ry / rx); c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: rx, options: .drawsAfterEndLocation); c.restoreGState() }
    else { c.drawLinearGradient(g, start: p, end: q, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
  }
}

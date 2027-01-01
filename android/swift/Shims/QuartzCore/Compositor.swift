// Puts the layer tree on the window with the graphics processor. Each layer is drawn once by the processor and
// kept as a texture. Moving, fading and turning it afterwards costs one rectangle.
import simd

package final class LayerPicture {
  var texture: MTLTexture?, area = CGRect.zero, key = 0, scale: CGFloat = 0, size = CGSize.zero, flat = false, probed = -1, empty = false
}

public final class LayerCompositor {
  private struct Quad { var corners: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>) = (.zero, .zero, .zero, .zero), color = SIMD4<Float>(1, 1, 1, 1) }
  private enum Kind { case picture, pixels, color, scene, glass }
  private struct Item { var quad: Quad, kind: Kind, texture: MTLTexture?, clip: CGRect }
  private let device: MTLDevice, queue: MTLCommandQueue, picture, pixels, color, scene, glass: MTLRenderPipelineState
  private var items = [Item](), width: CGFloat = 1, height: CGFloat = 1, scale: CGFloat = 1, time = 0.0, last = -1, turn = 0
  /// True while something on screen is still moving by itself.
  public private(set) var moving = false
  /// For the log: how many layer pictures the last frame had to draw.
  public private(set) var drawnPictures = 0

  public init?(_ device: MTLDevice, format: MTLPixelFormat) {
    guard let q = device.makeCommandQueue(), let l = device.makeDefaultLibrary() else { return nil }
    func make(_ f: String) -> MTLRenderPipelineState? {
      let d = MTLRenderPipelineDescriptor(); d.vertexFunction = l.makeFunction(name: "layerCorner"); d.fragmentFunction = l.makeFunction(name: f); let c = d.colorAttachments[0]!; c.pixelFormat = format; c.isBlendingEnabled = true
      c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one; c.destinationRGBBlendFactor = .oneMinusSourceAlpha; c.destinationAlphaBlendFactor = .oneMinusSourceAlpha; return try? device.makeRenderPipelineState(descriptor: d)
    }
    guard let a = make("layerPicture"), let b = make("layerPixels"), let c = make("layerColor"), let s = make("layerScene"), let g = make("layerGlass") else { return nil }
    (self.device, queue, picture, pixels, color, scene, glass) = (device, q, a, b, c, s, g)
  }

  /// Whether the next frame would differ from the last one.
  public func needed(_ root: CALayer) -> Bool { moving || CALayer.changes != last }

  /// Draws the tree into a texture the size of the window. `scale` is pixels per point.
  public func draw(_ root: CALayer, into target: MTLTexture, scale: CGFloat, time: Double, finish: (MTLCommandBuffer) -> Void) {
    (self.scale, self.time, width, height, moving, drawnPictures) = (scale, time, CGFloat(target.width), CGFloat(target.height), false, 0); turn &+= 1; items.removeAll(keepingCapacity: true)
    let changes = CALayer.changes
    visit(root, CGAffineTransform(scaleX: scale, y: scale), 1, CGRect(x: 0, y: 0, width: width, height: height), root: true); last = changes
    guard let c = queue.makeCommandBuffer() else { return }; let p = MTLRenderPassDescriptor(); p.colorAttachments[0].texture = target; p.colorAttachments[0].loadAction = .clear; p.colorAttachments[0].storeAction = .store; p.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
    if let e = c.makeRenderCommandEncoder(descriptor: p) {
      var now: Kind?, clip = CGRect.null
      for i in items {
        if i.kind != now { now = i.kind; e.setRenderPipelineState(i.kind == .picture ? picture : i.kind == .pixels ? pixels : i.kind == .color ? color : i.kind == .scene ? scene : glass) }
        if i.clip != clip { clip = i.clip; e.setScissorRect(MTLScissorRect(x: Int(clip.minX), y: Int(clip.minY), width: Int(clip.width), height: Int(clip.height))) }
        var q = i.quad; e.setVertexBytes(&q, length: MemoryLayout<Quad>.size, index: 0); e.setFragmentBytes(&q, length: MemoryLayout<Quad>.size, index: 0); if let t = i.texture { e.setFragmentTexture(t, index: 0) }
        e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
      }
      e.endEncoding()
    }
    finish(c); c.commit()
  }

  private func put(_ r: CGRect, _ t: CGAffineTransform, _ kind: Kind, _ texture: MTLTexture?, _ color: SIMD4<Float>, _ clip: CGRect, part: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) {
    func at(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat) -> SIMD4<Float> { let p = CGPoint(x: x, y: y).applying(t); return SIMD4(Float(p.x / width * 2 - 1), Float(1 - p.y / height * 2), Float(u), Float(v)) }
    let b = r.applying(t); if !b.intersects(clip) { return }
    items.append(Item(quad: Quad(corners: (at(r.minX, r.minY, part.minX, part.minY), at(r.maxX, r.minY, part.maxX, part.minY), at(r.minX, r.maxY, part.minX, part.maxY), at(r.maxX, r.maxY, part.maxX, part.maxY)), color: color), kind: kind, texture: texture, clip: clip))
  }
  private func snapped(_ r: CGRect) -> CGRect { let x = max(0, r.minX.rounded()), y = max(0, r.minY.rounded()); return CGRect(x: x, y: y, width: max(0, min(width, r.maxX.rounded()) - x), height: max(0, min(height, r.maxY.rounded()) - y)) }

  private func visit(_ l: CALayer, _ parent: CGAffineTransform, _ fade: CGFloat, _ clip: CGRect, root: Bool = false) {
    if l.isHidden { return }; if l.isAnimating { moving = true }
    let v = l.now(time), alpha = fade * CGFloat(max(0, min(1, v.opacity))); if alpha < 0.002 { return }
    let t = (root ? CGAffineTransform(translationX: -v.bounds.minX, y: -v.bounds.minY) : l.toParent(v)).concatenating(parent); if abs(t.a * t.d - t.b * t.c) < 1e-9 { return }
    if let m = l as? CAMetalLayer, let f = m.front { put(v.bounds, t, f.pixelFormat != .bgra8Unorm_srgb && f.pixelFormat != .rgba8Unorm_srgb ? .picture : m.isOpaque ? .scene : .glass, f, SIMD4(repeating: Float(alpha)), clip); children(l, v, t, alpha, clip); return }
    let kids = !(l.sublayers ?? []).isEmpty, straight = abs(t.b) < 1e-6 && abs(t.c) < 1e-6
    let shaped = l.mask != nil || (kids && l.masksToBounds && (v.corner > 0.5 || !straight)) || (kids && CGFloat(v.opacity) < 0.999 && l.allowsGroupOpacity && !alive(l))
    if shaped, !holdsScene(l) { whole(l, v, t, alpha, clip); return }
    own(l, v, t, alpha, clip)
    if kids { children(l, v, t, alpha, l.masksToBounds && straight ? snapped(v.bounds.applying(t)).intersection(clip) : clip) }
  }
  private func children(_ l: CALayer, _ v: CALayer.Values, _ t: CGAffineTransform, _ alpha: CGFloat, _ clip: CGRect) {
    let t = l.forChildren(v).concatenating(t)
    guard let s = l.sublayers, !clip.isNull, clip.width >= 1, clip.height >= 1 else { return }
    if s.contains(where: { $0.model.z != 0 }) { for k in s.enumerated().sorted(by: { ($0.element.model.z, $0.offset) < ($1.element.model.z, $1.offset) }) { visit(k.element, t, alpha, clip) } } else { for k in s { visit(k, t, alpha, clip) } }
  }
  private func holdsScene(_ l: CALayer) -> Bool { l is CAMetalLayer || (l.sublayers ?? []).contains { holdsScene($0) } }
  /// Something below moves by itself, so a picture of the whole group would not last.
  private func alive(_ l: CALayer) -> Bool { (l.sublayers ?? []).contains { !$0.isHidden && ($0.isAnimating || alive($0)) } }
  /// A number that changes when a group would look different.
  private func signature(_ l: CALayer, root: Bool, _ h: inout Hasher) {
    h.combine(ObjectIdentifier(l)); h.combine(l.version); h.combine(l.isHidden); let v = l.isAnimating ? l.now(time) : l.model; if l.isAnimating { moving = true; h.combine(time) }
    if !root { h.combine(v.opacity); h.combine(v.position.x); h.combine(v.position.y); let m = CATransform3DGetAffineTransform(v.transform); h.combine(m.a); h.combine(m.b); h.combine(m.c); h.combine(m.d); h.combine(m.tx); h.combine(m.ty) }
    h.combine(v.bounds.minX); h.combine(v.bounds.minY); h.combine(v.bounds.width); h.combine(v.bounds.height); if let m = l.mask { signature(m, root: false, &h) }; for k in l.sublayers ?? [] { signature(k, root: false, &h) }
  }
  private func whole(_ l: CALayer, _ v: CALayer.Values, _ t: CGAffineTransform, _ alpha: CGFloat, _ clip: CGRect) {
    var h = Hasher(); signature(l, root: true, &h); let key = h.finalize(), p = l.shown ?? LayerPicture(), k = scale
    if p.key != key || p.scale != k || !p.flat || p.texture == nil {
      var area = l.masksToBounds ? v.bounds : reach(l, v); if l.mask != nil || area.isNull { area = v.bounds }; area = area.intersection(v.bounds.insetBy(dx: -200, dy: -200)).integral; if area.width < 1 || area.height < 1 { return }
      let c = CGContext(size: area.size, scale: k); c.translateBy(x: -area.minX, y: -area.minY); l.paintTree(c, at: time); store(p, c, area, key, k); p.flat = true; l.shown = p
    }
    if let x = p.texture { put(p.area, t, .picture, x, SIMD4(repeating: Float(alpha)), clip) }
  }
  /// Everything a group covers, in the coordinates of its top layer.
  private func reach(_ l: CALayer, _ v: CALayer.Values) -> CGRect { var r = l.reach(v); for k in l.sublayers ?? [] where !k.isHidden { let w = k.now(time); r = r.union((k.masksToBounds ? k.reach(w) : reach(k, w)).applying(k.toParent(w).concatenating(l.forChildren(v)))) }; return r }
  private func store(_ p: LayerPicture, _ c: CGContext, _ area: CGRect, _ key: Int, _ k: CGFloat) {
    drawnPictures += 1; (p.key, p.scale, p.area) = (key, k, area); if c.operations == 0 { p.texture = nil; return }
    if p.texture?.width != c.width || p.texture?.height != c.height { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: c.width, height: c.height, mipmapped: false); d.usage = .shaderRead; p.texture = device.makeTexture(descriptor: d) }
    let (bytes, stride) = c.pixels; p.texture?.replace(region: MTLRegionMake2D(0, 0, c.width, c.height), mipmapLevel: 0, withBytes: bytes, bytesPerRow: stride)
    p.area = CGRect(x: area.minX, y: area.minY, width: CGFloat(c.width) / k, height: CGFloat(c.height) / k)
  }
  private func own(_ l: CALayer, _ v: CALayer.Values, _ t: CGAffineTransform, _ alpha: CGFloat, _ clip: CGRect) {
    // Plain rectangles need no picture.
    if type(of: l) == CALayer.self, v.corner < 0.5, v.border == 0, v.shadowOpacity == 0, v.contents == nil, bare(l) { if let g = v.background?.rgba, g.w > 0 { let k = Float(g.w) * Float(alpha); put(v.bounds, t, .color, nil, SIMD4(Float(g.x) * k, Float(g.y) * k, Float(g.z) * k, k), clip) }; return }
    let p = l.shown ?? LayerPicture(), key = l.isAnimating ? l.look(v) : l.version &* 2 &+ 1
    if p.key != key || p.scale != scale || p.size != v.bounds.size || p.flat {
      l.shown = p; p.flat = false; p.size = v.bounds.size; let area = l.reach(v).integral
      if area.isNull || area.width < 1 || area.height < 1 { (p.key, p.scale, p.texture) = (key, scale, nil); return }
      // A layer far larger than the window is drawn more coarsely.
      let k = min(scale, 4096 / max(area.width, area.height)), c = CGContext(size: area.size, scale: k); c.translateBy(x: -area.minX, y: -area.minY); l.paint(c, v); store(p, c, area, key, k); p.scale = scale
    }
    if let x = p.texture { put(p.area, t, l.magnificationFilter == .nearest ? .pixels : .picture, x, SIMD4(repeating: Float(alpha)), clip) }
  }
  /// Whether the layer draws nothing by itself but its background. Most views only hold others, and there is no
  /// asking Swift which classes draw, so each is tried once on a tiny sheet until its class has drawn something.
  private func bare(_ l: CALayer) -> Bool {
    if !l.draws() { return true }; let kind = ObjectIdentifier(type(of: l.delegate.map { $0 as AnyObject } ?? l)); if artists.contains(kind) { return false }
    let p = l.shown ?? LayerPicture(); l.shown = p; if p.probed == l.version { return p.empty }
    let c = CGContext(size: CGSize(width: 1, height: 1), scale: 1); l.draw(in: c); p.probed = l.version; p.empty = c.operations == 0; if !p.empty { artists.insert(kind) }; return p.empty
  }
  private var artists = Set<ObjectIdentifier>()
}

extension CALayer {
  /// Where a layer's own picture lies, shadow and overhanging lines included.
  package func reach(_ v: Values) -> CGRect {
    var r = v.bounds; if let s = self as? CAShapeLayer, let p = v.path { let w = v.stroke == nil ? 0 : v.line * (s.lineJoin == .miter ? 1.5 : 0.75) + 1, b = p.boundingBoxOfPath; if !b.isNull { let q = b.insetBy(dx: -w, dy: -w); r = v.background == nil && v.contents == nil && v.border == 0 ? q : r.union(q) } else if v.background == nil { return .null } }
    if v.shadowOpacity > 0 { let k = v.shadowRadius * 3 + 1; r = r.union((v.shadowPath?.boundingBoxOfPath ?? r).offsetBy(dx: v.shadowOffset.width, dy: v.shadowOffset.height).insetBy(dx: -k, dy: -k)) }; return r
  }
  /// A number for what an animated layer looks like right now, leaving out where it is.
  fileprivate func look(_ v: Values) -> Int {
    var h = Hasher(); h.combine(version); h.combine(v.corner); h.combine(v.border); h.combine(v.shadowOpacity); h.combine(v.shadowRadius); h.combine(v.line); h.combine(v.from); h.combine(v.to); h.combine(v.dashPhase); for c in [v.background, v.borderColor, v.shadowColor, v.fill, v.stroke] { h.combine(c?.hash ?? 0) }; for c in v.colors ?? [] { h.combine(c.hash) }; h.combine(v.locations); h.combine(v.start.x); h.combine(v.start.y); h.combine(v.end.x); h.combine(v.end.y); if let p = v.path { h.combine(ObjectIdentifier(p)) }; return h.finalize() & ~1
  }
}

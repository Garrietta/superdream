// The layer tree: what each layer holds, and what its running animations make of it at a given moment.
@_exported import Metal

/// Stands in for Objective-C selectors. The build turns #selector(name) into Selector(Class.name).
public struct Selector {
  let call: @MainActor (AnyObject, Any?, Any?) -> Void
  public init<T: AnyObject>(_ f: @escaping @MainActor (T) -> @MainActor () -> Void) { call = { o, _, _ in if let o = o as? T { f(o)() } } }
  public init<T: AnyObject, A>(_ f: @escaping @MainActor (T) -> @MainActor (A) -> Void) { call = { o, a, _ in if let o = o as? T, let a = a as? A { f(o)(a) } } }
  public init<T: AnyObject, A, B>(_ f: @escaping @MainActor (T) -> @MainActor (A, B) -> Void) { call = { o, a, b in if let o = o as? T, let a = a as? A, let b = b as? B { f(o)(a, b) } } }
  @MainActor package func send(to o: AnyObject, _ a: Any? = nil, _ b: Any? = nil) { call(o, a, b) }
}
public struct CALayerContentsGravity: Hashable, Sendable { let id: String; public static let resize = Self(id: "resize"), resizeAspect = Self(id: "fit"), resizeAspectFill = Self(id: "fill"), center = Self(id: "center"), top = Self(id: "top"), bottom = Self(id: "bottom"), left = Self(id: "left"), right = Self(id: "right"), topLeft = Self(id: "tl"), topRight = Self(id: "tr"), bottomLeft = Self(id: "bl"), bottomRight = Self(id: "br") }
public struct CALayerContentsFilter: Hashable, Sendable { let id: Int; public static let linear = Self(id: 0), nearest = Self(id: 1), trilinear = Self(id: 2) }
public struct CALayerCornerCurve: Hashable, Sendable { let id: Int; public static let circular = Self(id: 0), continuous = Self(id: 1) }
public struct CACornerMask: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let layerMinXMinYCorner = Self(rawValue: 1), layerMaxXMinYCorner = Self(rawValue: 2), layerMinXMaxYCorner = Self(rawValue: 4), layerMaxXMaxYCorner = Self(rawValue: 8) }
public struct CAShapeLayerLineCap: Hashable, Sendable { package let cap: CGLineCap; public static let butt = Self(cap: .butt), round = Self(cap: .round), square = Self(cap: .square) }
public struct CAShapeLayerLineJoin: Hashable, Sendable { package let join: CGLineJoin; public static let miter = Self(join: .miter), round = Self(join: .round), bevel = Self(join: .bevel) }
public struct CAShapeLayerFillRule: Hashable, Sendable { package let rule: CGPathFillRule; public static let nonZero = Self(rule: .winding), evenOdd = Self(rule: .evenOdd) }
public struct CAGradientLayerType: Hashable, Sendable { package let id: Int; public static let axial = Self(id: 0), radial = Self(id: 1), conic = Self(id: 2) }
public protocol CAAction { func run(forKey: String, object: Any, arguments: [AnyHashable: Any]?) }
extension NSNull: CAAction { public func run(forKey: String, object: Any, arguments: [AnyHashable: Any]?) {} }
extension CAAnimation: CAAction { public func run(forKey key: String, object: Any, arguments: [AnyHashable: Any]?) { (object as? CALayer)?.add(self, forKey: key) } }
public protocol CALayerDelegate: AnyObject { func display(_ layer: CALayer); func draw(_ layer: CALayer, in ctx: CGContext); func layoutSublayers(of layer: CALayer); func action(for layer: CALayer, forKey event: String) -> CAAction? }
extension CALayerDelegate { public func display(_ layer: CALayer) {}; public func draw(_ layer: CALayer, in ctx: CGContext) {}; public func layoutSublayers(of layer: CALayer) {}; public func action(for layer: CALayer, forKey event: String) -> CAAction? { nil } }

/// Whether two outlines are the same one. Views often set an equal path again on every frame.
private func same(_ a: CGPath?, _ b: CGPath?) -> Bool { a === b && !(a is CGMutablePath) || a != nil && b != nil && a!.steps == b!.steps }
open class CALayer: NSObject, @unchecked Sendable {
  /// Everything that can move. Kept together so that an animated copy is one assignment.
  package struct Values {
    var bounds = CGRect.zero, position = CGPoint.zero, anchor = CGPoint(x: 0.5, y: 0.5), transform = CATransform3DIdentity, opacity: Float = 1, z: CGFloat = 0
    var background: CGColor?, corner: CGFloat = 0, border: CGFloat = 0, borderColor: CGColor? = .black
    var shadowColor: CGColor? = .black, shadowOpacity: Float = 0, shadowOffset = CGSize(width: 0, height: -3), shadowRadius: CGFloat = 3, shadowPath: CGPath?
    var contents: Any?
    // Shapes
    var path: CGPath?, fill: CGColor? = .black, stroke: CGColor?, line: CGFloat = 1, from: CGFloat = 0, to: CGFloat = 1, dashPhase: CGFloat = 0
    // Gradients
    var colors: [CGColor]?, locations: [Double]?, start = CGPoint(x: 0.5, y: 0), end = CGPoint(x: 0.5, y: 1)
    mutating func shift(_ x: CGFloat, _ y: CGFloat) { position.x += x; position.y += y }

    private var parts: (x: CGFloat, y: CGFloat, sx: CGFloat, sy: CGFloat, r: CGFloat) { let t = transform; return (t.m41, t.m42, hypot(t.m11, t.m12), hypot(t.m21, t.m22) * (t.m11 * t.m22 - t.m12 * t.m21 < 0 ? -1 : 1), atan2(t.m12, t.m11)) }
    private mutating func build(_ p: (x: CGFloat, y: CGFloat, sx: CGFloat, sy: CGFloat, r: CGFloat)) { transform = CATransform3DMakeAffineTransform(CGAffineTransform(scaleX: p.sx, y: p.sy).concatenating(.init(rotationAngle: p.r)).concatenating(.init(translationX: p.x, y: p.y))) }
    package func get(_ key: String) -> CAValue? {
      let p = parts
      switch key {
      case "opacity": return .number(Double(opacity)); case "position": return .point(position); case "position.x": return .number(Double(position.x)); case "position.y": return .number(Double(position.y))
      case "bounds": return .rect(bounds); case "bounds.size": return .size(bounds.size); case "bounds.size.width": return .number(Double(bounds.width)); case "bounds.size.height": return .number(Double(bounds.height)); case "bounds.origin": return .point(bounds.origin)
      case "transform": return .transform(transform); case "transform.scale", "transform.scale.x": return .number(Double(p.sx)); case "transform.scale.y": return .number(Double(p.sy)); case "transform.rotation", "transform.rotation.z": return .number(Double(p.r))
      case "transform.translation.x": return .number(Double(p.x)); case "transform.translation.y": return .number(Double(p.y)); case "transform.translation": return .size(CGSize(width: p.x, height: p.y))
      case "backgroundColor": return background.map { .color($0) }; case "cornerRadius": return .number(Double(corner)); case "borderWidth": return .number(Double(border)); case "borderColor": return borderColor.map { .color($0) }
      case "shadowOpacity": return .number(Double(shadowOpacity)); case "shadowRadius": return .number(Double(shadowRadius)); case "shadowPath": return shadowPath.map { .path($0) }; case "contents": return CAValue(contents)
      case "path": return path.map { .path($0) }; case "fillColor": return fill.map { .color($0) }; case "strokeColor": return stroke.map { .color($0) }; case "lineWidth": return .number(Double(line)); case "strokeStart": return .number(Double(from)); case "strokeEnd": return .number(Double(to)); case "lineDashPhase": return .number(Double(dashPhase))
      case "colors": return colors.map { .list($0.map { .color($0) }) }; case "locations": return locations.map { .list($0.map { .number($0) }) }; case "startPoint": return .point(start); case "endPoint": return .point(end)
      default: return nil
      }
    }
    package mutating func set(_ key: String, _ v: CAValue, add: Bool = false) {
      var v = v; if add, let here = get(key) { v = here.plus(v) }
      var p = parts
      switch (key, v) {
      case ("opacity", .number(let n)): opacity = Float(n); case ("position", .point(let q)): position = q; case ("position.x", .number(let n)): position.x = CGFloat(n); case ("position.y", .number(let n)): position.y = CGFloat(n)
      case ("bounds", .rect(let r)): bounds = r; case ("bounds.size", .size(let s)): bounds.size = s; case ("bounds.size.width", .number(let n)): bounds.size.width = CGFloat(n); case ("bounds.size.height", .number(let n)): bounds.size.height = CGFloat(n); case ("bounds.origin", .point(let q)): bounds.origin = q
      case ("transform", .transform(let t)): transform = t; case ("transform.scale", .number(let n)): p.sx = CGFloat(n); p.sy = CGFloat(n); build(p); case ("transform.scale.x", .number(let n)): p.sx = CGFloat(n); build(p); case ("transform.scale.y", .number(let n)): p.sy = CGFloat(n); build(p)
      case ("transform.rotation", .number(let n)), ("transform.rotation.z", .number(let n)): p.r = CGFloat(n); build(p); case ("transform.translation.x", .number(let n)): transform.m41 = CGFloat(n); case ("transform.translation.y", .number(let n)): transform.m42 = CGFloat(n); case ("transform.translation", .size(let s)): (transform.m41, transform.m42) = (s.width, s.height)
      case ("backgroundColor", .color(let c)): background = c; case ("cornerRadius", .number(let n)): corner = CGFloat(n); case ("borderWidth", .number(let n)): border = CGFloat(n); case ("borderColor", .color(let c)): borderColor = c
      case ("shadowOpacity", .number(let n)): shadowOpacity = Float(n); case ("shadowRadius", .number(let n)): shadowRadius = CGFloat(n); case ("shadowPath", .path(let q)): shadowPath = q; case ("contents", .image(let i)): contents = i
      case ("path", .path(let q)): path = q; case ("fillColor", .color(let c)): fill = c; case ("strokeColor", .color(let c)): stroke = c; case ("lineWidth", .number(let n)): line = CGFloat(n); case ("strokeStart", .number(let n)): from = CGFloat(n); case ("strokeEnd", .number(let n)): to = CGFloat(n); case ("lineDashPhase", .number(let n)): dashPhase = CGFloat(n)
      case ("colors", .list(let l)): colors = l.compactMap { if case .color(let c) = $0 { c } else { nil } }; case ("locations", .list(let l)): locations = l.compactMap { if case .number(let n) = $0 { n } else { nil } }; case ("startPoint", .point(let q)): start = q; case ("endPoint", .point(let q)): end = q
      default: break
      }
    }
  }
  package var model = Values()
  /// What the compositor remembers about this layer.
  package var shown: LayerPicture?
  /// Raised by anything that changes the picture, so idle frames cost nothing.
  nonisolated(unsafe) package static var changes = 0
  /// Raised when this layer must be drawn again, as opposed to moved.
  package var version = 0
  package func move() { CALayer.changes &+= 1 }
  package func touch() { version &+= 1; CALayer.changes &+= 1 }

  public var bounds: CGRect { get { model.bounds } set { if newValue == model.bounds { return }; let old = model.bounds.size; model.bounds = newValue; if old != newValue.size { touch(); setNeedsLayout(); if needsDisplayOnBoundsChange { setNeedsDisplay() } } else { move() } } }
  public var position: CGPoint { get { model.position } set { if newValue != model.position { model.position = newValue; move() } } }
  public var anchorPoint: CGPoint { get { model.anchor } set { if newValue != model.anchor { model.anchor = newValue; move() } } }
  public var zPosition: CGFloat { get { model.z } set { if newValue != model.z { model.z = newValue; move() } } }
  public var transform: CATransform3D { get { model.transform } set { if newValue != model.transform { model.transform = newValue; move() } } }
  public var sublayerTransform = CATransform3DIdentity { didSet { move() } }
  public func affineTransform() -> CGAffineTransform { CATransform3DGetAffineTransform(transform) }
  public func setAffineTransform(_ t: CGAffineTransform) { transform = CATransform3DMakeAffineTransform(t) }
  public var frame: CGRect {
    get { let b = model.bounds, a = model.anchor; return CGRect(x: -b.width * a.x, y: -b.height * a.y, width: b.width, height: b.height).applying(affineTransform()).offsetBy(dx: model.position.x, dy: model.position.y) }
    set { let a = model.anchor; if CATransform3DIsIdentity(transform) { bounds = CGRect(origin: bounds.origin, size: newValue.size) } else { let s = newValue.size.applying(affineTransform().inverted()); bounds = CGRect(origin: bounds.origin, size: CGSize(width: abs(s.width), height: abs(s.height))) }; position = CGPoint(x: newValue.minX + newValue.width * a.x, y: newValue.minY + newValue.height * a.y) }
  }
  public var opacity: Float { get { model.opacity } set { if newValue != model.opacity { model.opacity = newValue; move() } } }
  public var isHidden = false { didSet { if isHidden != oldValue { move() } } }
  public var masksToBounds = false { didSet { if masksToBounds != oldValue { touch() } } }
  public var mask: CALayer? { didSet { if mask === oldValue { return }; oldValue?.superlayer = nil; mask?.superlayer = self; move() } }
  public var backgroundColor: CGColor? { get { model.background } set { if newValue != model.background { model.background = newValue; touch() } } }
  public var cornerRadius: CGFloat { get { model.corner } set { if newValue != model.corner { model.corner = newValue; touch() } } }
  public var cornerCurve = CALayerCornerCurve.circular
  public var maskedCorners: CACornerMask = [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner] { didSet { if maskedCorners != oldValue { touch() } } }
  public var borderWidth: CGFloat { get { model.border } set { if newValue != model.border { model.border = newValue; touch() } } }
  public var borderColor: CGColor? { get { model.borderColor } set { if newValue != model.borderColor { model.borderColor = newValue; touch() } } }
  public var shadowColor: CGColor? { get { model.shadowColor } set { if newValue != model.shadowColor { model.shadowColor = newValue; touch() } } }
  public var shadowOpacity: Float { get { model.shadowOpacity } set { if newValue != model.shadowOpacity { model.shadowOpacity = newValue; touch() } } }
  public var shadowOffset: CGSize { get { model.shadowOffset } set { if newValue != model.shadowOffset { model.shadowOffset = newValue; touch() } } }
  public var shadowRadius: CGFloat { get { model.shadowRadius } set { if newValue != model.shadowRadius { model.shadowRadius = newValue; touch() } } }
  public var shadowPath: CGPath? { get { model.shadowPath } set { if !same(newValue, model.shadowPath) { model.shadowPath = newValue?.settled; touch() } } }
  public var contents: Any? { get { model.contents } set { if let a = newValue as? CGImage, let b = model.contents as? CGImage, a === b { return }; if newValue == nil, model.contents == nil { return }; model.contents = newValue; touch() } }
  public var contentsGravity = CALayerContentsGravity.resize { didSet { if contentsGravity != oldValue { touch() } } }
  public var contentsScale: CGFloat = 1 { didSet { if contentsScale != oldValue { touch() } } }
  public var contentsRect = CGRect(x: 0, y: 0, width: 1, height: 1) { didSet { if contentsRect != oldValue { touch() } } }
  public var contentsCenter = CGRect(x: 0, y: 0, width: 1, height: 1)
  public var magnificationFilter = CALayerContentsFilter.linear { didSet { if magnificationFilter != oldValue { touch() } } }
  public var minificationFilter = CALayerContentsFilter.linear
  public var compositingFilter: Any?, filters: [Any]?, isOpaque = false, isGeometryFlipped = false, isDoubleSided = true, drawsAsynchronously = false, shouldRasterize = false, rasterizationScale: CGFloat = 1, allowsEdgeAntialiasing = false, allowsGroupOpacity = true
  public var needsDisplayOnBoundsChange = false, name: String?, actions: [String: CAAction]?, style: [AnyHashable: Any]?
  public weak var delegate: CALayerDelegate?
  public var speed: Float = 1, timeOffset: CFTimeInterval = 0, beginTime: CFTimeInterval = 0

  public required override init() { super.init() }
  public init(layer: Any) { super.init(); if let l = layer as? CALayer { model = l.model; (contentsScale, contentsGravity, cornerCurve, maskedCorners, masksToBounds) = (l.contentsScale, l.contentsGravity, l.cornerCurve, l.maskedCorners, l.masksToBounds) } }
  public required init?(coder: NSCoder) { nil }

  // MARK: Tree
  public private(set) var sublayers: [CALayer]?
  public internal(set) weak var superlayer: CALayer?
  private func place(_ l: CALayer, _ i: Int) { var i = i; if l.superlayer === self, let k = sublayers?.firstIndex(where: { $0 === l }), k < i { i -= 1 }; l.removeFromSuperlayer(); l.superlayer = self; if sublayers == nil { sublayers = [] }; sublayers!.insert(l, at: min(max(0, i), sublayers!.count)); move() }
  public func addSublayer(_ l: CALayer) { place(l, Int.max - 1) }
  public func insertSublayer(_ l: CALayer, at i: UInt32) { place(l, Int(i)) }
  public func insertSublayer(_ l: CALayer, below o: CALayer?) { place(l, sublayers?.firstIndex { $0 === o } ?? 0) }
  public func insertSublayer(_ l: CALayer, above o: CALayer?) { place(l, (sublayers?.firstIndex { $0 === o }).map { $0 + 1 } ?? Int.max - 1) }
  public func replaceSublayer(_ o: CALayer, with n: CALayer) { let i = sublayers?.firstIndex { $0 === o }; o.removeFromSuperlayer(); if let i { place(n, i) } }
  public func removeFromSuperlayer() { guard let s = superlayer else { return }; s.sublayers?.removeAll { $0 === self }; if s.mask === self { s.mask = nil }; superlayer = nil; s.move() }
  public func convert(_ p: CGPoint, from l: CALayer?) -> CGPoint { l.map { convert($0.toRoot(p), from: nil) } ?? fromRoot(p) }
  public func convert(_ p: CGPoint, to l: CALayer?) -> CGPoint { let r = toRoot(p); return l?.fromRoot(r) ?? r }
  package var toParent: CGAffineTransform { let b = model.bounds, a = model.anchor; return CGAffineTransform(translationX: -b.minX - b.width * a.x, y: -b.minY - b.height * a.y).concatenating(affineTransform()).concatenating(.init(translationX: model.position.x, y: model.position.y)) }
  private func toRoot(_ p: CGPoint) -> CGPoint { var p = p, l: CALayer? = self; while let k = l { p = p.applying(k.toParent); l = k.superlayer }; return p }
  private func fromRoot(_ p: CGPoint) -> CGPoint { var t = CGAffineTransform.identity, l: CALayer? = self; while let k = l { t = t.concatenating(k.toParent); l = k.superlayer }; return p.applying(t.inverted()) }

  // MARK: Layout and drawing
  package var laidOut = true, drawn = true
  public func setNeedsLayout() { if laidOut { laidOut = false; CALayer.changes &+= 1 } }
  public func layoutIfNeeded() { if !laidOut { laidOut = true; layoutSublayers() }; for l in sublayers ?? [] { l.layoutIfNeeded() } }
  open func layoutSublayers() { delegate?.layoutSublayers(of: self) }
  public func setNeedsDisplay() { drawn = false; touch() }
  public func setNeedsDisplay(_ r: CGRect) { setNeedsDisplay() }
  public func needsDisplay() -> Bool { !drawn }
  public func displayIfNeeded() {}
  open func draw(in c: CGContext) { delegate?.draw(self, in: c) }
  open func display() { delegate?.display(self) }
  /// Whether `draw(in:)` has anything to say. Views answer for their class.
  package var draws: () -> Bool = { false }

  // MARK: Animation
  private var running = [(key: String, a: CAAnimation, done: (() -> Void)?)]()
  package var isAnimating: Bool { !running.isEmpty }
  open class func defaultValue(forKey key: String) -> Any? { nil }
  open class func needsDisplay(forKey key: String) -> Bool { false }
  public func add(_ a: CAAnimation, forKey key: String?) {
    let key = key ?? "\(ObjectIdentifier(a))"; removeAnimation(forKey: key); let now = localTime; a.started = now; if a.beginTime == 0 { a.beginTime = now }
    if let s = a as? CASpringAnimation, s.duration == 0 { s.duration = s.settlingDuration }
    running.append((key, a, CATransaction.track())); a.delegate?.animationDidStart(a); move()
  }
  public func convertTime(_ t: CFTimeInterval, from l: CALayer?) -> CFTimeInterval { t }
  public func convertTime(_ t: CFTimeInterval, to l: CALayer?) -> CFTimeInterval { t }
  private var localTime: Double { speed == 0 ? timeOffset : CACurrentMediaTime() }
  public func animation(forKey k: String) -> CAAnimation? { running.first { $0.key == k }?.a }
  public func animationKeys() -> [String]? { running.isEmpty ? nil : running.map(\.key) }
  private func stop(_ keep: (String) -> Bool, finished: Bool) { let gone = running.filter { !keep($0.key) }; if gone.isEmpty { return }; running.removeAll { !keep($0.key) }; move(); for g in gone { g.a.delegate?.animationDidStop(g.a, finished: finished); g.done?() } }
  public func removeAnimation(forKey k: String) { stop({ $0 != k }, finished: false) }
  public func removeAllAnimations() { stop({ _ in false }, finished: false) }
  /// The values on screen at this moment. Ended animations leave here.
  package func now(_ t: Double) -> Values {
    if running.isEmpty { return model }; var v = model; let t = speed == 0 ? timeOffset : t; var over = [String]()
    for (k, a, _) in running { a.apply(t, to: &v, self); if a.finished(t), a.isRemovedOnCompletion { over.append(k) } }
    if !over.isEmpty { stop({ !over.contains($0) }, finished: true) }; return v
  }
  public func presentation() -> Self? { let c = Self.init(); c.model = running.isEmpty ? model : { var v = model; for (_, a, _) in running { a.apply(localTime, to: &v, self) }; return v }(); c.contentsScale = contentsScale; return c }
  public func modelLayer() -> Self { self }
  public func value(forKeyPath k: String) -> Any? { switch model.get(k) { case .number(let n): CGFloat(n); case .point(let p): p; case .rect(let r): r; case .color(let c): c; default: nil } }
  public func setValue(_ v: Any?, forKeyPath k: String) { if let v = CAValue(v) { model.set(k, v); touch() } }
}
public class CAShapeLayer: CALayer, @unchecked Sendable {
  public var path: CGPath? { get { model.path } set { if !same(newValue, model.path) { model.path = newValue?.settled; touch() } } }
  public var fillColor: CGColor? { get { model.fill } set { if newValue != model.fill { model.fill = newValue; touch() } } }
  public var strokeColor: CGColor? { get { model.stroke } set { if newValue != model.stroke { model.stroke = newValue; touch() } } }
  public var lineWidth: CGFloat { get { model.line } set { if newValue != model.line { model.line = newValue; touch() } } }
  public var strokeStart: CGFloat { get { model.from } set { if newValue != model.from { model.from = newValue; touch() } } }
  public var strokeEnd: CGFloat { get { model.to } set { if newValue != model.to { model.to = newValue; touch() } } }
  public var lineDashPhase: CGFloat { get { model.dashPhase } set { if newValue != model.dashPhase { model.dashPhase = newValue; touch() } } }
  public var lineDashPattern: [NSNumber]? { didSet { if lineDashPattern != oldValue { touch() } } }
  public var lineCap = CAShapeLayerLineCap.butt { didSet { if lineCap != oldValue { touch() } } }
  public var lineJoin = CAShapeLayerLineJoin.miter { didSet { if lineJoin != oldValue { touch() } } }
  public var miterLimit: CGFloat = 10 { didSet { if miterLimit != oldValue { touch() } } }
  public var fillRule = CAShapeLayerFillRule.nonZero { didSet { if fillRule != oldValue { touch() } } }
}
public class CAGradientLayer: CALayer, @unchecked Sendable {
  public var colors: [Any]? { get { model.colors } set { let c = newValue?.compactMap { $0 as? CGColor }; if c != model.colors { model.colors = c; touch() } } }
  public var locations: [NSNumber]? { get { model.locations?.map { NSNumber(value: $0) } } set { let l = newValue?.map(\.doubleValue); if l != model.locations { model.locations = l; touch() } } }
  public var startPoint: CGPoint { get { model.start } set { if newValue != model.start { model.start = newValue; touch() } } }
  public var endPoint: CGPoint { get { model.end } set { if newValue != model.end { model.end = newValue; touch() } } }
  public var type = CAGradientLayerType.axial { didSet { if type != oldValue { touch() } } }
}
public protocol CAMetalDrawable: MTLDrawable { var layer: CAMetalLayer { get } }
public final class CAMetalLayer: CALayer, @unchecked Sendable {
  public var device: MTLDevice? = ReverieGPU.shared, pixelFormat = MTLPixelFormat.bgra8Unorm, framebufferOnly = true, maximumDrawableCount = 3, presentsWithTransaction = false, allowsNextDrawableTimeout = true, colorspace: CGColorSpace?, displaySyncEnabled = true, wantsExtendedDynamicRangeContent = false
  public var drawableSize = CGSize.zero
  public required init() { super.init(); isOpaque = true }
  public override init(layer: Any) { super.init(layer: layer) }
  public required init?(coder: NSCoder) { nil }
  public var preferredDevice: MTLDevice? { device }
  private final class Sheet: CAMetalDrawable { let texture: MTLTexture; unowned let layer: CAMetalLayer; var busy = false; init(_ t: MTLTexture, _ l: CAMetalLayer) { (texture, layer) = (t, l) }; func present(with c: MTLCommandBuffer) { layer.show(self) } }
  private var sheets = [Sheet](), turn = 0
  /// The newest finished picture, for the compositor.
  package private(set) var front: MTLTexture?
  public func nextDrawable() -> CAMetalDrawable? {
    let w = Int(drawableSize.width.rounded()), h = Int(drawableSize.height.rounded()); guard let device = device ?? ReverieGPU.shared, w > 0, h > 0 else { return nil }
    if sheets.first.map({ $0.texture.width != w || $0.texture.height != h || $0.texture.pixelFormat != pixelFormat }) ?? true {
      let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: pixelFormat, width: w, height: h, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
      sheets = (0..<3).compactMap { _ in device.makeTexture(descriptor: d).map { Sheet($0, self) } }; turn = 0
    }
    if sheets.isEmpty { return nil }; turn = (turn + 1) % sheets.count; return sheets[turn]
  }
  private func show(_ s: Sheet) { front = s.texture; move() }
}

public final class CADisplayLink: NSObject, @unchecked Sendable {
  private weak var target: AnyObject?; private let selector: Selector
  public var isPaused = false, preferredFramesPerSecond = 0, preferredFrameRateRange = CAFrameRateRange.default
  public private(set) var timestamp = 0.0, targetTimestamp = 0.0, duration = 1.0 / 60
  nonisolated(unsafe) private static var all = [CADisplayLink]()
  /// Frames per second that the screen runs at. The host keeps it current.
  nonisolated(unsafe) public static var screenRate = 60.0
  private var due = 0.0
  public init(target: Any, selector: Selector) { self.target = target as AnyObject; self.selector = selector }
  public func add(to: RunLoop, forMode: RunLoop.Mode) { if !Self.all.contains(where: { $0 === self }) { Self.all.append(self) } }
  public func remove(from: RunLoop, forMode: RunLoop.Mode) { invalidate() }
  public func invalidate() { Self.all.removeAll { $0 === self } }
  /// The fastest rate any running link asks for.
  package static var wanted: Double { all.filter { !$0.isPaused }.map(\.rate).max() ?? 0 }
  private var rate: Double { let p = Double(preferredFrameRateRange.preferred ?? preferredFrameRateRange.maximum); return p > 0 ? p : preferredFramesPerSecond > 0 ? Double(preferredFramesPerSecond) : 60 }
  @MainActor package static func tick(_ now: Double, next: Double) {
    for l in all where !l.isPaused {
      if l.target == nil { l.invalidate(); continue }
      let step = 1 / l.rate; if now < l.due - 0.25 / screenRate { continue }; l.due = max(l.due + step, now + step - 0.5 / screenRate)
      (l.timestamp, l.targetTimestamp, l.duration) = (now, max(next, now + 1 / screenRate), 1 / screenRate); if let t = l.target { l.selector.send(to: t, l) }
    }
  }
}

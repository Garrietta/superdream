// A view tree with frames, hit testing, touches and property animation. Everything is laid out by hand in
// this game, so there are no constraints.

/// Not an NSObject: that one's initializer may run on any thread, which these classes must not.
@preconcurrency @MainActor open class UIResponder: Hashable {
  public init() {}
  public nonisolated static func == (a: UIResponder, b: UIResponder) -> Bool { a === b }
  public nonisolated func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
  public nonisolated func isEqual(_ o: Any?) -> Bool { o.map { $0 as AnyObject === self } ?? false }
  open var next: UIResponder? { nil }
  open var canBecomeFirstResponder: Bool { false }
  public var isFirstResponder: Bool { false }
  @discardableResult open func becomeFirstResponder() -> Bool { false }
  @discardableResult open func resignFirstResponder() -> Bool { true }
  open func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { next?.touchesBegan(touches, with: event) }
  open func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { next?.touchesMoved(touches, with: event) }
  open func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { next?.touchesEnded(touches, with: event) }
  open func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { next?.touchesCancelled(touches, with: event) }
  // Spoken descriptions are kept for a later bridge to Android's accessibility service.
  open var isAccessibilityElement = false, accessibilityLabel: String?, accessibilityValue: String?, accessibilityHint: String?, accessibilityTraits = UIAccessibilityTraits(), accessibilityFrame = CGRect.zero, accessibilityElements: [Any]?, accessibilityElementsHidden = false, accessibilityViewIsModal = false, accessibilityIdentifier: String?
  open var accessibilityCustomActions: [UIAccessibilityCustomAction]?, accessibilityActivationPoint = CGPoint.zero, accessibilityFrameInContainerSpace = CGRect.zero, accessibilityNavigationStyle = 0, shouldGroupAccessibilityChildren = false, accessibilityRespondsToUserInteraction = true, accessibilityLanguage: String?, accessibilityUserInputLabels: [String]!, accessibilityPath: UIBezierPath?
  open func accessibilityActivate() -> Bool { false }
  public func perform(_ s: Selector, with a: Any?, afterDelay d: TimeInterval) { DispatchQueue.main.asyncAfter(deadline: .now() + d) { [weak self] in if let self { s.send(to: self, a) } } }
  open func accessibilityPerformEscape() -> Bool { false }
  open func accessibilityPerformMagicTap() -> Bool { false }
  open func accessibilityIncrement() {}
  open func accessibilityDecrement() {}
  open func accessibilityScroll(_ d: UIAccessibilityScrollDirection) -> Bool { false }
  open func accessibilityElementDidBecomeFocused() {}
}
public enum UIAccessibilityScrollDirection: Int, Sendable { case right = 1, left, up, down, next, previous }
public struct UIAccessibilityTraits: OptionSet, Sendable {
  public let rawValue: UInt64; public init(rawValue: UInt64) { self.rawValue = rawValue }
  public static let none = Self([]), button = Self(rawValue: 1), link = Self(rawValue: 2), image = Self(rawValue: 4), selected = Self(rawValue: 8), staticText = Self(rawValue: 64), notEnabled = Self(rawValue: 256), header = Self(rawValue: 1 << 16), adjustable = Self(rawValue: 1 << 12), updatesFrequently = Self(rawValue: 1 << 9), allowsDirectInteraction = Self(rawValue: 1 << 13), summaryElement = Self(rawValue: 1 << 7), playsSound = Self(rawValue: 16), startsMediaSession = Self(rawValue: 1 << 11), tabBar = Self(rawValue: 1 << 15), causesPageTurn = Self(rawValue: 1 << 14)
}
@preconcurrency @MainActor open class UIAccessibilityElement: UIResponder { public weak var accessibilityContainer: AnyObject?; public init(accessibilityContainer: Any) { self.accessibilityContainer = accessibilityContainer as AnyObject; super.init() } }
@preconcurrency @MainActor public final class UIAccessibilityCustomAction: NSObject { public let name: String; let run: (UIAccessibilityCustomAction) -> Bool; public init(name: String, image: UIImage? = nil, actionHandler: @escaping (UIAccessibilityCustomAction) -> Bool) { (self.name, run) = (name, actionHandler) }; public init(name: String, target: Any?, selector: Selector) { self.name = name; weak var t = target as AnyObject?; run = { a in if let t { selector.send(to: t, a) }; return true } } }
@preconcurrency @MainActor public enum UIAccessibility {
  public struct Notification: Sendable { let id: Int; public static let announcement = Self(id: 0), screenChanged = Self(id: 1), layoutChanged = Self(id: 2), pageScrolled = Self(id: 3) }
  nonisolated(unsafe) public static var isReduceMotionEnabled = false, isVoiceOverRunning = false, isDarkerSystemColorsEnabled = false, isReduceTransparencyEnabled = false, isBoldTextEnabled = false, isSwitchControlRunning = false, isInvertColorsEnabled = false, prefersCrossFadeTransitions = false
  nonisolated public static let reduceMotionStatusDidChangeNotification = NSNotification.Name("ReduceMotion"), darkerSystemColorsStatusDidChangeNotification = NSNotification.Name("DarkerColors"), voiceOverStatusDidChangeNotification = NSNotification.Name("VoiceOver"), reduceTransparencyStatusDidChangeNotification = NSNotification.Name("ReduceTransparency"), announcementDidFinishNotification = NSNotification.Name("AnnouncementDone")
  /// The host speaks announcements.
  public static var announce: ((String) -> Void)?
  public static func post(notification n: Notification, argument: Any?) { if n.id == 0, let s = argument as? String { announce?(s) } }
  public static func convertToScreenCoordinates(_ r: CGRect, in v: UIView) -> CGRect { v.convert(r, to: nil) }
}

public enum UIUserInterfaceStyle: Int, Sendable { case unspecified = 0, light, dark }
public enum UIUserInterfaceSizeClass: Int, Sendable { case unspecified = 0, compact, regular }
public enum UIAccessibilityContrast: Int, Sendable { case unspecified = -1, normal, high }
public enum UIUserInterfaceLayoutDirection: Int, Sendable { case leftToRight = 0, rightToLeft }
public struct UIContentSizeCategory: Hashable, Comparable, Sendable { let n: Int; public static let extraSmall = Self(n: 0), small = Self(n: 1), medium = Self(n: 2), large = Self(n: 3), extraLarge = Self(n: 4), extraExtraLarge = Self(n: 5), extraExtraExtraLarge = Self(n: 6), accessibilityMedium = Self(n: 7), accessibilityLarge = Self(n: 8), accessibilityExtraLarge = Self(n: 9), accessibilityExtraExtraLarge = Self(n: 10), accessibilityExtraExtraExtraLarge = Self(n: 11); public static func < (a: Self, b: Self) -> Bool { a.n < b.n }; public var isAccessibilityCategory: Bool { n > 6 } }
public final class UITraitCollection: NSObject, @unchecked Sendable {
  nonisolated(unsafe) public static var textScale: CGFloat = 1
  nonisolated(unsafe) public static var current = UITraitCollection()
  public var userInterfaceStyle = UIUserInterfaceStyle.light, horizontalSizeClass = UIUserInterfaceSizeClass.compact, verticalSizeClass = UIUserInterfaceSizeClass.regular, accessibilityContrast = UIAccessibilityContrast.normal, layoutDirection = UIUserInterfaceLayoutDirection.leftToRight
  public var displayScale: CGFloat { UIScreen.density }
  public var preferredContentSizeCategory: UIContentSizeCategory { Self.textScale > 1.6 ? .accessibilityLarge : Self.textScale > 1.3 ? .extraExtraExtraLarge : Self.textScale > 1.1 ? .extraLarge : .large }
}
public protocol UITrait {}
public enum UITraitPreferredContentSizeCategory: UITrait {}
public enum UITraitUserInterfaceStyle: UITrait {}
public enum UITraitDisplayScale: UITrait {}
public enum UITraitAccessibilityContrast: UITrait {}
public protocol UITraitChangeRegistration {}
private struct Registration: UITraitChangeRegistration {}

public protocol UIInteraction: AnyObject {}
public struct UIReservedRegion: Sendable { public enum Kind: Sendable { case division }; public let frame: CGRect }
/// The hinge angle arrives from Android as an ordinary layout pass.
public final class UIHingeInteraction: UIInteraction { public init(_ f: @escaping (UIHingeInteraction, Any) -> Void) {}; public init() {} }

@preconcurrency @MainActor open class UIView: UIResponder, CALayerDelegate {
  public enum ContentMode: Int, Sendable { case scaleToFill = 0, scaleAspectFit, scaleAspectFill, redraw, center, top, bottom, left, right, topLeft, topRight, bottomLeft, bottomRight }
  public enum TintAdjustmentMode: Int, Sendable { case automatic = 0, normal, dimmed }
  public struct AutoresizingMask: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let flexibleLeftMargin = Self(rawValue: 1), flexibleWidth = Self(rawValue: 2), flexibleRightMargin = Self(rawValue: 4), flexibleTopMargin = Self(rawValue: 8), flexibleHeight = Self(rawValue: 16), flexibleBottomMargin = Self(rawValue: 32) }
  public struct AnimationOptions: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let layoutSubviews = Self(rawValue: 1), allowUserInteraction = Self(rawValue: 2), beginFromCurrentState = Self(rawValue: 4), `repeat` = Self(rawValue: 8), autoreverse = Self(rawValue: 16), curveEaseInOut = Self([]), curveEaseIn = Self(rawValue: 1 << 16), curveEaseOut = Self(rawValue: 2 << 16), curveLinear = Self(rawValue: 3 << 16), transitionCrossDissolve = Self(rawValue: 5 << 20) }
  open class var layerClass: AnyClass { CALayer.self }
  public let layer: CALayer
  public init(frame: CGRect) { layer = (Self.layerClass as! CALayer.Type).init(); super.init(); layer.delegate = self; layer.contentsScale = UIScreen.density; layer.draws = { [unowned self] in self.hasDrawing }; self.frame = frame }
  public convenience override init() { self.init(frame: .zero) }
  public required init?(coder: NSCoder) { nil }
  /// Found by comparing what `draw` leaves behind, see the compositor.
  open var hasDrawing: Bool { true }

  // MARK: Geometry
  public var frame: CGRect { get { layer.frame } set { let old = layer.bounds.size; Animator.change(layer, ["position", "bounds"]) { layer.frame = newValue }; resized(old) } }
  public var bounds: CGRect { get { layer.bounds } set { let old = layer.bounds.size; Animator.change(layer, ["bounds"]) { layer.bounds = newValue }; resized(old) } }
  public var center: CGPoint { get { layer.position } set { Animator.change(layer, ["position"]) { layer.position = newValue } } }
  public var transform: CGAffineTransform { get { layer.affineTransform() } set { Animator.change(layer, ["transform"]) { layer.setAffineTransform(newValue) } } }
  public var transform3D: CATransform3D { get { layer.transform } set { Animator.change(layer, ["transform"]) { layer.transform = newValue } } }
  public var autoresizingMask = AutoresizingMask(), autoresizesSubviews = true, translatesAutoresizingMaskIntoConstraints = true
  private func resized(_ old: CGSize) {
    let new = layer.bounds.size; if new == old { return }; setNeedsLayout(); if contentMode == .redraw { setNeedsDisplay() }; if !autoresizesSubviews { return }
    for v in subviews where !v.autoresizingMask.isEmpty && v.translatesAutoresizingMaskIntoConstraints {
      var f = v.frame; let m = v.autoresizingMask, dx = new.width - old.width, dy = new.height - old.height
      if m.contains(.flexibleWidth) { f.size.width += dx } else if m.contains(.flexibleLeftMargin) { f.origin.x += m.contains(.flexibleRightMargin) ? dx / 2 : dx }
      if m.contains(.flexibleHeight) { f.size.height += dy } else if m.contains(.flexibleTopMargin) { f.origin.y += m.contains(.flexibleBottomMargin) ? dy / 2 : dy }
      v.frame = f
    }
  }
  open func sizeThatFits(_ s: CGSize) -> CGSize { bounds.size }
  public func sizeToFit() { bounds.size = sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)) }
  open var intrinsicContentSize: CGSize { CGSize(width: -1, height: -1) }
  public static let noIntrinsicMetric: CGFloat = -1
  public func invalidateIntrinsicContentSize() {}
  public func systemLayoutSizeFitting(_ s: CGSize) -> CGSize { sizeThatFits(s) }
  open var safeAreaInsets: UIEdgeInsets { guard let w = window else { return .zero }; let f = convert(bounds, to: w), s = w.safeAreaInsets, b = w.bounds; return UIEdgeInsets(top: max(0, s.top - f.minY), left: max(0, s.left - f.minX), bottom: max(0, f.maxY - b.height + s.bottom), right: max(0, f.maxX - b.width + s.right)) }
  open func safeAreaInsetsDidChange() {}
  public var layoutMargins = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8), insetsLayoutMarginsFromSafeArea = true, preservesSuperviewLayoutMargins = false
  public func convert(_ p: CGPoint, to v: UIView?) -> CGPoint { layer.convert(p, to: v?.layer) }
  public func convert(_ p: CGPoint, from v: UIView?) -> CGPoint { layer.convert(p, from: v?.layer) }
  private func box(_ r: CGRect, _ f: (CGPoint) -> CGPoint) -> CGRect { let p = [f(CGPoint(x: r.minX, y: r.minY)), f(CGPoint(x: r.maxX, y: r.minY)), f(CGPoint(x: r.minX, y: r.maxY)), f(CGPoint(x: r.maxX, y: r.maxY))], x = p.map(\.x), y = p.map(\.y); return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!) }
  public func convert(_ r: CGRect, to v: UIView?) -> CGRect { box(r) { convert($0, to: v) } }
  public func convert(_ r: CGRect, from v: UIView?) -> CGRect { box(r) { convert($0, from: v) } }

  // MARK: Look
  public var alpha: CGFloat { get { CGFloat(layer.opacity) } set { Animator.change(layer, ["opacity"]) { layer.opacity = Float(newValue) } } }
  public var isHidden: Bool { get { layer.isHidden } set { layer.isHidden = newValue } }
  public var isOpaque = true; public var clipsToBounds: Bool { get { layer.masksToBounds } set { layer.masksToBounds = newValue } }
  open var backgroundColor: UIColor? { didSet { Animator.change(layer, ["backgroundColor"]) { layer.backgroundColor = backgroundColor?.cgColor } } }
  public var contentMode = ContentMode.scaleToFill { didSet { if contentMode != oldValue { setNeedsDisplay() } } }
  public var contentScaleFactor: CGFloat { get { layer.contentsScale } set { layer.contentsScale = newValue } }
  private var ownTint: UIColor?
  open var tintColor: UIColor! { get { ownTint ?? superview?.tintColor ?? .systemBlue } set { ownTint = newValue; tintColorDidChange() } }
  public var tintAdjustmentMode = TintAdjustmentMode.automatic
  open func tintColorDidChange() { setNeedsDisplay(); for v in subviews { v.tintColorDidChange() } }
  public var mask: UIView? { didSet { layer.mask = mask?.layer } }
  public var overrideUserInterfaceStyle = UIUserInterfaceStyle.unspecified, semanticContentAttribute = 0, accessibilityIgnoresInvertColors = false, directionalLayoutMargins = NSDirectionalEdgeInsets.zero, clearsContextBeforeDrawing = true, largeContentTitle: String?, showsLargeContentViewer = false
  public var traitCollection: UITraitCollection { .current }
  open func traitCollectionDidChange(_ previous: UITraitCollection?) {}
  public var effectiveUserInterfaceLayoutDirection: UIUserInterfaceLayoutDirection { .leftToRight }
  open func draw(_ rect: CGRect) {}
  public func setNeedsDisplay() { layer.setNeedsDisplay() }
  public func setNeedsDisplay(_ r: CGRect) { layer.setNeedsDisplay() }
  open nonisolated func draw(_ layer: CALayer, in c: CGContext) { MainActor.assumeIsolated { UIGraphicsPushContext(c); draw(bounds); UIGraphicsPopContext() } }
  open nonisolated func action(for layer: CALayer, forKey event: String) -> CAAction? { nil }
  public func snapshotView(afterScreenUpdates: Bool) -> UIView? { nil }
  public func drawHierarchy(in r: CGRect, afterScreenUpdates: Bool) -> Bool { false }

  // MARK: Tree
  public private(set) var subviews = [UIView]()
  public private(set) weak var superview: UIView?
  open var window: UIWindow? { superview?.window }
  public var tag = 0
  public func viewWithTag(_ t: Int) -> UIView? { if tag == t { return self }; for v in subviews { if let f = v.viewWithTag(t) { return f } }; return nil }
  public func isDescendant(of v: UIView) -> Bool { var s: UIView? = self; while let k = s { if k === v { return true }; s = k.superview }; return false }
  private func place(_ v: UIView, _ i: Int) {
    var i = i; if v === self { return }; if v.superview === self, let k = subviews.firstIndex(where: { $0 === v }) { if k < i { i -= 1 }; subviews.remove(at: k); v.layer.removeFromSuperlayer() } else { v.removeFromSuperview() }
    let had = v.superview === self, was = v.window; if !had { v.willMove(toSuperview: self) }; i = min(max(0, i), subviews.count)
    // Bare layers keep their place among the views.
    if i < subviews.count { layer.insertSublayer(v.layer, below: subviews[i].layer) } else { layer.addSublayer(v.layer) }
    subviews.insert(v, at: i); v.superview = self; if !had { v.moved(was); v.didMoveToSuperview(); didAddSubview(v) }; setNeedsLayout()
  }
  private func moved(_ was: UIWindow?) { if was !== window { didMoveToWindow(); for v in subviews { v.moved(was) } } }
  open func addSubview(_ v: UIView) { place(v, subviews.count + 1) }
  public func insertSubview(_ v: UIView, at i: Int) { place(v, i) }
  public func insertSubview(_ v: UIView, belowSubview o: UIView) { place(v, subviews.firstIndex { $0 === o } ?? 0) }
  public func insertSubview(_ v: UIView, aboveSubview o: UIView) { place(v, (subviews.firstIndex { $0 === o } ?? subviews.count) + 1) }
  public func bringSubviewToFront(_ v: UIView) { if v.superview === self, subviews.last !== v { place(v, subviews.count + 1) } }
  public func sendSubviewToBack(_ v: UIView) { if v.superview === self, subviews.first !== v { place(v, 0) } }
  public func exchangeSubview(at a: Int, withSubviewAt b: Int) { let v = subviews[a], w = subviews[b]; place(v, b + (a < b ? 1 : 0)); place(w, a) }
  open func removeFromSuperview() { guard let s = superview else { return }; let was = window; willMove(toSuperview: nil); s.willRemoveSubview(self); s.subviews.removeAll { $0 === self }; layer.removeFromSuperlayer(); superview = nil; moved(was); didMoveToSuperview(); s.setNeedsLayout() }
  open func didAddSubview(_ v: UIView) {}
  open func willRemoveSubview(_ v: UIView) {}
  open func willMove(toSuperview v: UIView?) {}
  open func willMove(toWindow w: UIWindow?) {}
  open func didMoveToSuperview() {}
  open func didMoveToWindow() {}
  public func setNeedsLayout() { layer.setNeedsLayout() }
  public func layoutIfNeeded() { layer.layoutIfNeeded() }
  open func layoutSubviews() {}
  open nonisolated func layoutSublayers(of l: CALayer) { MainActor.assumeIsolated { if l === layer { controller?.viewWillLayoutSubviews(); layoutSubviews(); controller?.viewDidLayoutSubviews() } } }
  public func setNeedsUpdateConstraints() {}
  weak var controller: UIViewController?
  open override var next: UIResponder? { controller ?? superview }

  // MARK: Touch
  open var isUserInteractionEnabled = true
  public var isMultipleTouchEnabled = false, isExclusiveTouch = false
  public private(set) var gestureRecognizers: [UIGestureRecognizer]?
  public func addGestureRecognizer(_ g: UIGestureRecognizer) { g.view = self; gestureRecognizers = (gestureRecognizers ?? []) + [g] }
  public func removeGestureRecognizer(_ g: UIGestureRecognizer) { gestureRecognizers?.removeAll { $0 === g }; g.view = nil }
  public func addInteraction(_ i: UIInteraction) {}
  /// The fold, when the screen is bent and the host has reported it.
  public func reservedRegions(kind: UIReservedRegion.Kind) -> [UIReservedRegion] { guard let w = window, let h = w.hinge else { return [] }; return [UIReservedRegion(frame: convert(h, from: w))] }
  open func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { true }
  open func point(inside p: CGPoint, with e: UIEvent?) -> Bool { bounds.contains(p) }
  open func hitTest(_ p: CGPoint, with e: UIEvent?) -> UIView? {
    guard isUserInteractionEnabled, !isHidden, alpha > 0.01, point(inside: p, with: e) else { return nil }
    for v in subviews.reversed() { if let h = v.hitTest(v.convert(p, from: self), with: e) { return h } }
    return self
  }

  // MARK: Animation
  public static var areAnimationsEnabled: Bool { Animator.enabled }
  public static func setAnimationsEnabled(_ b: Bool) { Animator.enabled = b }
  public static func performWithoutAnimation(_ f: () -> Void) { let keep = Animator.current; Animator.current = nil; f(); Animator.current = keep }
  public static func animate(withDuration d: TimeInterval, delay: TimeInterval = 0, options: AnimationOptions = [], animations f: @escaping () -> Void, completion: ((Bool) -> Void)? = nil) { Animator.run(.init(duration: d, delay: delay, options: options, spring: nil), f, completion) }
  public static func animate(withDuration d: TimeInterval, delay: TimeInterval, usingSpringWithDamping z: CGFloat, initialSpringVelocity v: CGFloat, options: AnimationOptions = [], animations f: @escaping () -> Void, completion: ((Bool) -> Void)? = nil) { Animator.run(.init(duration: d, delay: delay, options: options, spring: (z, v)), f, completion) }
  public static func transition(with v: UIView, duration d: TimeInterval, options: AnimationOptions = [], animations f: (() -> Void)?, completion: ((Bool) -> Void)? = nil) { let t = CATransition(); t.duration = d; v.layer.add(t, forKey: "transition"); f?(); DispatchQueue.main.asyncAfter(deadline: .now() + d) { completion?(true) } }
}

// In extensions, because a generic method in a class table does not link here.
extension UIView {
  @discardableResult public func registerForTraitChanges<T: UIView>(_ t: [UITrait.Type], handler: @escaping @MainActor (T, UITraitCollection) -> Void) -> UITraitChangeRegistration { Registration() }
}
@preconcurrency @MainActor enum Animator {
  struct Context { let duration, delay: Double, options: UIView.AnimationOptions, spring: (CGFloat, CGFloat)? }
  static var current: Context?, enabled = true
  static func run(_ c: Context, _ f: () -> Void, _ done: ((Bool) -> Void)?) {
    let keep = current; current = enabled && (c.duration > 0 || c.delay > 0) ? c : nil; f(); let on = current != nil; current = keep
    if let done { if on { DispatchQueue.main.asyncAfter(deadline: .now() + c.delay + c.duration) { done(true) } } else { done(true) } }
  }
  static func change(_ l: CALayer, _ keys: [String], _ f: () -> Void) {
    guard let c = current, l.superlayer != nil else { f(); return }
    let shown = c.options.contains(.beginFromCurrentState) || l.isAnimating ? l.now(CACurrentMediaTime()) : l.model; f()
    for k in keys {
      guard let a = shown.get(k), let b = l.model.get(k) else { continue }
      let m: CABasicAnimation
      if let (z, v) = c.spring { let s = CASpringAnimation(keyPath: k); let w = 2 * CGFloat.pi / CGFloat(max(0.05, c.duration)) / max(0.2, z); s.stiffness = w * w; s.damping = 2 * z * w; s.initialVelocity = v; m = s } else { m = CABasicAnimation(keyPath: k); m.timingFunction = CAMediaTimingFunction(name: c.options.contains(.curveLinear) ? .linear : c.options.contains(.curveEaseOut) ? .easeOut : c.options.contains(.curveEaseIn) ? .easeIn : .easeInEaseOut) }
      m.fromValue = a; m.toValue = b; m.duration = c.duration; m.fillMode = .backwards; if c.delay > 0 { m.beginTime = CACurrentMediaTime() + c.delay }
      if c.options.contains(.repeat) { m.repeatCount = .infinity }; m.autoreverses = c.options.contains(.autoreverse); l.add(m, forKey: "view." + k)
    }
  }
}

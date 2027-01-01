// MARK: Touches
@preconcurrency @MainActor public final class UITouch: NSObject {
  public enum Phase: Int, Sendable { case began = 0, moved, stationary, ended, cancelled }
  public enum TouchType: Int, Sendable { case direct = 0, indirect, pencil, indirectPointer }
  public internal(set) var phase = Phase.began, timestamp: TimeInterval = 0, tapCount = 1, type = TouchType.direct, force: CGFloat = 1, majorRadius: CGFloat = 8; public let maximumPossibleForce: CGFloat = 1
  public internal(set) weak var view: UIView?; public internal(set) weak var window: UIWindow?
  var at = CGPoint.zero, was = CGPoint.zero, start = CGPoint.zero, taken = false
  nonisolated override init() { super.init() }
  public func location(in v: UIView?) -> CGPoint { v?.convert(at, from: nil) ?? at }
  public func preciseLocation(in v: UIView?) -> CGPoint { location(in: v) }
  public func previousLocation(in v: UIView?) -> CGPoint { v?.convert(was, from: nil) ?? was }
}
@preconcurrency @MainActor public final class UIEvent: NSObject { public internal(set) var allTouches: Set<UITouch>?, timestamp: TimeInterval = 0; public enum EventType: Int, Sendable { case touches = 0 }; public let type = EventType.touches; public func touches(for v: UIView) -> Set<UITouch>? { allTouches?.filter { $0.view === v } }; public func coalescedTouches(for t: UITouch) -> [UITouch]? { [t] }; public func predictedTouches(for t: UITouch) -> [UITouch]? { [] } }

@preconcurrency @MainActor open class UIGestureRecognizer: NSObject {
  public enum State: Int, Sendable { case possible = 0, began, changed, ended, cancelled, failed; public static let recognized = State.ended }
  public internal(set) weak var view: UIView?; open var state = State.possible; public var isEnabled = true, cancelsTouchesInView = true, delaysTouchesBegan = false, delaysTouchesEnded = true, name: String?, numberOfTouches = 1, allowedTouchTypes = [NSNumber](); public weak var delegate: UIGestureRecognizerDelegate?
  var actions = [() -> Void](), first = CGPoint.zero, now = CGPoint.zero, began = 0.0, moved = 0.0, speed = CGPoint.zero, tracking = false
  public init(target: Any? = nil, action: Selector? = nil) { super.init(); if let target, let action { addTarget(target, action: action) } }
  public func addTarget(_ t: Any, action: Selector) { let o = t as AnyObject; actions.append { [weak o, unowned self] in if let o { action.send(to: o, self) } } }
  public func removeTarget(_ t: Any?, action: Selector?) { actions = [] }
  public func require(toFail g: UIGestureRecognizer) {}
  public func location(in v: UIView?) -> CGPoint { v?.convert(now, from: nil) ?? now }
  public func location(ofTouch i: Int, in v: UIView?) -> CGPoint { location(in: v) }
  func fire(_ s: State) { state = s; for a in actions { a() }; if s == .ended || s == .cancelled || s == .failed { state = .possible; tracking = false } }
  func allowed(_ t: UITouch) -> Bool { isEnabled && (delegate?.gestureRecognizer(self, shouldReceive: t) ?? true) }
  func mayBegin() -> Bool { (delegate?.gestureRecognizerShouldBegin(self) ?? true) && (view?.gestureRecognizerShouldBegin(self) ?? true) }
  func down(_ t: UITouch, _ count: Int) { first = t.at; now = t.at; began = t.timestamp; moved = began; speed = .zero; tracking = true }
  func move(_ t: UITouch) -> Bool { let d = max(0.001, t.timestamp - moved); speed = CGPoint(x: (t.at.x - now.x) / d * 0.6 + speed.x * 0.4, y: (t.at.y - now.y) / d * 0.6 + speed.y * 0.4); now = t.at; moved = t.timestamp; return false }
  func up(_ t: UITouch) -> Bool { false }
  func tick(_ time: Double) -> Bool { false }
  func cancel() { if state == .began || state == .changed { fire(.cancelled) }; tracking = false; state = .possible }
}
@preconcurrency @MainActor public protocol UIGestureRecognizerDelegate: AnyObject { func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool; func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool; func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool }
extension UIGestureRecognizerDelegate { public func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool { true }; public func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { true }; public func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { false } }
@preconcurrency @MainActor public final class UITapGestureRecognizer: UIGestureRecognizer {
  public var numberOfTapsRequired = 1, numberOfTouchesRequired = 1
  override func up(_ t: UITouch) -> Bool { guard tracking, hypot(t.at.x - first.x, t.at.y - first.y) < 12, t.timestamp - began < 0.6, t.tapCount >= numberOfTapsRequired, mayBegin() else { tracking = false; return false }; now = t.at; fire(.ended); return true }
}
@preconcurrency @MainActor public final class UILongPressGestureRecognizer: UIGestureRecognizer {
  public var minimumPressDuration = 0.5, allowableMovement: CGFloat = 10, numberOfTapsRequired = 0
  override func move(_ t: UITouch) -> Bool { _ = super.move(t); if state == .began || state == .changed { fire(.changed); return true }; if hypot(now.x - first.x, now.y - first.y) > allowableMovement { tracking = false }; return false }
  override func tick(_ time: Double) -> Bool { guard tracking, state == .possible, time - began >= minimumPressDuration, mayBegin() else { return false }; fire(.began); return true }
  override func up(_ t: UITouch) -> Bool { now = t.at; if state == .began || state == .changed { fire(.ended); return true }; tracking = false; return false }
}
@preconcurrency @MainActor public class UIPanGestureRecognizer: UIGestureRecognizer {
  public var minimumNumberOfTouches = 1, maximumNumberOfTouches = Int.max; private var base = CGPoint.zero
  public func translation(in v: UIView?) -> CGPoint { CGPoint(x: now.x - first.x - base.x, y: now.y - first.y - base.y) }
  public func setTranslation(_ p: CGPoint, in v: UIView?) { base = CGPoint(x: now.x - first.x - p.x, y: now.y - first.y - p.y) }
  public func velocity(in v: UIView?) -> CGPoint { speed }
  override func down(_ t: UITouch, _ count: Int) { super.down(t, count); base = .zero }
  override func move(_ t: UITouch) -> Bool { _ = super.move(t); if state == .began || state == .changed { fire(.changed); return true }; if hypot(now.x - first.x, now.y - first.y) > 10 { if mayBegin() { fire(.began); return true }; tracking = false }; return false }
  override func up(_ t: UITouch) -> Bool { if state == .began || state == .changed { fire(.ended); return true }; tracking = false; return false }
}
public struct UISwipeGestureDirection: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let right = Self(rawValue: 1), left = Self(rawValue: 2), up = Self(rawValue: 4), down = Self(rawValue: 8) }
@preconcurrency @MainActor public final class UISwipeGestureRecognizer: UIGestureRecognizer {
  public typealias Direction = UISwipeGestureDirection; public var direction = Direction.right, numberOfTouchesRequired = 1
  override func move(_ t: UITouch) -> Bool {
    _ = super.move(t); let d = CGPoint(x: now.x - first.x, y: now.y - first.y); guard tracking, t.timestamp - began < 0.7, hypot(d.x, d.y) > 44 else { return false }
    let way: Direction = abs(d.x) > abs(d.y) ? (d.x > 0 ? .right : .left) : (d.y > 0 ? .down : .up); tracking = false; if direction.contains(way), min(abs(d.x), abs(d.y)) < max(abs(d.x), abs(d.y)) * 0.6, mayBegin() { fire(.ended); return true }; return false
  }
}
@preconcurrency @MainActor public final class UIPinchGestureRecognizer: UIGestureRecognizer { public var scale: CGFloat = 1, velocity: CGFloat = 0; func pinch(_ k: CGFloat, _ at: CGPoint, _ s: State) { scale = k; now = at; if s == .began, !mayBegin() { return }; fire(s) } }

// MARK: Controls
@preconcurrency @MainActor open class UIControl: UIView {
  public struct Event: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let touchDown = Self(rawValue: 1), touchDownRepeat = Self(rawValue: 2), touchDragInside = Self(rawValue: 4), touchDragOutside = Self(rawValue: 8), touchDragEnter = Self(rawValue: 16), touchDragExit = Self(rawValue: 32), touchUpInside = Self(rawValue: 64), touchUpOutside = Self(rawValue: 128), touchCancel = Self(rawValue: 256), valueChanged = Self(rawValue: 1 << 12), primaryActionTriggered = Self(rawValue: 1 << 13), menuActionTriggered = Self(rawValue: 1 << 14), editingChanged = Self(rawValue: 1 << 17), allTouchEvents = Self(rawValue: 0xfff), allEvents = Self(rawValue: 0xffffffff) }
  public struct State: OptionSet, Hashable, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let normal = Self([]), highlighted = Self(rawValue: 1), disabled = Self(rawValue: 2), selected = Self(rawValue: 4), focused = Self(rawValue: 8) }
  public enum ContentHorizontalAlignment: Int, Sendable { case center = 0, left, right, fill, leading, trailing }
  public enum ContentVerticalAlignment: Int, Sendable { case center = 0, top, bottom, fill }
  open var isEnabled = true { didSet { if isEnabled != oldValue { changed() } } }
  open var isSelected = false { didSet { if isSelected != oldValue { changed() } } }
  open var isHighlighted = false { didSet { if isHighlighted != oldValue { changed() } } }
  public var contentHorizontalAlignment = ContentHorizontalAlignment.center { didSet { setNeedsLayout() } }; public var contentVerticalAlignment = ContentVerticalAlignment.center, showsMenuAsPrimaryAction = false, isPointerInteractionEnabled = false
  public var state: State { var s = State(); if isHighlighted { s.insert(.highlighted) }; if !isEnabled { s.insert(.disabled) }; if isSelected { s.insert(.selected) }; return s }
  func changed() { setNeedsLayout(); setNeedsDisplay() }
  private var targets = [(Event, (UIEvent?) -> Void, ObjectIdentifier?)]()
  public func addTarget(_ t: Any?, action: Selector, for e: Event) { guard let t else { return }; let o = t as AnyObject; targets.append((e, { [weak o, unowned self] ev in if let o { action.send(to: o, self, ev) } }, ObjectIdentifier(o))) }
  public func removeTarget(_ t: Any?, action: Selector?, for e: Event) { let id = t.map { ObjectIdentifier($0 as AnyObject) }; targets.removeAll { !$0.0.isDisjoint(with: e) && (id == nil || $0.2 == id) } }
  public func addAction(_ a: UIAction, for e: Event) { targets.append((e, { [unowned self] _ in a.sender = self; a.handler(a) }, ObjectIdentifier(a))) }
  public func removeAction(_ a: UIAction, for e: Event) { targets.removeAll { $0.2 == ObjectIdentifier(a) } }
  public func sendActions(for e: Event) { send(e, nil) }
  private func send(_ e: Event, _ ev: UIEvent?) { for t in targets where !t.0.isDisjoint(with: e) { t.1(ev) } }
  public private(set) var isTracking = false, isTouchInside = false
  open func beginTracking(_ t: UITouch, with e: UIEvent?) -> Bool { true }
  open func continueTracking(_ t: UITouch, with e: UIEvent?) -> Bool { true }
  open func endTracking(_ t: UITouch?, with e: UIEvent?) {}
  open func cancelTracking(with e: UIEvent?) {}
  private func near(_ t: UITouch) -> Bool { let p = t.location(in: self); return point(inside: p, with: nil) || bounds.insetBy(dx: -50, dy: -50).contains(p) }
  open override func touchesBegan(_ touches: Set<UITouch>, with e: UIEvent?) { guard isEnabled, let t = touches.first, !isTracking else { return }; isTouchInside = true; isTracking = beginTracking(t, with: e); if isTracking { isHighlighted = true; send(t.tapCount > 1 ? [.touchDown, .touchDownRepeat] : .touchDown, e) } }
  open override func touchesMoved(_ touches: Set<UITouch>, with e: UIEvent?) { guard isTracking, let t = touches.first else { return }; let was = isTouchInside; isTouchInside = near(t); isTracking = continueTracking(t, with: e); if !isTracking { isHighlighted = false; return }; isHighlighted = isTouchInside; send(isTouchInside ? (was ? .touchDragInside : [.touchDragInside, .touchDragEnter]) : (was ? [.touchDragOutside, .touchDragExit] : .touchDragOutside), e) }
  open override func touchesEnded(_ touches: Set<UITouch>, with e: UIEvent?) { guard isTracking, let t = touches.first else { return }; isTouchInside = near(t); isTracking = false; isHighlighted = false; endTracking(t, with: e); send(isTouchInside ? [.touchUpInside, .primaryActionTriggered] : .touchUpOutside, e); isTouchInside = false }
  open override func touchesCancelled(_ touches: Set<UITouch>, with e: UIEvent?) { guard isTracking else { return }; isTracking = false; isTouchInside = false; isHighlighted = false; cancelTracking(with: e); send(.touchCancel, e) }
  open override func accessibilityActivate() -> Bool { guard isEnabled else { return false }; sendActions(for: [.touchUpInside, .primaryActionTriggered]); return true }
}
@preconcurrency @MainActor public final class UIAction: NSObject {
  public struct Identifier: Hashable, Sendable { let s: String; public init(_ s: String) { self.s = s } }; public struct Attributes: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let disabled = Self(rawValue: 1), destructive = Self(rawValue: 2), hidden = Self(rawValue: 4) }; public enum State: Int, Sendable { case off = 0, on, mixed }
  public var title: String, image: UIImage?, attributes: Attributes, state: State; public internal(set) weak var sender: AnyObject?; let handler: (UIAction) -> Void
  public init(title: String = "", subtitle: String? = nil, image: UIImage? = nil, identifier: Identifier? = nil, discoverabilityTitle: String? = nil, attributes: Attributes = [], state: State = .off, handler: @escaping (UIAction) -> Void) { (self.title, self.image, self.attributes, self.state, self.handler) = (title, image, attributes, state, handler) }
}
public enum UIBaselineAdjustment: Int, Sendable { case alignBaselines = 0, alignCenters, none }
@preconcurrency @MainActor open class UILabel: UIView {
  private var plain: String?, rich: NSAttributedString?, source: NSAttributedString?
  open var text: String? { get { rich.map { $0.string as String } ?? plain } set { if newValue != plain || rich != nil { plain = newValue; rich = nil; source = nil; fresh() } } }
  public var attributedText: NSAttributedString? { get { rich ?? plain.map { NSAttributedString(string: $0, attributes: look) } } set { if let newValue, let source, rich != nil, alike(newValue, source) { return }; if newValue == nil, plain == nil { return }; source = newValue; rich = newValue.map(filled); plain = newValue.map { $0.string as String }; fresh() } }
  /// What the text leaves open comes from the label. A font or colour set later covers all of it, as on the iPhone.
  private func filled(_ s: NSAttributedString) -> NSAttributedString {
    let m = NSMutableAttributedString(attributedString: s), all = NSRange(location: 0, length: s.length)
    for (key, value) in look { var open = [NSRange](); s.enumerateAttribute(key, in: all, options: []) { v, r, _ in if v == nil { open.append(r) } }; for r in open { m.addAttribute(key, value: value, range: r) } }; return m
  }
  private func cover(_ key: NSAttributedString.Key, _ value: Any) { guard let rich else { return }; let m = NSMutableAttributedString(attributedString: rich); m.addAttribute(key, value: value, range: NSRange(location: 0, length: m.length)); self.rich = m }
  private func alike(_ a: NSAttributedString, _ b: NSAttributedString) -> Bool {
    if a === b && !(a is NSMutableAttributedString) { return true }; if a.length != b.length || a.string != b.string { return false }
    func runs(_ s: NSAttributedString) -> [(NSRange, [NSAttributedString.Key: Any])] { var out = [(NSRange, [NSAttributedString.Key: Any])](); s.enumerateAttributes(in: NSRange(location: 0, length: s.length), options: []) { v, r, _ in out.append((r, v)) }; return out }
    let x = runs(a), y = runs(b); return x.count == y.count && zip(x, y).allSatisfy { p, q in p.0 == q.0 && p.1.count == q.1.count && p.1.allSatisfy { k, v in guard let w = q.1[k] else { return false }; if let v = v as? UIFont { return v.isEqual(w) }; if let v = v as? UIColor { return v.isEqual(w) }; if let v = v as? CGColor { return v.isEqual(w) }; return v is AnyHashable && (v as? AnyHashable) == (w as? AnyHashable) } }
  }
  public var font: UIFont! = .systemFont(ofSize: 17) { didSet { if font.isEqual(oldValue) { return }; cover(.font, font!); fresh() } }; public var textColor: UIColor! = .black { didSet { if textColor.isEqual(oldValue) { return }; cover(.foregroundColor, textColor!); setNeedsDisplay() } }; public var highlightedTextColor: UIColor?, isHighlighted = false
  public var textAlignment = NSTextAlignment.natural { didSet { if textAlignment != oldValue { setNeedsDisplay() } } }; public var numberOfLines = 1 { didSet { if numberOfLines != oldValue { fresh() } } }; public var lineBreakMode = NSLineBreakMode.byTruncatingTail; public var adjustsFontSizeToFitWidth = false { didSet { if adjustsFontSizeToFitWidth != oldValue { setNeedsDisplay() } } }; public var minimumScaleFactor: CGFloat = 0, baselineAdjustment = UIBaselineAdjustment.alignBaselines, adjustsFontForContentSizeCategory = false, preferredMaxLayoutWidth: CGFloat = 0, allowsDefaultTighteningForTruncation = false; public var shadowColor: UIColor? { didSet { if !(shadowColor?.isEqual(oldValue) ?? (oldValue == nil)) { setNeedsDisplay() } } }; public var shadowOffset = CGSize(width: 0, height: -1), isEnabled = true
  public override init(frame: CGRect) { super.init(frame: frame); isUserInteractionEnabled = false; isAccessibilityElement = true; contentMode = .redraw }
  public required init?(coder: NSCoder) { nil }
  private func fresh() { setNeedsDisplay(); superview?.setNeedsLayout() }
  private var look: [NSAttributedString.Key: Any] { [.font: font!, .foregroundColor: (isHighlighted ? highlightedTextColor : nil) ?? textColor!] }
  private func shrunk(_ k: CGFloat) -> NSAttributedString? { guard k < 1 else { return attributedText }; guard let rich else { return plain.map { var l = look; l[.font] = font.withSize(font.pointSize * k); return NSAttributedString(string: $0, attributes: l) } }; let m = NSMutableAttributedString(attributedString: rich); rich.enumerateAttribute(.font, in: NSRange(location: 0, length: rich.length), options: []) { v, r, _ in if let f = v as? UIFont { m.addAttribute(.font, value: f.withSize(f.pointSize * k), range: r) } }; return m }
  private func block(_ s: NSAttributedString, _ w: CGFloat) -> TextBlock { let many = numberOfLines != 1; return TextBlock(s, width: w, limit: numberOfLines, align: textAlignment, breaks: many) }
  open func textRect(forBounds b: CGRect, limitedToNumberOfLines n: Int) -> CGRect { CGRect(origin: b.origin, size: sizeThatFits(b.size)) }
  open override func sizeThatFits(_ s: CGSize) -> CGSize { guard let t = attributedText, t.length > 0 else { return .zero }; return block(t, s.width > 0 && numberOfLines != 1 ? s.width : 1e6).size }
  open override var intrinsicContentSize: CGSize { sizeThatFits(CGSize(width: preferredMaxLayoutWidth > 0 ? preferredMaxLayoutWidth : 1e6, height: 1e6)) }
  open func drawText(in r: CGRect) {
    guard let c = UIGraphicsGetCurrentContext(), let whole = attributedText, whole.length > 0 else { return }; var s = whole
    if adjustsFontSizeToFitWidth { let low = minimumScaleFactor > 0 ? minimumScaleFactor : 0.3; var k: CGFloat = 1; func fits(_ t: NSAttributedString) -> Bool { let b = TextBlock(t, width: numberOfLines == 1 ? 1e6 : r.width, limit: 0, breaks: numberOfLines != 1); return b.size.width <= r.width + 0.5 && (numberOfLines == 1 || (b.size.height <= r.height + 1 && (numberOfLines == 0 || b.lines.count <= numberOfLines))) }; while k > low, !fits(s) { k = max(low, k - 0.04); s = shrunk(k) ?? whole } }
    let b = block(s, r.width), y = r.minY + (r.height - b.size.height) / 2
    if let shadowColor { c.saveGState(); c.setShadow(offset: shadowOffset, blur: 0, color: shadowColor.cgColor) }; b.draw(c, in: CGRect(x: r.minX, y: y, width: r.width, height: b.size.height)); if shadowColor != nil { c.restoreGState() }
  }
  open override func draw(_ r: CGRect) { drawText(in: bounds) }
}
@preconcurrency @MainActor open class UIImageView: UIView {
  open var image: UIImage? { didSet { if image !== oldValue { setNeedsDisplay() } } }; public var highlightedImage: UIImage?, isHighlighted = false; public var preferredSymbolConfiguration: UIImage.SymbolConfiguration? { didSet { setNeedsDisplay() } }; public var animationImages: [UIImage]?, animationDuration = 0.0
  public override init(frame: CGRect) { super.init(frame: frame); isUserInteractionEnabled = false; contentMode = .scaleToFill }
  public convenience init(image: UIImage?) { self.init(frame: CGRect(origin: .zero, size: image?.size ?? .zero)); self.image = image }
  public required init?(coder: NSCoder) { nil }
  public func startAnimating() {}; public func stopAnimating() {}
  private var shown: UIImage? { guard let i = image else { return nil }; return preferredSymbolConfiguration.map { i.isSymbolImage ? i.withConfiguration($0) : i } ?? i }
  open override func sizeThatFits(_ s: CGSize) -> CGSize { shown?.size ?? .zero }
  open override var intrinsicContentSize: CGSize { shown?.size ?? .zero }
  open override func draw(_ r: CGRect) {
    guard let i = shown else { return }; let s = i.size, b = bounds; if s.width == 0 || s.height == 0 { return }; var q = b
    switch contentMode { case .scaleAspectFit: let k = min(b.width / s.width, b.height / s.height); q.size = CGSize(width: s.width * k, height: s.height * k); case .scaleAspectFill: let k = max(b.width / s.width, b.height / s.height); q.size = CGSize(width: s.width * k, height: s.height * k); case .scaleToFill, .redraw: if i.isSymbolImage { let k = min(b.width / s.width, b.height / s.height); q.size = CGSize(width: s.width * k, height: s.height * k) }; default: q.size = s }
    q.origin = CGPoint(x: b.midX - q.width / 2, y: b.midY - q.height / 2)
    switch contentMode { case .top: q.origin.y = b.minY; case .bottom: q.origin.y = b.maxY - q.height; case .left: q.origin.x = b.minX; case .right: q.origin.x = b.maxX - q.width; default: break }
    let c = UIGraphicsGetCurrentContext(); if layer.magnificationFilter == .nearest { c?.interpolationQuality = .none }
    i.draw(in: q, tint: i.renderingMode == .alwaysOriginal ? i.tint : i.isSymbolImage || i.renderingMode == .alwaysTemplate ? (i.tint ?? i.config?.palette?.first ?? tintColor) : i.tint)
  }
}
@preconcurrency @MainActor open class UIButton: UIControl {
  public enum ButtonType: Int, Sendable { case custom = 0, system, detailDisclosure, infoLight, infoDark, contactAdd, close = 7 }
  public struct Configuration: @unchecked Sendable {
    public enum CornerStyle: Sendable { case fixed, dynamic, small, medium, large, capsule }; public enum Size: Sendable { case medium, small, mini, large }
    public struct Background: @unchecked Sendable { public var cornerRadius: CGFloat = 8, backgroundColor: UIColor?, strokeColor: UIColor?, strokeWidth: CGFloat = 0 }
    public var title: String?, attributedTitle: NSAttributedString?, subtitle: String?, image: UIImage?, imagePadding: CGFloat = 0, baseForegroundColor: UIColor?, baseBackgroundColor: UIColor?, cornerStyle = CornerStyle.dynamic, contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 12, bottom: 7, trailing: 12), buttonSize = Size.medium, background = Background(), preferredSymbolConfigurationForImage: UIImage.SymbolConfiguration?
    public static func plain() -> Self { .init() }; public static func filled() -> Self { var c = Self(); c.baseBackgroundColor = .systemBlue; c.baseForegroundColor = .white; return c }; public static func tinted() -> Self { var c = Self(); c.baseBackgroundColor = UIColor.systemBlue.withAlphaComponent(0.2); return c }; public static func gray() -> Self { var c = Self(); c.baseBackgroundColor = UIColor.gray.withAlphaComponent(0.2); return c }; public static func borderless() -> Self { .init() }
  }
  public private(set) var buttonType = ButtonType.custom
  private var titles = [UIControl.State: String](), rich = [UIControl.State: NSAttributedString](), colors = [UIControl.State: UIColor](), images = [UIControl.State: UIImage](), sizes = [UIControl.State: UIImage.SymbolConfiguration]()
  private let words = UILabel(), picture = UIImageView(frame: .zero)
  public var configuration: Configuration? { didSet { setNeedsLayout() } }; public var configurationUpdateHandler: ((UIButton) -> Void)?, contentEdgeInsets = UIEdgeInsets.zero, titleEdgeInsets = UIEdgeInsets.zero, imageEdgeInsets = UIEdgeInsets.zero, adjustsImageWhenHighlighted = true, menu: Any?
  public override init(frame: CGRect) { super.init(frame: frame); setup() }
  public convenience init(type: ButtonType) { self.init(frame: .zero); buttonType = type }
  public convenience init(type: ButtonType, primaryAction: UIAction?) { self.init(type: type); if let primaryAction { addAction(primaryAction, for: .primaryActionTriggered) } }
  public convenience init(configuration: Configuration, primaryAction: UIAction? = nil) { self.init(type: .system); self.configuration = configuration; if let primaryAction { addAction(primaryAction, for: .primaryActionTriggered) } }
  public required init?(coder: NSCoder) { nil }
  private func setup() { isAccessibilityElement = true; accessibilityTraits = .button; words.font = .systemFont(ofSize: 17); words.textAlignment = .center; words.isAccessibilityElement = false; picture.contentMode = .scaleAspectFit; addSubview(picture); addSubview(words) }
  private func pick<T>(_ d: [UIControl.State: T]) -> T? { d[state] ?? (isHighlighted ? d[.highlighted] : nil) ?? (isSelected ? d[.selected] : nil) ?? (!isEnabled ? d[.disabled] : nil) ?? d[.normal] }
  public var titleLabel: UILabel? { words }; public var imageView: UIImageView? { picture }; public var currentTitle: String? { pick(titles) }; public var currentImage: UIImage? { pick(images) }; public var currentTitleColor: UIColor { pick(colors) ?? (buttonType == .system ? tintColor : .white) }
  public func setTitle(_ s: String?, for st: UIControl.State) { if titles[st] != s { titles[st] = s; setNeedsLayout() } }; public func title(for st: UIControl.State) -> String? { titles[st] ?? titles[.normal] }
  public func setAttributedTitle(_ s: NSAttributedString?, for st: UIControl.State) { rich[st] = s; setNeedsLayout() }
  public func setTitleColor(_ c: UIColor?, for st: UIControl.State) { colors[st] = c; setNeedsLayout() }
  public func setImage(_ i: UIImage?, for st: UIControl.State) { images[st] = i; setNeedsLayout() }; public func image(for st: UIControl.State) -> UIImage? { images[st] ?? images[.normal] }
  private var plates = [UIControl.State: UIImage](); public func setBackgroundImage(_ i: UIImage?, for st: UIControl.State) { plates[st] = i; setNeedsDisplay() }; public func backgroundImage(for st: UIControl.State) -> UIImage? { plates[st] ?? plates[.normal] }
  open override func draw(_ r: CGRect) { pick(plates)?.draw(in: bounds) }
  public func setPreferredSymbolConfiguration(_ c: UIImage.SymbolConfiguration?, forImageIn st: UIControl.State) { sizes[st] = c; setNeedsLayout() }
  open func titleRect(forContentRect r: CGRect) -> CGRect { laid(r).1 }
  open func imageRect(forContentRect r: CGRect) -> CGRect { laid(r).0 }
  private func laid(_ r: CGRect) -> (CGRect, CGRect) {
    let i = (configuration?.image ?? currentImage) == nil ? .zero : picture.sizeThatFits(.zero), gap = i.width > 0 ? configuration?.imagePadding ?? 0 : 0; var t = words.sizeThatFits(CGSize(width: max(0, r.width - i.width - gap), height: r.height)); t.width = min(t.width, max(0, r.width - i.width - gap)); t.height = min(t.height, r.height)
    let all = i.width + gap + t.width, x: CGFloat; switch contentHorizontalAlignment { case .left, .leading: x = r.minX; case .right, .trailing: x = r.maxX - all; default: x = r.midX - all / 2 }
    return (CGRect(x: x, y: r.midY - i.height / 2, width: i.width, height: i.height), CGRect(x: x + i.width + gap, y: r.midY - t.height / 2, width: t.width, height: t.height))
  }
  open override func sizeThatFits(_ s: CGSize) -> CGSize { refresh(); let (i, t) = laid(CGRect(x: 0, y: 0, width: 1e5, height: 1e5)), e = insets; return CGSize(width: i.width + t.width + (i.width > 0 ? configuration?.imagePadding ?? 0 : 0) + e.left + e.right, height: max(i.height, t.height) + e.top + e.bottom) }
  open override var intrinsicContentSize: CGSize { sizeThatFits(.zero) }
  private var insets: UIEdgeInsets { configuration.map { UIEdgeInsets(top: $0.contentInsets.top, left: $0.contentInsets.leading, bottom: $0.contentInsets.bottom, right: $0.contentInsets.trailing) } ?? contentEdgeInsets }
  private func refresh() {
    if let c = configuration { if let t = c.attributedTitle { words.attributedText = t } else { words.text = c.title }; words.textColor = c.baseForegroundColor ?? tintColor; picture.image = c.image; picture.tintColor = c.baseForegroundColor ?? tintColor; if let b = c.baseBackgroundColor ?? c.background.backgroundColor { layer.backgroundColor = b.cgColor; layer.cornerRadius = c.cornerStyle == .capsule ? bounds.height / 2 : c.background.cornerRadius } }
    else { if let r = pick(rich) { words.attributedText = r } else { words.text = currentTitle; words.textColor = currentTitleColor }; picture.image = currentImage; picture.preferredSymbolConfiguration = pick(sizes) }
    let dim: CGFloat = isHighlighted && buttonType == .system ? 0.35 : isEnabled || buttonType == .custom ? 1 : 0.4; words.alpha = dim; picture.alpha = dim
  }
  override func changed() { super.changed(); configurationUpdateHandler?(self) }
  open override func layoutSubviews() { super.layoutSubviews(); refresh(); let r = bounds.inset(by: insets); picture.frame = imageRect(forContentRect: r); words.frame = titleRect(forContentRect: r) }
}
@preconcurrency @MainActor public final class UISlider: UIControl {
  public var minimumValue: Float = 0, maximumValue: Float = 1, isContinuous = true, minimumTrackTintColor: UIColor?, maximumTrackTintColor: UIColor?, thumbTintColor: UIColor?; public var value: Float = 0 { didSet { setNeedsDisplay() } }
  public func setValue(_ v: Float, animated: Bool) { value = v }
  private func follow(_ t: UITouch) { let k = Float((t.location(in: self).x - 14) / max(1, bounds.width - 28)); value = minimumValue + (maximumValue - minimumValue) * min(1, max(0, k)); sendActions(for: .valueChanged) }
  public override func beginTracking(_ t: UITouch, with e: UIEvent?) -> Bool { follow(t); return true }
  public override func continueTracking(_ t: UITouch, with e: UIEvent?) -> Bool { follow(t); return true }
  public override func draw(_ r: CGRect) { guard let c = UIGraphicsGetCurrentContext() else { return }; let k = CGFloat((value - minimumValue) / max(1e-6, maximumValue - minimumValue)), x = 14 + (bounds.width - 28) * k, y = bounds.midY; c.setFillColor((maximumTrackTintColor ?? UIColor(white: 0.5, alpha: 0.35)).cgColor); c.draw(CGPath(roundedRect: CGRect(x: 14, y: y - 2, width: bounds.width - 28, height: 4), cornerWidth: 2, cornerHeight: 2, transform: nil), .fill); c.setFillColor((minimumTrackTintColor ?? tintColor).cgColor); c.draw(CGPath(roundedRect: CGRect(x: 14, y: y - 2, width: max(4, x - 14), height: 4), cornerWidth: 2, cornerHeight: 2, transform: nil), .fill); c.setFillColor((thumbTintColor ?? .white).cgColor); c.fillEllipse(in: CGRect(x: x - 12, y: y - 12, width: 24, height: 24)) }
}
@preconcurrency @MainActor public final class UIActivityIndicatorView: UIView {
  public enum Style: Int, Sendable { case medium = 100, large = 101 }; public var color: UIColor! = .gray, hidesWhenStopped = true; public private(set) var isAnimating = false
  public init(style: Style) { super.init(frame: CGRect(x: 0, y: 0, width: style == .large ? 37 : 20, height: style == .large ? 37 : 20)); isHidden = true }; public required init?(coder: NSCoder) { nil }
  public func startAnimating() { if isAnimating { return }; isAnimating = true; isHidden = false; let a = CABasicAnimation(keyPath: "transform.rotation.z"); a.fromValue = 0.0; a.toValue = 2 * Double.pi; a.duration = 1; a.repeatCount = .infinity; layer.add(a, forKey: "spin") }
  public func stopAnimating() { isAnimating = false; layer.removeAnimation(forKey: "spin"); isHidden = hidesWhenStopped }
  public override func draw(_ r: CGRect) { guard let c = UIGraphicsGetCurrentContext() else { return }; c.setStrokeColor(color.cgColor); c.setLineWidth(bounds.width * 0.1); c.setLineCap(.round); c.addArc(center: CGPoint(x: bounds.midX, y: bounds.midY), radius: bounds.width * 0.4, startAngle: 0, endAngle: 4.4, clockwise: false); c.strokePath() }
}
public enum NSLayoutConstraintAxis: Int, Sendable { case horizontal = 0, vertical }
@preconcurrency @MainActor public final class UIStackView: UIView {
  public enum Distribution: Int, Sendable { case fill = 0, fillEqually, fillProportionally, equalSpacing, equalCentering }; public enum Alignment: Int, Sendable { case fill = 0, leading, firstBaseline, center, trailing, lastBaseline; public static let top = Alignment.leading, bottom = Alignment.trailing }
  public var axis = NSLayoutConstraintAxis.horizontal { didSet { setNeedsLayout() } }; public var distribution = Distribution.fill { didSet { setNeedsLayout() } }; public var alignment = Alignment.fill { didSet { setNeedsLayout() } }; public var spacing: CGFloat = 0 { didSet { setNeedsLayout() } }; public var isLayoutMarginsRelativeArrangement = false
  public private(set) var arrangedSubviews = [UIView]()
  public convenience init(arrangedSubviews v: [UIView]) { self.init(frame: .zero); for v in v { addArrangedSubview(v) } }
  public func addArrangedSubview(_ v: UIView) { arrangedSubviews.append(v); addSubview(v) }; public func insertArrangedSubview(_ v: UIView, at i: Int) { arrangedSubviews.insert(v, at: i); addSubview(v) }; public func removeArrangedSubview(_ v: UIView) { arrangedSubviews.removeAll { $0 === v } }
  private func natural(_ v: UIView) -> CGSize { let i = v.intrinsicContentSize; return i.width >= 0 ? i : v.sizeThatFits(bounds.size) }
  public override func sizeThatFits(_ s: CGSize) -> CGSize { let v = arrangedSubviews.filter { !$0.isHidden }.map(natural), gap = spacing * CGFloat(max(0, v.count - 1)); return axis == .horizontal ? CGSize(width: v.reduce(0) { $0 + $1.width } + gap, height: v.map(\.height).max() ?? 0) : CGSize(width: v.map(\.width).max() ?? 0, height: v.reduce(0) { $0 + $1.height } + gap) }
  public override func layoutSubviews() {
    let v = arrangedSubviews.filter { !$0.isHidden }; if v.isEmpty { return }; let r = isLayoutMarginsRelativeArrangement ? bounds.inset(by: layoutMargins) : bounds, flat = axis == .horizontal, room = (flat ? r.width : r.height) - spacing * CGFloat(v.count - 1), sizes = v.map(natural); var along = sizes.map { flat ? $0.width : $0.height }; let sum = along.reduce(0, +); var gap = spacing
    switch distribution { case .fillEqually: along = along.map { _ in room / CGFloat(v.count) }; case .equalSpacing, .equalCentering: if v.count > 1 { gap = max(spacing, ((flat ? r.width : r.height) - sum) / CGFloat(v.count - 1)) }; case .fillProportionally where sum > 0: along = along.map { $0 / sum * room }; default: if let last = along.indices.last { along[last] += room - sum } }
    var at = flat ? r.minX : r.minY
    for (i, w) in v.enumerated() { let n = flat ? sizes[i].height : sizes[i].width, full = flat ? r.height : r.width, o = flat ? r.minY : r.minX, c = alignment == .fill ? full : min(n, full), p = alignment == .center ? o + (full - c) / 2 : alignment == .trailing || alignment == .lastBaseline ? o + full - c : o; w.frame = flat ? CGRect(x: at, y: p, width: max(0, along[i]), height: c) : CGRect(x: p, y: at, width: c, height: max(0, along[i])); at += along[i] + gap }
  }
}

// MARK: Scrolling
@preconcurrency @MainActor public protocol UIScrollViewDelegate: AnyObject { func scrollViewDidScroll(_ s: UIScrollView); func scrollViewWillBeginDragging(_ s: UIScrollView); func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate: Bool); func scrollViewDidEndDecelerating(_ s: UIScrollView); func scrollViewDidEndScrollingAnimation(_ s: UIScrollView); func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) }
extension UIScrollViewDelegate { public func scrollViewDidScroll(_ s: UIScrollView) {}; public func scrollViewWillBeginDragging(_ s: UIScrollView) {}; public func scrollViewDidEndDragging(_ s: UIScrollView, willDecelerate: Bool) {}; public func scrollViewDidEndDecelerating(_ s: UIScrollView) {}; public func scrollViewDidEndScrollingAnimation(_ s: UIScrollView) {}; public func scrollViewWillEndDragging(_ s: UIScrollView, withVelocity: CGPoint, targetContentOffset: UnsafeMutablePointer<CGPoint>) {} }
@preconcurrency @MainActor open class UIScrollView: UIView {
  public enum IndicatorStyle: Int, Sendable { case `default` = 0, black, white }; public enum ContentInsetAdjustmentBehavior: Int, Sendable { case automatic = 0, scrollableAxes, never, always }; public struct DecelerationRate: Hashable, Sendable { public let rawValue: CGFloat; public init(rawValue: CGFloat) { self.rawValue = rawValue }; public static let normal = Self(rawValue: 0.998), fast = Self(rawValue: 0.99) }
  open weak var delegate: UIScrollViewDelegate?
  public var contentSize = CGSize.zero { didSet { if contentSize != oldValue { contentOffset = clamped(contentOffset) } } }
  open var contentOffset: CGPoint { get { bounds.origin } set { if newValue == bounds.origin { return }; layer.bounds.origin = newValue; setNeedsLayout(); delegate?.scrollViewDidScroll(self) } }
  public var contentInset = UIEdgeInsets.zero, scrollIndicatorInsets = UIEdgeInsets.zero, verticalScrollIndicatorInsets = UIEdgeInsets.zero, indicatorStyle = IndicatorStyle.default, contentInsetAdjustmentBehavior = ContentInsetAdjustmentBehavior.automatic, decelerationRate = DecelerationRate.normal, isScrollEnabled = true, isPagingEnabled = false, bounces = true, alwaysBounceVertical = false, alwaysBounceHorizontal = false, showsVerticalScrollIndicator = true, showsHorizontalScrollIndicator = true, delaysContentTouches = true, canCancelContentTouches = true, isDirectionalLockEnabled = false, minimumZoomScale: CGFloat = 1, maximumZoomScale: CGFloat = 1, zoomScale: CGFloat = 1, scrollsToTop = true
  public var adjustedContentInset: UIEdgeInsets { contentInset }; public private(set) var isDragging = false, isDecelerating = false; public var isTracking: Bool { finger }; var finger = false
  public lazy var panGestureRecognizer = UIPanGestureRecognizer(target: nil, action: nil)
  private var grab = CGPoint.zero, from = CGPoint.zero, speed = CGPoint.zero, goal: (CGPoint, CGPoint, Double, Double)?
  public override init(frame: CGRect) { super.init(frame: frame); clipsToBounds = true }
  public required init?(coder: NSCoder) { nil }
  open func touchesShouldBegin(_ t: Set<UITouch>, with e: UIEvent?, in v: UIView) -> Bool { true }
  open func touchesShouldCancel(in v: UIView) -> Bool { !(v is UIControl) }
  private func clamped(_ p: CGPoint) -> CGPoint { CGPoint(x: max(-contentInset.left, min(p.x, max(-contentInset.left, contentSize.width + contentInset.right - bounds.width))), y: max(-contentInset.top, min(p.y, max(-contentInset.top, contentSize.height + contentInset.bottom - bounds.height)))) }
  var canScroll: (Bool, Bool) { (contentSize.width + contentInset.left + contentInset.right > bounds.width + 0.5 || alwaysBounceHorizontal, contentSize.height + contentInset.top + contentInset.bottom > bounds.height + 0.5 || alwaysBounceVertical) }
  public func setContentOffset(_ p: CGPoint, animated: Bool) { let p = clamped(p); if animated { let t = CACurrentMediaTime(); goal = (contentOffset, p, t, 0.3); Scroller.add(self) } else { goal = nil; contentOffset = p } }
  public func scrollRectToVisible(_ r: CGRect, animated: Bool) { var p = contentOffset; if r.minX < p.x { p.x = r.minX } else if r.maxX > p.x + bounds.width { p.x = r.maxX - bounds.width }; if r.minY < p.y { p.y = r.minY } else if r.maxY > p.y + bounds.height { p.y = r.maxY - bounds.height }; setContentOffset(p, animated: animated) }
  public func flashScrollIndicators() {}
  func drag(begin p: CGPoint) { goal = nil; grab = p; from = contentOffset; speed = .zero; isDragging = true; isDecelerating = false; delegate?.scrollViewWillBeginDragging(self) }
  func drag(to p: CGPoint, speed v: CGPoint) { let can = canScroll; var q = from; if can.0 { q.x -= p.x - grab.x }; if can.1 { q.y -= p.y - grab.y }; let c = clamped(q); contentOffset = bounces ? CGPoint(x: c.x + (q.x - c.x) * 0.4, y: c.y + (q.y - c.y) * 0.4) : c; speed = CGPoint(x: can.0 ? -v.x : 0, y: can.1 ? -v.y : 0) }
  func dragEnd() {
    isDragging = false; finger = false; let fast = hypot(speed.x, speed.y) > 60, out = clamped(contentOffset) != contentOffset; let reach = decelerationRate == .fast ? 0.1 : 0.4; var end = clamped(CGPoint(x: contentOffset.x + speed.x * reach, y: contentOffset.y + speed.y * reach))
    if isPagingEnabled, bounds.width > 0, bounds.height > 0 { let c = contentOffset, v = speed; end = clamped(CGPoint(x: ((c.x + (v.x > 300 ? 0.5 : v.x < -300 ? -0.5 : 0) * bounds.width) / bounds.width).rounded() * bounds.width, y: ((c.y + (v.y > 300 ? 0.5 : v.y < -300 ? -0.5 : 0) * bounds.height) / bounds.height).rounded() * bounds.height)) }
    delegate?.scrollViewWillEndDragging(self, withVelocity: CGPoint(x: speed.x / 1000, y: speed.y / 1000), targetContentOffset: &end); let go = fast || out || end != contentOffset; delegate?.scrollViewDidEndDragging(self, willDecelerate: go)
    if go { isDecelerating = true; goal = (contentOffset, end, CACurrentMediaTime(), fast && !isPagingEnabled ? 0.9 : 0.35); Scroller.add(self) }
  }
  func step(_ t: Double) -> Bool {
    guard let (a, b, s, d) = goal else { return false }; let u = min(1, (t - s) / d), k = CGFloat(1 - pow(1 - u, 3)); contentOffset = CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
    if u >= 1 { goal = nil; if isDecelerating { isDecelerating = false; delegate?.scrollViewDidEndDecelerating(self) } else { delegate?.scrollViewDidEndScrollingAnimation(self) }; return false }; return true
  }
}
@preconcurrency @MainActor enum Scroller { static var moving = [UIScrollView](); static func add(_ s: UIScrollView) { if !moving.contains(where: { $0 === s }) { moving.append(s) }; CALayer.changes &+= 1 }; static func tick(_ t: Double) { moving = moving.filter { $0.step(t) } } }

@preconcurrency @MainActor public protocol UITableViewDataSource: AnyObject { func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int; func tableView(_ t: UITableView, cellForRowAt p: IndexPath) -> UITableViewCell; func numberOfSections(in t: UITableView) -> Int }
extension UITableViewDataSource { public func numberOfSections(in t: UITableView) -> Int { 1 } }
@preconcurrency @MainActor public protocol UITableViewDelegate: UIScrollViewDelegate { func tableView(_ t: UITableView, didSelectRowAt p: IndexPath); func tableView(_ t: UITableView, heightForRowAt p: IndexPath) -> CGFloat; func tableView(_ t: UITableView, willDisplay c: UITableViewCell, forRowAt p: IndexPath) }
extension UITableViewDelegate { public func tableView(_ t: UITableView, didSelectRowAt p: IndexPath) {}; public func tableView(_ t: UITableView, heightForRowAt p: IndexPath) -> CGFloat { t.rowHeight }; public func tableView(_ t: UITableView, willDisplay c: UITableViewCell, forRowAt p: IndexPath) {} }
extension IndexPath { public init(row: Int, section: Int) { self = [section, row] }; public var row: Int { self[1] }; public var section: Int { self[0] } }
@preconcurrency @MainActor open class UITableViewCell: UIView {
  public enum CellStyle: Int, Sendable { case `default` = 0, value1, value2, subtitle }; public enum SelectionStyle: Int, Sendable { case none = 0, blue, gray, `default` }; public enum AccessoryType: Int, Sendable { case none = 0, disclosureIndicator, detailDisclosureButton, checkmark }
  public let contentView = UIView(frame: .zero), reuseIdentifier: String?; public var selectionStyle = SelectionStyle.default, accessoryType = AccessoryType.none, backgroundView: UIView?, selectedBackgroundView: UIView?; public lazy var textLabel: UILabel? = { let l = UILabel(frame: .zero); contentView.addSubview(l); return l }()
  open var isSelected = false, isHighlighted = false
  public required init(style: CellStyle, reuseIdentifier: String?) { self.reuseIdentifier = reuseIdentifier; super.init(frame: .zero); addSubview(contentView) }
  public required init?(coder: NSCoder) { nil }
  open func prepareForReuse() {}; open func setSelected(_ b: Bool, animated: Bool) { isSelected = b }; open func setHighlighted(_ b: Bool, animated: Bool) { isHighlighted = b }
  open override func layoutSubviews() { super.layoutSubviews(); contentView.frame = bounds }
}
@preconcurrency @MainActor public final class UITableView: UIScrollView {
  public enum Style: Int, Sendable { case plain = 0, grouped, insetGrouped }; public enum ScrollPosition: Int, Sendable { case none = 0, top, middle, bottom }; public enum RowAnimation: Int, Sendable { case fade = 0, none = 5, automatic = 100 }
  public weak var dataSource: UITableViewDataSource?; public var rowHeight: CGFloat = 44, estimatedRowHeight: CGFloat = 0, separatorStyle = UITableViewCellSeparatorStyle.singleLine, separatorColor: UIColor?, separatorInset = UIEdgeInsets.zero, allowsSelection = true, tableFooterView: UIView?, tableHeaderView: UIView?, sectionHeaderTopPadding: CGFloat = 0, keyboardDismissMode = 0
  private var kinds = [String: UITableViewCell.Type](), spare = [String: [UITableViewCell]](), shown = [IndexPath: UITableViewCell](), tops = [(IndexPath, CGFloat, CGFloat)]()
  public init(frame: CGRect, style: Style) { super.init(frame: frame); alwaysBounceVertical = true }; public required init?(coder: NSCoder) { nil }
  public func register(_ c: AnyClass?, forCellReuseIdentifier id: String) { kinds[id] = c as? UITableViewCell.Type }
  public func dequeueReusableCell(withIdentifier id: String) -> UITableViewCell? { if let c = spare[id]?.popLast() { c.prepareForReuse(); return c }; return kinds[id]?.init(style: .default, reuseIdentifier: id) }
  public func dequeueReusableCell(withIdentifier id: String, for p: IndexPath) -> UITableViewCell { dequeueReusableCell(withIdentifier: id)! }
  private var chooser: UITableViewDelegate? { delegate as? UITableViewDelegate }
  public func reloadData() { for (_, c) in shown { stow(c) }; shown = [:]; measure(); setNeedsLayout() }
  public func reloadRows(at: [IndexPath], with: RowAnimation) { reloadData() }
  private func stow(_ c: UITableViewCell) { c.removeFromSuperview(); if let r = c.reuseIdentifier { spare[r, default: []].append(c) } }
  private func measure() { tops = []; var y: CGFloat = 0; for s in 0..<(dataSource?.numberOfSections(in: self) ?? 0) { for r in 0..<(dataSource?.tableView(self, numberOfRowsInSection: s) ?? 0) { let p = IndexPath(row: r, section: s), h = chooser?.tableView(self, heightForRowAt: p) ?? rowHeight; tops.append((p, y, h)); y += h } }; contentSize = CGSize(width: bounds.width, height: y) }
  public override func layoutSubviews() { super.layoutSubviews(); if tops.isEmpty { measure() }; contentSize.width = bounds.width; var keep = Set<IndexPath>(); for (p, y, h) in tops where y + h > contentOffset.y - 40 && y < contentOffset.y + bounds.height + 40 { keep.insert(p); let c: UITableViewCell; if let k = shown[p] { c = k } else { guard let k = dataSource?.tableView(self, cellForRowAt: p) else { continue }; c = k; shown[p] = k; insertSubview(k, at: 0); chooser?.tableView(self, willDisplay: k, forRowAt: p) }; c.frame = CGRect(x: 0, y: y, width: bounds.width, height: h) }; for (p, c) in shown where !keep.contains(p) { stow(c); shown[p] = nil } }
  public func cellForRow(at p: IndexPath) -> UITableViewCell? { shown[p] }; public func indexPath(for c: UITableViewCell) -> IndexPath? { shown.first { $0.value === c }?.key }; public var visibleCells: [UITableViewCell] { shown.sorted { $0.key < $1.key }.map(\.value) }; public var indexPathsForVisibleRows: [IndexPath]? { shown.keys.sorted() }; public var indexPathForSelectedRow: IndexPath? { nil }; public func numberOfRows(inSection s: Int) -> Int { dataSource?.tableView(self, numberOfRowsInSection: s) ?? 0 }
  public func rectForRow(at p: IndexPath) -> CGRect { if tops.isEmpty { measure() }; return tops.first { $0.0 == p }.map { CGRect(x: 0, y: $0.1, width: bounds.width, height: $0.2) } ?? .zero }
  public func indexPathForRow(at q: CGPoint) -> IndexPath? { tops.first { q.y >= $0.1 && q.y < $0.1 + $0.2 }?.0 }
  public func scrollToRow(at p: IndexPath, at s: ScrollPosition, animated: Bool) { let r = rectForRow(at: p); switch s { case .none: scrollRectToVisible(r, animated: animated); case .top: setContentOffset(CGPoint(x: 0, y: r.minY), animated: animated); case .middle: setContentOffset(CGPoint(x: 0, y: r.midY - bounds.height / 2), animated: animated); case .bottom: setContentOffset(CGPoint(x: 0, y: r.maxY - bounds.height), animated: animated) } }
  public func selectRow(at p: IndexPath?, animated: Bool, scrollPosition: ScrollPosition) { if let p { shown[p]?.setSelected(true, animated: animated) } }; public func deselectRow(at p: IndexPath, animated: Bool) { shown[p]?.setSelected(false, animated: animated) }
  func tap(_ q: CGPoint) { if allowsSelection, let p = indexPathForRow(at: q) { chooser?.tableView(self, didSelectRowAt: p) } }
}
public enum UITableViewCellSeparatorStyle: Int, Sendable { case none = 0, singleLine }

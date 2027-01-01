// The screen, the window and the touch router. The Android host feeds these.
@preconcurrency @MainActor public final class UIScreen: NSObject {
  nonisolated(unsafe) public static var density: CGFloat = 1
  public static let main = UIScreen(); nonisolated override init() { super.init() }
  public var scale: CGFloat { Self.density }; public var nativeScale: CGFloat { Self.density }; public internal(set) var bounds = CGRect.zero; public var nativeBounds: CGRect { CGRect(x: 0, y: 0, width: bounds.width * scale, height: bounds.height * scale) }
  public var maximumFramesPerSecond: Int { Int(CADisplayLink.screenRate.rounded()) }; public var brightness: CGFloat = 0.5, isCaptured = false; public var traitCollection: UITraitCollection { .current }
}
@preconcurrency @MainActor open class UIScene: NSObject { public enum ActivationState: Int, Sendable { case unattached = -1, foregroundActive, foregroundInactive, background }; public internal(set) var activationState = ActivationState.foregroundActive; nonisolated public static let didActivateNotification = NSNotification.Name("SceneActive"), willDeactivateNotification = NSNotification.Name("SceneInactive"), didEnterBackgroundNotification = NSNotification.Name("SceneBackground"), willEnterForegroundNotification = NSNotification.Name("SceneForeground") }
@preconcurrency @MainActor public final class UIWindowScene: UIScene { public let screen = UIScreen.main; public internal(set) var windows = [UIWindow](); public var keyWindow: UIWindow? { windows.first }; public var interfaceOrientation = UIInterfaceOrientation.portrait }
public enum UIInterfaceOrientation: Int, Sendable { case unknown = 0, portrait, portraitUpsideDown, landscapeRight, landscapeLeft; public var isPortrait: Bool { rawValue == 1 || rawValue == 2 }; public var isLandscape: Bool { rawValue > 2 } }
public struct UIInterfaceOrientationMask: OptionSet, Sendable { public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }; public static let portrait = Self(rawValue: 2), landscape = Self(rawValue: 24), all = Self(rawValue: 30), allButUpsideDown = Self(rawValue: 26) }
public enum UIStatusBarStyle: Int, Sendable { case `default` = 0, lightContent, darkContent }
@preconcurrency @MainActor public final class UIApplication: NSObject {
  public enum State: Int, Sendable { case active = 0, inactive, background }
  public static let shared = UIApplication(); nonisolated override init() { super.init() }
  public internal(set) var applicationState = State.active; public let scene = UIWindowScene(); public var connectedScenes: Set<UIScene> { [scene] }; public var isIdleTimerDisabled = false { didSet { Self.keepAwake?(isIdleTimerDisabled) } }; public var preferredContentSizeCategory: UIContentSizeCategory { UITraitCollection.current.preferredContentSizeCategory }
  public static var keepAwake: ((Bool) -> Void)?, open: ((URL) -> Void)?
  public func open(_ u: URL, options: [AnyHashable: Any] = [:], completionHandler: ((Bool) -> Void)? = nil) { Self.open?(u); completionHandler?(true) }
  nonisolated public static let didBecomeActiveNotification = NSNotification.Name("Active"), willResignActiveNotification = NSNotification.Name("Inactive"), didEnterBackgroundNotification = NSNotification.Name("Background"), willEnterForegroundNotification = NSNotification.Name("Foreground"), didReceiveMemoryWarningNotification = NSNotification.Name("Memory"), willTerminateNotification = NSNotification.Name("Terminate"), significantTimeChangeNotification = NSNotification.Name("Time")
  /// Called by the host when the app is hidden or shown.
  public func setActive(_ on: Bool) {
    if (applicationState == .active) == on { return }; let c = NotificationCenter.default; applicationState = on ? .active : .background; scene.activationState = on ? .foregroundActive : .background
    for n in on ? [Self.willEnterForegroundNotification, Self.didBecomeActiveNotification] : [Self.willResignActiveNotification, Self.didEnterBackgroundNotification] { c.post(name: n, object: self) }; for n in on ? [UIScene.willEnterForegroundNotification, UIScene.didActivateNotification] : [UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification] { c.post(name: n, object: scene) }
  }
  public func beginBackgroundTask(withName: String? = nil, expirationHandler: (() -> Void)? = nil) -> UIBackgroundTaskIdentifier { .init(rawValue: 1) }; public func endBackgroundTask(_ t: UIBackgroundTaskIdentifier) {}
}
public struct UIBackgroundTaskIdentifier: Equatable, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let invalid = Self(rawValue: 0) }
public enum UIUserInterfaceIdiom: Int, Sendable { case unspecified = -1, phone, pad, tv, carPlay, mac = 5, vision }
@preconcurrency @MainActor public final class UIDevice: NSObject { public static let current = UIDevice(); nonisolated override init() { super.init() }; public var userInterfaceIdiom: UIUserInterfaceIdiom { .phone }; public let systemVersion = "26.0", systemName = "Android", model = "Android", name = "Android"; public var batteryLevel: Float = 1, isBatteryMonitoringEnabled = false; nonisolated public static let orientationDidChangeNotification = NSNotification.Name("Orientation"); public enum BatteryState: Int, Sendable { case unknown = 0, unplugged, charging, full }; public var batteryState = BatteryState.unknown }

@preconcurrency @MainActor open class UIViewController: UIResponder {
  private var loaded: UIView?
  public var view: UIView! { get { if loaded == nil { loadView(); loaded?.controller = self; viewDidLoad() }; return loaded } set { loaded = newValue; newValue?.controller = self } }
  public var viewIfLoaded: UIView? { loaded }; public var isViewLoaded: Bool { loaded != nil }
  public init(nibName: String?, bundle: Bundle?) { super.init() }; public convenience override init() { self.init(nibName: nil, bundle: nil) }; public required init?(coder: NSCoder) { super.init() }
  open func loadView() { view = UIView(frame: UIScreen.main.bounds) }
  open func viewDidLoad() {}; open func viewWillAppear(_ animated: Bool) {}; open func viewDidAppear(_ animated: Bool) {}; open func viewWillDisappear(_ animated: Bool) {}; open func viewDidDisappear(_ animated: Bool) {}; open func viewWillLayoutSubviews() {}; open func viewDidLayoutSubviews() {}; open func viewSafeAreaInsetsDidChange() {}; open func didReceiveMemoryWarning() {}
  open func viewWillTransition(to size: CGSize, with c: UIViewControllerTransitionCoordinator) {}; open func traitCollectionDidChange(_ p: UITraitCollection?) {}
  open var prefersStatusBarHidden: Bool { false }; open var prefersHomeIndicatorAutoHidden: Bool { false }; open var preferredStatusBarStyle: UIStatusBarStyle { .default }; open var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { [] }; open var supportedInterfaceOrientations: UIInterfaceOrientationMask { .all }; open var shouldAutorotate: Bool { true }
  public func setNeedsStatusBarAppearanceUpdate() {}; public func setNeedsUpdateOfHomeIndicatorAutoHidden() {}; public func setNeedsUpdateOfScreenEdgesDeferringSystemGestures() {}
  public var title: String?, modalPresentationStyle = UIModalPresentationStyle.automatic, modalTransitionStyle = 0, isModalInPresentation = false, definesPresentationContext = false, overrideUserInterfaceStyle = UIUserInterfaceStyle.unspecified, additionalSafeAreaInsets = UIEdgeInsets.zero, preferredContentSize = CGSize.zero, edgesForExtendedLayout = UIRectEdge.all
  public var traitCollection: UITraitCollection { .current };
  public private(set) var presentedViewController: UIViewController?, children = [UIViewController](); public private(set) weak var presentingViewController: UIViewController?, parent: UIViewController?; public private(set) lazy var presentationController: UIPresentationController? = UIPresentationController(self)
  /// The host shows alerts as Android dialogs.
  public static var showAlert: ((UIAlertController) -> Void)?
  open func present(_ c: UIViewController, animated: Bool, completion: (() -> Void)? = nil) { presentedViewController = c; c.presentingViewController = self; if let a = c as? UIAlertController { Self.showAlert?(a) } else if let w = view.window { c.view.frame = w.bounds; w.addSubview(c.view); c.viewDidAppear(animated) }; completion?() }
  open func dismiss(animated: Bool, completion: (() -> Void)? = nil) { let c = presentedViewController ?? self; if !(c is UIAlertController) { c.viewWillDisappear(animated); c.viewIfLoaded?.removeFromSuperview() }; c.presentingViewController?.presentedViewController = nil; c.presentingViewController = nil; completion?() }
  public func addChild(_ c: UIViewController) { children.append(c); c.parent = self }; public func removeFromParent() { parent?.children.removeAll { $0 === self }; parent = nil }; open func didMove(toParent p: UIViewController?) {}; open func willMove(toParent p: UIViewController?) {}
  open override var next: UIResponder? { viewIfLoaded?.superview }
}
extension UIViewController { @discardableResult public func registerForTraitChanges<T: UIViewController>(_ t: [UITrait.Type], handler: @escaping @MainActor (T, UITraitCollection) -> Void) -> Any { 0 } }
public enum UIModalPresentationStyle: Int, Sendable { case fullScreen = 0, pageSheet, formSheet, currentContext, custom, overFullScreen, overCurrentContext, popover, none = -1, automatic = -2 }
@preconcurrency @MainActor public protocol UIViewControllerTransitionCoordinator: AnyObject { func animate(alongsideTransition: ((Any) -> Void)?, completion: ((Any) -> Void)?) -> Bool }
@preconcurrency @MainActor public final class UIPresentationController: NSObject { public let presentedViewController: UIViewController; public weak var delegate: UIAdaptivePresentationControllerDelegate?; init(_ c: UIViewController) { presentedViewController = c } }
@preconcurrency @MainActor public protocol UIAdaptivePresentationControllerDelegate: AnyObject { func presentationControllerDidDismiss(_ p: UIPresentationController); func presentationControllerShouldDismiss(_ p: UIPresentationController) -> Bool }
extension UIAdaptivePresentationControllerDelegate { public func presentationControllerDidDismiss(_ p: UIPresentationController) {}; public func presentationControllerShouldDismiss(_ p: UIPresentationController) -> Bool { true } }
@preconcurrency @MainActor public final class UIAlertAction: NSObject { public enum Style: Int, Sendable { case `default` = 0, cancel, destructive }; public let title: String?, style: Style; public var isEnabled = true; let handler: ((UIAlertAction) -> Void)?; public init(title: String?, style: Style, handler: ((UIAlertAction) -> Void)? = nil) { (self.title, self.style, self.handler) = (title, style, handler) } }
@preconcurrency @MainActor public final class UIAlertController: UIViewController {
  public enum Style: Int, Sendable { case actionSheet = 0, alert }; public var message: String?; public let preferredStyle: Style; public private(set) var actions = [UIAlertAction](); public var preferredAction: UIAlertAction?
  public init(title: String?, message: String?, preferredStyle: Style) { (self.message, self.preferredStyle) = (message, preferredStyle); super.init(nibName: nil, bundle: nil); self.title = title }; public required init?(coder: NSCoder) { nil }
  public func addAction(_ a: UIAlertAction) { actions.append(a) }
  /// The host reports which button was pressed.
  public func choose(_ i: Int) { let a = actions[i]; presentingViewController?.dismiss(animated: true); a.handler?(a) }
}

@preconcurrency @MainActor public final class UIImpactFeedbackGenerator: NSObject { public enum FeedbackStyle: Int, Sendable { case light = 0, medium, heavy, soft, rigid }; let style: FeedbackStyle; public init(style: FeedbackStyle = .medium) { self.style = style }; public func prepare() {}; public func impactOccurred() { impactOccurred(intensity: 1) }; public func impactOccurred(intensity: CGFloat) { ReverieHaptics.play?([0.35, 0.6, 1, 0.3, 0.8][style.rawValue] * Float(intensity), 0) } }
@preconcurrency @MainActor public final class UISelectionFeedbackGenerator: NSObject { public override init() {}; public func prepare() {}; public func selectionChanged() { ReverieHaptics.play?(0.25, 0) } }
@preconcurrency @MainActor public final class UINotificationFeedbackGenerator: NSObject { public enum FeedbackType: Int, Sendable { case success = 0, warning, error }; public override init() {}; public func prepare() {}; public func notificationOccurred(_ t: FeedbackType) { ReverieHaptics.play?(0.8, t == .success ? 0 : 0.05) } }
/// Strength from 0 to 1 and seconds. Zero seconds is a tick.
public enum ReverieHaptics { nonisolated(unsafe) public static var play: ((Float, Float) -> Void)? }

@preconcurrency @MainActor public final class UIWindow: UIView {
  public var rootViewController: UIViewController? { didSet { oldValue?.viewIfLoaded?.removeFromSuperview(); if let v = rootViewController?.view { v.frame = bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]; insertSubview(v, at: 0); rootViewController?.viewWillAppear(false); layoutIfNeeded(); rootViewController?.viewDidAppear(false) } } }
  public var hinge: CGRect? { didSet { if hinge != oldValue { refresh(self) } } }
  public var insets = UIEdgeInsets.zero { didSet { if insets != oldValue { refresh(self) } } }
  public override var safeAreaInsets: UIEdgeInsets { insets }; public override var window: UIWindow? { self }; public var screen: UIScreen { .main }; public var windowScene: UIWindowScene? { UIApplication.shared.scene }; public var isKeyWindow: Bool { true }; public var windowLevel: CGFloat = 0
  public func makeKeyAndVisible() { if !UIApplication.shared.scene.windows.contains(where: { $0 === self }) { UIApplication.shared.scene.windows.append(self) }; isHidden = false }
  private func refresh(_ v: UIView) { v.safeAreaInsetsDidChange(); v.controller?.viewSafeAreaInsetsDidChange(); v.setNeedsLayout(); for s in v.subviews { refresh(s) } }
  public func resize(_ s: CGSize, insets i: UIEdgeInsets) { UIScreen.main.bounds = CGRect(origin: .zero, size: s); frame = UIScreen.main.bounds; insets = i; setNeedsLayout() }

  // MARK: Routing touches
  private struct Finger { let touch: UITouch; var hands: [UIGestureRecognizer], scroll: UIScrollView?, delivered: Bool, dead = false }
  private var fingers = [Int: Finger](), lastTap = (CGPoint.zero, 0.0, 0), speed = [Int: CGPoint](), pinch: (UIPinchGestureRecognizer, CGFloat)?
  private func event(_ t: Double) -> UIEvent { let e = UIEvent(); e.allTouches = Set(fingers.values.map(\.touch)); e.timestamp = t; return e }
  /// phase: 0 down, 1 move, 2 up, 3 cancel. Points, not pixels.
  public func touch(_ id: Int, _ phase: Int, _ p: CGPoint, _ time: Double) {
    if phase == 0 { down(id, p, time); return }
    guard var f = fingers[id] else { return }; let t = f.touch, d = max(0.001, time - t.timestamp); t.was = t.at; t.at = p; t.timestamp = time; if phase == 1 { let s = speed[id] ?? .zero; speed[id] = CGPoint(x: s.x * 0.5 + (p.x - t.was.x) / d * 0.5, y: s.y * 0.5 + (p.y - t.was.y) / d * 0.5) }
    t.phase = phase == 1 ? .moved : phase == 2 ? .ended : .cancelled; let e = event(time), v = t.view
    if phase == 1, fingers.count == 2, let (g, d0) = pinch { let q = fingers.values.map(\.touch.at); g.pinch(hypot(q[0].x - q[1].x, q[0].y - q[1].y) / max(1, d0), CGPoint(x: (q[0].x + q[1].x) / 2, y: (q[0].y + q[1].y) / 2), .changed); return }
    if phase != 1, let (g, _) = pinch { g.pinch(g.scale, g.now, .ended); pinch = nil }
    if let s = f.scroll, s.isDragging { if phase == 1 { s.drag(to: p, speed: speed[id] ?? .zero) } else { s.dragEnd() } }
    else if phase == 1, let s = f.scroll, !f.dead {
      let m = CGPoint(x: p.x - t.start.x, y: p.y - t.start.y), can = s.canScroll; if abs(m.x) > 9 && can.0 && abs(m.x) > abs(m.y) || abs(m.y) > 9 && can.1 && abs(m.y) >= abs(m.x) { if let v, !f.delivered || v === s || s.touchesShouldCancel(in: v) { if f.delivered { t.phase = .cancelled; v.touchesCancelled([t], with: e); f.delivered = false }; for g in f.hands { g.cancel() }; f.hands = []; f.dead = true; s.drag(begin: p) } }
    }
    var taken = false
    for g in f.hands where g.isEnabled { let hit = phase == 1 ? g.move(t) : phase == 2 ? g.up(t) : { g.cancel(); return false }(); if hit, g.cancelsTouchesInView { taken = true } }
    if let v, f.delivered { if taken { t.phase = .cancelled; v.touchesCancelled([t], with: e); f.delivered = false } else if phase == 1 { v.touchesMoved([t], with: e) } else if phase == 2 { v.touchesEnded([t], with: e) } else { v.touchesCancelled([t], with: e) } }
    if phase == 2, !taken, !f.dead { var s: UIView? = v; while let k = s { if let table = k as? UITableView { if hypot(p.x - t.start.x, p.y - t.start.y) < 10 { table.tap(table.convert(p, from: nil)) }; break }; s = k.superview } }
    if phase == 1 { fingers[id] = f } else { f.scroll?.finger = false; fingers[id] = nil; speed[id] = nil }
  }
  private func down(_ id: Int, _ p: CGPoint, _ time: Double) {
    if fingers[id] != nil { touch(id, 3, p, time) }; let t = UITouch(); (t.at, t.was, t.start, t.timestamp, t.window) = (p, p, p, time, self)
    t.tapCount = time - lastTap.1 < 0.35 && hypot(p.x - lastTap.0.x, p.y - lastTap.0.y) < 30 ? lastTap.2 + 1 : 1; lastTap = (p, time, t.tapCount)
    let v = hitTest(p, with: nil); t.view = v; var hands = [UIGestureRecognizer](), scroll: UIScrollView?, s: UIView? = v
    while let k = s { for g in k.gestureRecognizers ?? [] where g.allowed(t) { if let q = g as? UIPinchGestureRecognizer { if let o = fingers.values.first { q.now = p; pinch = (q, hypot(o.touch.at.x - p.x, o.touch.at.y - p.y)); q.pinch(1, p, .began) } } else { g.down(t, fingers.count + 1); hands.append(g) } }; if scroll == nil, let c = k as? UIScrollView, c.isScrollEnabled, c.canScroll.0 || c.canScroll.1 { scroll = c; c.finger = true }; s = k.superview }
    // One finger per view unless it asks for more.
    let busy = v.map { v in !v.isMultipleTouchEnabled && fingers.values.contains { $0.touch.view === v && $0.delivered } } ?? true
    fingers[id] = Finger(touch: t, hands: hands, scroll: scroll, delivered: !busy); if !busy { v?.touchesBegan([t], with: event(time)) }
  }
  /// Once per frame: long presses, scrolling, clocks and layout.
  public func tick(_ now: Double, next: Double) {
    for (id, f) in fingers { for g in f.hands where g.tick(now) && g.cancelsTouchesInView && f.delivered { f.touch.phase = .cancelled; f.touch.view?.touchesCancelled([f.touch], with: event(now)); fingers[id]?.delivered = false } }
    Scroller.tick(now); CADisplayLink.tick(now, next: next); var n = 0; while n < 4 { let c = CALayer.changes; layoutIfNeeded(); n += 1; if CALayer.changes == c { break } }
  }
}

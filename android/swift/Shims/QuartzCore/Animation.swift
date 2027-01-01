#if canImport(Android)
import Android
#else
import Glibc
#endif

public func CACurrentMediaTime() -> CFTimeInterval { var t = timespec(); clock_gettime(CLOCK_MONOTONIC, &t); return Double(t.tv_sec) + Double(t.tv_nsec) * 1e-9 }

public struct CAMediaTimingFunctionName: Hashable, Sendable { let id: Int; public static let linear = Self(id: 0), easeIn = Self(id: 1), easeOut = Self(id: 2), easeInEaseOut = Self(id: 3), `default` = Self(id: 4) }
public final class CAMediaTimingFunction: @unchecked Sendable {
  let a, b, c, d: Double
  public init(controlPoints a: Float, _ b: Float, _ c: Float, _ d: Float) { (self.a, self.b, self.c, self.d) = (Double(a), Double(b), Double(c), Double(d)) }
  public convenience init(name: CAMediaTimingFunctionName) { switch name { case .linear: self.init(controlPoints: 0, 0, 1, 1); case .easeIn: self.init(controlPoints: 0.42, 0, 1, 1); case .easeOut: self.init(controlPoints: 0, 0, 0.58, 1); case .easeInEaseOut: self.init(controlPoints: 0.42, 0, 0.58, 1); default: self.init(controlPoints: 0.25, 0.1, 0.25, 1) } }
  package func value(_ x: Double) -> Double {
    if x <= 0 { return 0 }; if x >= 1 { return 1 }; if a == b && c == d { return x }
    func f(_ p: Double, _ q: Double, _ t: Double) -> Double { let u = 1 - t; return 3 * u * u * t * p + 3 * u * t * t * q + t * t * t }
    var lo = 0.0, hi = 1.0; for _ in 0..<24 { let m = (lo + hi) / 2; if f(a, c, m) < x { lo = m } else { hi = m } }; return f(b, d, (lo + hi) / 2)
  }
}
public struct CAMediaTimingFillMode: Hashable, Sendable { let id: Int; public static let removed = Self(id: 0), forwards = Self(id: 1), backwards = Self(id: 2), both = Self(id: 3) }
public struct CAAnimationCalculationMode: Hashable, Sendable { let id: Int; public static let linear = Self(id: 0), discrete = Self(id: 1), paced = Self(id: 2), cubic = Self(id: 3), cubicPaced = Self(id: 4) }
public struct CATransitionType: Hashable, Sendable { let id: Int; public static let fade = Self(id: 0), moveIn = Self(id: 1), push = Self(id: 2), reveal = Self(id: 3) }
public struct CATransitionSubtype: Hashable, Sendable { let id: Int; public static let fromRight = Self(id: 0), fromLeft = Self(id: 1), fromTop = Self(id: 2), fromBottom = Self(id: 3) }
public protocol CAAnimationDelegate: AnyObject { func animationDidStart(_ a: CAAnimation); func animationDidStop(_ a: CAAnimation, finished: Bool) }
extension CAAnimationDelegate { public func animationDidStart(_ a: CAAnimation) {}; public func animationDidStop(_ a: CAAnimation, finished: Bool) {} }
@frozen public struct CAFrameRateRange: Equatable, Sendable { public var minimum, maximum: Float, preferred: Float?; public init(minimum: Float, maximum: Float, preferred: Float? = nil) { (self.minimum, self.maximum, self.preferred) = (minimum, maximum, preferred) }; public static let `default` = CAFrameRateRange(minimum: 0, maximum: 0) }

open class CAAnimation: NSObject, @unchecked Sendable {
  public var duration: CFTimeInterval = 0, beginTime: CFTimeInterval = 0, timeOffset: CFTimeInterval = 0, speed: Float = 1, repeatCount: Float = 0, repeatDuration: CFTimeInterval = 0, autoreverses = false
  public var fillMode = CAMediaTimingFillMode.removed, timingFunction: CAMediaTimingFunction?, isRemovedOnCompletion = true, preferredFrameRateRange = CAFrameRateRange.default
  public var delegate: CAAnimationDelegate?
  public override init() { super.init() }
  package var started: Double?
  package var length: Double { let d = (duration == 0 ? 0.25 : duration) * (autoreverses ? 2 : 1); return repeatDuration > 0 ? repeatDuration : d * Double(repeatCount == 0 ? 1 : repeatCount) }
  /// Progress of one cycle, or nil outside the active time and its fill. `now` is relative to the parent.
  package func progress(_ now: Double) -> Double? {
    let t = (now - beginTime) * Double(speed) + timeOffset, one = duration == 0 ? 0.25 : duration
    if t < 0 { return fillMode == .backwards || fillMode == .both ? shaped(0) : nil }
    if t >= length { guard fillMode == .forwards || fillMode == .both else { return nil }; return shaped(autoreverses ? 0 : 1) }
    let cycle = autoreverses ? one * 2 : one; var u = t.truncatingRemainder(dividingBy: cycle) / one; if u > 1 { u = 2 - u }; return shaped(u)
  }
  package func shaped(_ u: Double) -> Double { timingFunction?.value(u) ?? u }
  package func finished(_ now: Double) -> Bool { (now - beginTime) * Double(speed) + timeOffset >= length }
  package func apply(_ now: Double, to l: inout CALayer.Values, _ layer: CALayer) {}
}
open class CAPropertyAnimation: CAAnimation, @unchecked Sendable {
  public var keyPath: String?, isAdditive = false, isCumulative = false
  public convenience init(keyPath: String?) { self.init(); self.keyPath = keyPath }
  package func put(_ v: CAValue, to l: inout CALayer.Values) { guard let keyPath else { return }; l.set(keyPath, v, add: isAdditive) }
}
open class CABasicAnimation: CAPropertyAnimation, @unchecked Sendable {
  public var fromValue: Any?, toValue: Any?, byValue: Any?
  package override func apply(_ now: Double, to l: inout CALayer.Values, _ layer: CALayer) {
    guard let keyPath, let u = progress(now) else { return }
    let here = l.get(keyPath), zero = here?.zero
    var a = CAValue(fromValue), b = CAValue(toValue); if let by = CAValue(byValue) { if a == nil { a = here }; if b == nil, let a { b = a.plus(by) } }
    guard let from = a ?? (isAdditive ? zero : here), let to = b ?? (isAdditive ? zero : here) else { return }
    put(from.mix(to, u), to: &l)
  }
}
public final class CASpringAnimation: CABasicAnimation, @unchecked Sendable {
  public var mass: CGFloat = 1, stiffness: CGFloat = 100, damping: CGFloat = 10, initialVelocity: CGFloat = 0
  public var settlingDuration: CFTimeInterval { let z = damping / (2 * (stiffness * mass).squareRoot()), w = (stiffness / mass).squareRoot(); return Double(min(10, 6.9 / max(0.01, min(z, 1) * w))) }
  package override func shaped(_ u: Double) -> Double {
    let t = CGFloat(u * (duration == 0 ? settlingDuration : duration)), w = (stiffness / mass).squareRoot(), z = damping / (2 * (stiffness * mass).squareRoot()), v = -initialVelocity
    if z < 1 { let wd = w * (1 - z * z).squareRoot(); return Double(1 - exp(-z * w * t) * (cos(wd * t) + (z * w + v) / wd * sin(wd * t))) }
    return Double(1 - exp(-w * t) * (1 + (w + v) * t))
  }
}
public final class CAKeyframeAnimation: CAPropertyAnimation, @unchecked Sendable {
  public var values: [Any]?, path: CGPath?, keyTimes: [NSNumber]?, timingFunctions: [CAMediaTimingFunction]?, calculationMode = CAAnimationCalculationMode.linear
  package override func apply(_ now: Double, to l: inout CALayer.Values, _ layer: CALayer) {
    guard let u = progress(now) else { return }
    let v = path.map { p in p.flattened().flatMap { $0 }.map { CAValue.point($0) } } ?? (values ?? []).compactMap { CAValue($0) }; guard let first = v.first else { return }
    let n = v.count; if n == 1 { return put(first, to: &l) }
    if calculationMode == .discrete {
      let k = keyTimes.map(\.count) ?? 0, i = k > 0 ? (keyTimes!.lastIndex { $0.doubleValue <= u } ?? 0) : Int(u * Double(n)); return put(v[min(n - 1, i)], to: &l)
    }
    let times = keyTimes.flatMap { $0.count == n ? $0.map(\.doubleValue) : nil } ?? (0..<n).map { Double($0) / Double(n - 1) }
    let i = min(n - 2, max(0, (times.lastIndex { $0 <= u } ?? 0))), span = times[i + 1] - times[i]; var k = span > 0 ? (u - times[i]) / span : 1
    if let f = timingFunctions, i < f.count { k = f[i].value(k) }
    put(v[i].mix(v[i + 1], min(1, max(0, k))), to: &l)
  }
}
public final class CAAnimationGroup: CAAnimation, @unchecked Sendable {
  public var animations: [CAAnimation]?
  package override func apply(_ now: Double, to l: inout CALayer.Values, _ layer: CALayer) { guard let u = progress(now) else { return }; let t = u * (duration == 0 ? 0.25 : duration); for a in animations ?? [] { a.apply(t, to: &l, layer) } }
}
public final class CATransition: CAAnimation, @unchecked Sendable {
  public var type = CATransitionType.fade, subtype: CATransitionSubtype?, startProgress: Float = 0, endProgress: Float = 1
  /// A plain fade or slide of the new content stands in for showing both pictures.
  package override func apply(_ now: Double, to l: inout CALayer.Values, _ layer: CALayer) {
    guard let u = progress(now) else { return }
    if type == .fade { l.opacity *= Float(0.35 + 0.65 * u); return }
    let d = CGFloat(1 - u), b = l.bounds.size; l.opacity *= Float(min(1, 0.2 + u))
    switch subtype { case .some(.fromLeft): l.shift(-b.width * d, 0); case .some(.fromTop): l.shift(0, b.height * d); case .some(.fromBottom): l.shift(0, -b.height * d); default: l.shift(b.width * d, 0) }
  }
}

/// What an animation can carry.
package indirect enum CAValue {
  case number(Double), point(CGPoint), size(CGSize), rect(CGRect), color(CGColor), path(CGPath), transform(CATransform3D), list([CAValue]), image(CGImage)
  package init?(_ v: Any?) {
    guard let v else { return nil }
    switch v {
    case let v as CAValue: self = v
    case let v as CGFloat: self = .number(Double(v)); case let v as Double: self = .number(v); case let v as Float: self = .number(Double(v)); case let v as Int: self = .number(Double(v))
    case let v as CGPoint: self = .point(v); case let v as CGSize: self = .size(v); case let v as CGRect: self = .rect(v); case let v as CATransform3D: self = .transform(v); case let v as CGColor: self = .color(v)
    case let v as CGPath: self = .path(v); case let v as CGImage: self = .image(v); case let v as [Any]: self = .list(v.compactMap { CAValue($0) }); case let v as NSNumber: self = .number(v.doubleValue)
    default: return nil
    }
  }
  var zero: CAValue { switch self { case .number: .number(0); case .point: .point(.zero); case .size: .size(.zero); case .rect: .rect(.zero); default: self } }
  func plus(_ o: CAValue) -> CAValue { switch (self, o) { case (.number(let a), .number(let b)): .number(a + b); case (.point(let a), .point(let b)): .point(CGPoint(x: a.x + b.x, y: a.y + b.y)); default: o } }
  func mix(_ o: CAValue, _ u: Double) -> CAValue {
    let k = CGFloat(u); func m(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * k }
    switch (self, o) {
    case (.number(let a), .number(let b)): return .number(a + (b - a) * u)
    case (.point(let a), .point(let b)): return .point(CGPoint(x: m(a.x, b.x), y: m(a.y, b.y)))
    case (.size(let a), .size(let b)): return .size(CGSize(width: m(a.width, b.width), height: m(a.height, b.height)))
    case (.rect(let a), .rect(let b)): return .rect(CGRect(x: m(a.minX, b.minX), y: m(a.minY, b.minY), width: m(a.width, b.width), height: m(a.height, b.height)))
    case (.color(let a), .color(let b)): let c = a.rgba + (b.rgba - a.rgba) * u; return .color(CGColor(red: CGFloat(c.x), green: CGFloat(c.y), blue: CGFloat(c.z), alpha: CGFloat(c.w)))
    case (.transform(let a), .transform(let b)): return .transform(CATransform3D(rows: zip(a.rows, b.rows).map { zip($0, $1).map { m($0, $1) } }))
    case (.list(let a), .list(let b)) where a.count == b.count: return .list(zip(a, b).map { $0.mix($1, u) })
    case (.path(let a), .path(let b)):
      guard a.steps.count == b.steps.count else { return u < 0.5 ? self : o }; let p = CGMutablePath(); func q(_ x: CGPoint, _ y: CGPoint) -> CGPoint { CGPoint(x: m(x.x, y.x), y: m(x.y, y.y)) }
      for (s, t) in zip(a.steps, b.steps) { switch (s, t) { case (.move(let x), .move(let y)): p.move(to: q(x, y)); case (.line(let x), .line(let y)): p.addLine(to: q(x, y)); case (.curve(let x1, let x2, let x3), .curve(let y1, let y2, let y3)): p.addCurve(to: q(x3, y3), control1: q(x1, y1), control2: q(x2, y2)); case (.close, .close): p.closeSubpath(); default: return u < 0.5 ? self : o } }
      return .path(p)
    default: return u < 0.5 ? self : o
    }
  }
}

public enum CATransaction {
  private final class Level { var disabled = false, duration: Double?, timing: CAMediaTimingFunction?, done: (() -> Void)?, pending = 0, closed = false; func settle() { if closed, pending == 0, let d = done { done = nil; d() } } }
  nonisolated(unsafe) private static var stack = [Level]()
  public static func begin() { let l = Level(); if let t = stack.last { (l.disabled, l.duration, l.timing) = (t.disabled, t.duration, t.timing) }; stack.append(l) }
  public static func commit() { guard let l = stack.popLast() else { return }; l.closed = true; if l.done != nil { DispatchQueue.main.async { l.settle() } } }
  public static func flush() {}
  public static func setDisableActions(_ b: Bool) { stack.last?.disabled = b }
  public static func disableActions() -> Bool { stack.last?.disabled ?? false }
  public static func setAnimationDuration(_ d: CFTimeInterval) { stack.last?.duration = d }
  public static func animationDuration() -> CFTimeInterval { stack.last?.duration ?? 0.25 }
  public static func setAnimationTimingFunction(_ f: CAMediaTimingFunction?) { stack.last?.timing = f }
  public static func setCompletionBlock(_ b: (() -> Void)?) { stack.last?.done = b }
  /// The completion block waits for animations added inside the transaction.
  static func track() -> (() -> Void)? { guard let l = stack.last(where: { $0.done != nil }) else { return nil }; l.pending += 1; return { l.pending -= 1; l.settle() } }
}

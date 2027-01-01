// The values of CoreGraphics that Foundation leaves out on Android.
@_exported import Foundation

@frozen public struct CGVector: Hashable, Sendable { public var dx, dy: CGFloat; public init(dx: CGFloat = 0, dy: CGFloat = 0) { (self.dx, self.dy) = (dx, dy) }; public static let zero = CGVector() }
@frozen public struct CGAffineTransform: Hashable, Sendable {
  public var a, b, c, d, tx, ty: CGFloat
  public init() { (a, b, c, d, tx, ty) = (1, 0, 0, 1, 0, 0) }
  public init(a: CGFloat, b: CGFloat, c: CGFloat, d: CGFloat, tx: CGFloat, ty: CGFloat) { (self.a, self.b, self.c, self.d, self.tx, self.ty) = (a, b, c, d, tx, ty) }
  public init(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ tx: CGFloat, _ ty: CGFloat) { self.init(a: a, b: b, c: c, d: d, tx: tx, ty: ty) }
  public init(translationX x: CGFloat, y: CGFloat) { self.init(a: 1, b: 0, c: 0, d: 1, tx: x, ty: y) }
  public init(scaleX x: CGFloat, y: CGFloat) { self.init(a: x, b: 0, c: 0, d: y, tx: 0, ty: 0) }
  public init(rotationAngle r: CGFloat) { let s = sin(r), k = cos(r); self.init(a: k, b: s, c: -s, d: k, tx: 0, ty: 0) }
  public static let identity = CGAffineTransform()
  public var isIdentity: Bool { self == .identity }
  /// This one first, then the other.
  public func concatenating(_ t: CGAffineTransform) -> CGAffineTransform {
    .init(a: a * t.a + b * t.c, b: a * t.b + b * t.d, c: c * t.a + d * t.c, d: c * t.b + d * t.d, tx: tx * t.a + ty * t.c + t.tx, ty: tx * t.b + ty * t.d + t.ty)
  }
  public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
  public func scaledBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
  public func rotated(by r: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: r).concatenating(self) }
  public func inverted() -> CGAffineTransform {
    let k = a * d - b * c; if k == 0 { return self }
    return .init(a: d / k, b: -b / k, c: -c / k, d: a / k, tx: (c * ty - d * tx) / k, ty: (b * tx - a * ty) / k)
  }
}
extension CGPoint { public func applying(_ t: CGAffineTransform) -> CGPoint { CGPoint(x: t.a * x + t.c * y + t.tx, y: t.b * x + t.d * y + t.ty) } }
extension CGSize { public func applying(_ t: CGAffineTransform) -> CGSize { CGSize(width: t.a * width + t.c * height, height: t.b * width + t.d * height) } }
extension CGRect {
  public func applying(_ t: CGAffineTransform) -> CGRect {
    if isNull || isInfinite { return self }
    let p = [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: minX, y: maxY), CGPoint(x: maxX, y: maxY)].map { $0.applying(t) }
    let x = p.map(\.x), y = p.map(\.y); return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!)
  }
}
public func CGPointMake(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
public func CGRectMake(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }

// Toll-free names that appear in casts.
public typealias CFString = String
public typealias CFData = Data
public typealias CFURL = URL
public typealias CFArray = [Any]
public typealias CFDictionary = [AnyHashable: Any]
public typealias CFTimeInterval = Double
public typealias CFIndex = Int
@frozen public struct CFRange: Sendable { public var location, length: Int; public init(location: Int, length: Int) { (self.location, self.length) = (location, length) } }
public func CFRangeMake(_ l: Int, _ n: Int) -> CFRange { CFRange(location: l, length: n) }

// MARK: Colour
public final class CGColorSpace: @unchecked Sendable, Equatable {
  public let name: String?; public let numberOfComponents: Int
  public static let sRGB: CFString = "kCGColorSpaceSRGB", linearSRGB: CFString = "kCGColorSpaceLinearSRGB", extendedSRGB: CFString = "kCGColorSpaceExtendedSRGB", displayP3: CFString = "kCGColorSpaceDisplayP3", extendedLinearSRGB: CFString = "kCGColorSpaceExtendedLinearSRGB", genericGrayGamma2_2: CFString = "kCGColorSpaceGenericGrayGamma2_2"
  public init?(name: CFString) { self.name = name; numberOfComponents = name == Self.genericGrayGamma2_2 ? 1 : 3 }
  init(count: Int) { name = nil; numberOfComponents = count }
  public static func == (a: CGColorSpace, b: CGColorSpace) -> Bool { a.numberOfComponents == b.numberOfComponents && a.name == b.name }
}
private let deviceRGB = CGColorSpace(count: 3), deviceGray = CGColorSpace(count: 1)
public func CGColorSpaceCreateDeviceRGB() -> CGColorSpace { deviceRGB }
public func CGColorSpaceCreateDeviceGray() -> CGColorSpace { deviceGray }
public enum CGColorRenderingIntent: Int32, Sendable { case defaultIntent, absoluteColorimetric, relativeColorimetric, perceptual, saturation }

public final class CGColor: NSObject, @unchecked Sendable {
  package let rgba: SIMD4<Double>
  public let colorSpace: CGColorSpace?
  public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { rgba = .init(Double(red), Double(green), Double(blue), Double(alpha)); colorSpace = deviceRGB }
  public convenience init(srgbRed: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) { self.init(red: srgbRed, green: green, blue: blue, alpha: alpha) }
  public convenience init(gray: CGFloat, alpha: CGFloat) { self.init(red: gray, green: gray, blue: gray, alpha: alpha) }
  public convenience init?(colorSpace: CGColorSpace, components c: UnsafePointer<CGFloat>) { if colorSpace.numberOfComponents == 1 { self.init(gray: c[0], alpha: c[1]) } else { self.init(red: c[0], green: c[1], blue: c[2], alpha: c[3]) } }
  public static let black = CGColor(gray: 0, alpha: 1), white = CGColor(gray: 1, alpha: 1), clear = CGColor(gray: 0, alpha: 0)
  public var alpha: CGFloat { CGFloat(rgba.w) }
  public var numberOfComponents: Int { 4 }
  public var components: [CGFloat]? { [CGFloat(rgba.x), CGFloat(rgba.y), CGFloat(rgba.z), CGFloat(rgba.w)] }
  public func copy(alpha: CGFloat) -> CGColor? { CGColor(red: CGFloat(rgba.x), green: CGFloat(rgba.y), blue: CGFloat(rgba.z), alpha: alpha) }
  public func converted(to: CGColorSpace, intent: CGColorRenderingIntent, options: CFDictionary?) -> CGColor? { self }
  public override func isEqual(_ o: Any?) -> Bool { (o as? CGColor)?.rgba == rgba }
  public override var hash: Int { rgba.hashValue }
}
public struct CGGradientDrawingOptions: OptionSet, Sendable { public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }; public static let drawsBeforeStartLocation = Self(rawValue: 1), drawsAfterEndLocation = Self(rawValue: 2) }
public final class CGGradient: @unchecked Sendable {
  package let stops: [(Double, SIMD4<Double>)]
  public init?(colorsSpace: CGColorSpace?, colors: CFArray, locations: UnsafePointer<CGFloat>?) {
    let c = (0..<colors.count).compactMap { (colors[$0] as? CGColor)?.rgba }; guard c.count == colors.count, !c.isEmpty else { return nil }
    stops = c.enumerated().map { i, v in (locations.map { Double($0[i]) } ?? (c.count == 1 ? 0 : Double(i) / Double(c.count - 1)), v) }
  }
  public init?(colorSpace: CGColorSpace, colorComponents c: UnsafePointer<CGFloat>, locations: UnsafePointer<CGFloat>?, count: Int) {
    let n = colorSpace.numberOfComponents + 1
    stops = (0..<count).map { i in
      let p = c + i * n, v = n == 2 ? SIMD4(Double(p[0]), Double(p[0]), Double(p[0]), Double(p[1])) : SIMD4(Double(p[0]), Double(p[1]), Double(p[2]), Double(p[3]))
      return (locations.map { Double($0[i]) } ?? (count == 1 ? 0 : Double(i) / Double(count - 1)), v)
    }
  }
}

// MARK: Images
public enum CGImageAlphaInfo: UInt32, Sendable { case none = 0, premultipliedLast, premultipliedFirst, last, first, noneSkipLast, noneSkipFirst, alphaOnly }
public struct CGBitmapInfo: OptionSet, Sendable {
  public let rawValue: UInt32; public init(rawValue: UInt32) { self.rawValue = rawValue }
  public static let byteOrder32Big = Self(rawValue: 4 << 12), byteOrder32Little = Self(rawValue: 2 << 12), alphaInfoMask = Self(rawValue: 31)
}
public final class CGDataProvider: @unchecked Sendable {
  public let data: CFData?
  public init?(data: CFData) { self.data = data }
  public init?(url: CFURL) { guard let d = try? Data(contentsOf: url) else { return nil }; data = d }
  public init?(dataInfo: UnsafeMutableRawPointer?, data p: UnsafeRawPointer, size: Int, releaseData: (UnsafeMutableRawPointer?, UnsafeRawPointer, Int) -> Void) { data = Data(bytes: p, count: size); releaseData(dataInfo, p, size) }
}
/// Always eight bits, premultiplied, RGBA in memory. Other layouts are converted on the way in.
public final class CGImage: NSObject, @unchecked Sendable {
  public let width, height: Int
  package let pixels: [UInt8]
  public let isMask: Bool
  public var bytesPerRow: Int { width * 4 }
  public var bitsPerPixel: Int { 32 }
  public var bitsPerComponent: Int { 8 }
  public var alphaInfo: CGImageAlphaInfo { .premultipliedLast }
  public var bitmapInfo: CGBitmapInfo { .init(rawValue: 1) }
  public var colorSpace: CGColorSpace? { CGColorSpaceCreateDeviceRGB() }
  public var dataProvider: CGDataProvider? { CGDataProvider(data: Data(pixels)) }
  package init(width: Int, height: Int, pixels: [UInt8], isMask: Bool = false) { precondition(pixels.count == width * height * 4); (self.width, self.height, self.pixels, self.isMask) = (width, height, pixels, isMask) }
  public convenience init?(width w: Int, height h: Int, bitsPerComponent: Int, bitsPerPixel: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: CGBitmapInfo, provider: CGDataProvider, decode: UnsafePointer<CGFloat>?, shouldInterpolate: Bool, intent: CGColorRenderingIntent) {
    guard let data = provider.data, bitsPerComponent == 8, w > 0, h > 0, data.count >= bytesPerRow * (h - 1) + w * bitsPerPixel / 8 else { return nil }
    let alpha = CGImageAlphaInfo(rawValue: bitmapInfo.rawValue & 31) ?? .none, little = bitmapInfo.rawValue & 0x7000 == 2 << 12, step = bitsPerPixel / 8
    var out = [UInt8](repeating: 255, count: w * h * 4)
    data.withUnsafeBytes { (src: UnsafeRawBufferPointer) in
      for y in 0..<h { for x in 0..<w {
        let p = y * bytesPerRow + x * step, o = (y * w + x) * 4
        var r, g, b, a: UInt8
        if step == 1 { (r, g, b, a) = (src[p], src[p], src[p], 255) }
        else if step == 3 { (r, g, b, a) = (src[p], src[p + 1], src[p + 2], 255) }
        else {
          let q = little ? (src[p + 3], src[p + 2], src[p + 1], src[p]) : (src[p], src[p + 1], src[p + 2], src[p + 3])
          switch alpha {
          case .premultipliedFirst, .first, .noneSkipFirst: (a, r, g, b) = q
          default: (r, g, b, a) = q
          }
          if alpha == .none || alpha == .noneSkipLast || alpha == .noneSkipFirst { a = 255 }
          if alpha == .last || alpha == .first { let m = UInt32(a); r = UInt8((UInt32(r) * m + 127) / 255); g = UInt8((UInt32(g) * m + 127) / 255); b = UInt8((UInt32(b) * m + 127) / 255) }
        }
        out[o] = r; out[o + 1] = g; out[o + 2] = b; out[o + 3] = a
      } }
    }
    self.init(width: w, height: h, pixels: out)
  }
  public func cropping(to r: CGRect) -> CGImage? {
    let q = r.integral.intersection(CGRect(x: 0, y: 0, width: width, height: height)); guard !q.isNull, q.width >= 1, q.height >= 1 else { return nil }
    let (x, y, w, h) = (Int(q.minX), Int(q.minY), Int(q.width), Int(q.height)); var out = [UInt8](); out.reserveCapacity(w * h * 4)
    for row in y..<y + h { out += pixels[(row * width + x) * 4..<(row * width + x + w) * 4] }
    return CGImage(width: w, height: h, pixels: out)
  }
}

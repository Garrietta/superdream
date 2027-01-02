@_exported import CoreGraphics
import CPlutoVG

public enum CGImageSourceStatus: Int32, Sendable { case statusUnexpectedEOF = -5, statusInvalidData = -4, statusUnknownType = -3, statusReadingHeader = -2, statusIncomplete = -1, statusComplete = 0 }
public let kCGImagePropertyPixelWidth: CFString = "PixelWidth", kCGImagePropertyPixelHeight: CFString = "PixelHeight", kCGImagePropertyDepth: CFString = "Depth", kCGImagePropertyColorModel: CFString = "ColorModel", kCGImagePropertyHasAlpha: CFString = "HasAlpha"
public let kCGImageSourceShouldCache: CFString = "ShouldCache", kCGImageSourceShouldCacheImmediately: CFString = "ShouldCacheImmediately", kCGImageSourceCreateThumbnailFromImageAlways: CFString = "ThumbnailAlways", kCGImageSourceThumbnailMaxPixelSize: CFString = "ThumbnailMax", kCGImageSourceCreateThumbnailWithTransform: CFString = "ThumbnailTransform", kCGImageSourceTypeIdentifierHint: CFString = "Hint"

/// The app's host can decode what PlutoVG cannot, such as HEIC.
public enum ReverieImages { nonisolated(unsafe) public static var decoder: ((Data) -> (width: Int, height: Int, premultipliedRGBA: [UInt8])?)? }

public final class CGImageSource: @unchecked Sendable {
  let data: Data; private var image: CGImage?
  init(_ d: Data) { data = d }
  var type: String? { data.starts(with: [0x89, 0x50, 0x4e, 0x47]) ? "public.png" : data.starts(with: [0xff, 0xd8]) ? "public.jpeg" : data.count > 12 && data[data.startIndex + 4..<data.startIndex + 8].elementsEqual("ftyp".utf8) ? "public.heic" : data.count > 16 && data.starts(with: "RIFF".utf8) && data[data.startIndex + 8..<data.startIndex + 12].elementsEqual("WEBP".utf8) ? "org.webmproject.webp" : nil }
  /// Width and height from a PNG header, without decoding.
  var size: (Int, Int)? {
    if type == "public.png", data.count > 24 { func n(_ o: Int) -> Int { (0..<4).reduce(0) { $0 << 8 | Int(data[data.startIndex + o + $1]) } }; return (n(16), n(20)) }
    if type == "org.webmproject.webp" { var w: Int32 = 0, h: Int32 = 0; return data.withUnsafeBytes { reverie_webp_size($0.baseAddress, $0.count, &w, &h) } ? (Int(w), Int(h)) : nil }
    return decoded().map { ($0.width, $0.height) }
  }
  func decoded() -> CGImage? {
    if let image { return image }
    if type == "public.heic" { image = ReverieImages.decoder?(data).map { CGImage(width: $0.width, height: $0.height, pixels: $0.premultipliedRGBA) }; return image }
    if type == "org.webmproject.webp" {
      guard let (w, h) = size, w > 0, h > 0, w <= 16384, h <= 16384 else { return nil }; var px = [UInt8](repeating: 0, count: w * h * 4)
      let ok = data.withUnsafeBytes { d in px.withUnsafeMutableBufferPointer { reverie_webp_decode(d.baseAddress, d.count, $0.baseAddress, Int32(w), Int32(h)) } }; if ok { image = CGImage(width: w, height: h, pixels: px) }; return image
    }
    image = data.withUnsafeBytes { raw -> CGImage? in
      guard let base = raw.baseAddress, let s = plutovg_surface_load_from_image_data(base, Int32(raw.count)) else { return nil }; defer { plutovg_surface_destroy(s) }
      let w = Int(plutovg_surface_get_width(s)), h = Int(plutovg_surface_get_height(s)), stride = Int(plutovg_surface_get_stride(s)), p = plutovg_surface_get_data(s)!
      let out = [UInt8](unsafeUninitializedCapacity: w * h * 4) { b, n in
        for y in 0..<h { let q = p + y * stride; for x in 0..<w { let i = x * 4, o = (y * w + x) * 4; b[o] = q[i + 2]; b[o + 1] = q[i + 1]; b[o + 2] = q[i]; b[o + 3] = q[i + 3] } }
        n = w * h * 4
      }
      return CGImage(width: w, height: h, pixels: out)
    }
    return image
  }
}
public func CGImageSourceCreateWithURL(_ u: CFURL, _ o: CFDictionary?) -> CGImageSource? { (try? Data(contentsOf: u, options: .mappedIfSafe)).map(CGImageSource.init) }
public func CGImageSourceCreateWithData(_ d: CFData, _ o: CFDictionary?) -> CGImageSource? { CGImageSource(d) }
public func CGImageSourceGetCount(_ s: CGImageSource) -> Int { s.type == nil ? 0 : 1 }
public func CGImageSourceGetType(_ s: CGImageSource) -> CFString? { s.type }
public func CGImageSourceGetStatusAtIndex(_ s: CGImageSource, _ i: Int) -> CGImageSourceStatus { s.decoded() == nil ? .statusInvalidData : .statusComplete }
public func CGImageSourceGetStatus(_ s: CGImageSource) -> CGImageSourceStatus { CGImageSourceGetStatusAtIndex(s, 0) }
public func CGImageSourceCopyPropertiesAtIndex(_ s: CGImageSource, _ i: Int, _ o: CFDictionary?) -> CFDictionary? { s.size.map { [kCGImagePropertyPixelWidth: $0.0, kCGImagePropertyPixelHeight: $0.1] } }
public func CGImageSourceCreateImageAtIndex(_ s: CGImageSource, _ i: Int, _ o: CFDictionary?) -> CGImage? { s.decoded() }
public func CGImageSourceCreateThumbnailAtIndex(_ s: CGImageSource, _ i: Int, _ o: CFDictionary?) -> CGImage? {
  guard let m = s.decoded() else { return nil }; let limit = o?[kCGImageSourceThumbnailMaxPixelSize] as? Int ?? max(m.width, m.height), k = min(1, Double(limit) / Double(max(m.width, m.height))); if k == 1 { return m }
  let w = max(1, Int((Double(m.width) * k).rounded())), h = max(1, Int((Double(m.height) * k).rounded())), c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: 1)
  c?.draw(m, in: CGRect(x: 0, y: 0, width: w, height: h)); return c?.makeImage()
}

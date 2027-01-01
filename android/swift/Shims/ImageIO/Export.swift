import CPlutoVG

extension CGImage {
  /// The picture as a PNG file.
  public func pngData() -> Data? {
    var px = pixels; for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2) }; var out = Data()
    return px.withUnsafeMutableBufferPointer { p in
      guard let s = plutovg_surface_create_for_data(p.baseAddress!, Int32(width), Int32(height), Int32(width * 4)) else { return nil }; defer { plutovg_surface_destroy(s) }
      return withUnsafeMutablePointer(to: &out) { box in plutovg_surface_write_to_png_stream(s, { c, d, n in c!.assumingMemoryBound(to: Data.self).pointee.append(d!.assumingMemoryBound(to: UInt8.self), count: Int(n)) }, box) } ? out : nil
    }
  }
}

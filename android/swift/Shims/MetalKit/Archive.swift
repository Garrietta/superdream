import Compression

extension NSData {
  public enum CompressionAlgorithm: Int, Sendable { case lzfse = 0 }
  public func compressed(using: CompressionAlgorithm) throws -> NSData {
    var out = Data(count: length + length / 8 + 4096)
    let n = out.withUnsafeMutableBytes { compression_encode_buffer($0.baseAddress!.assumingMemoryBound(to: UInt8.self), $0.count, bytes.assumingMemoryBound(to: UInt8.self), length, nil, COMPRESSION_LZFSE) }
    guard n > 0 else { throw CocoaError(.fileWriteUnknown) }; return NSData(data: out.prefix(n))
  }
  public func decompressed(using: CompressionAlgorithm) throws -> NSData {
    var room = Swift.max(1 << 16, length * 8)
    while room <= 1 << 30 {
      var out = Data(count: room); let n = out.withUnsafeMutableBytes { compression_decode_buffer($0.baseAddress!.assumingMemoryBound(to: UInt8.self), $0.count, bytes.assumingMemoryBound(to: UInt8.self), length, nil, COMPRESSION_LZFSE) }
      if n == 0 { break }; if n < room { return NSData(data: out.prefix(n)) }; room *= 2
    }
    throw CocoaError(.fileReadCorruptFile)
  }
}

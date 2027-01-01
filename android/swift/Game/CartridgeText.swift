import EmeraldC
import Foundation

// The two readers that Sources/CartridgeText.h offers to Objective-C, over the same checked C function.
func cartridgeText(_ address: UInt32, until stop: UInt8 = 0xff) -> String {
  withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 192) { b in
    let n = emeraldMenuText(address, stop, b.baseAddress!, 192)
    return n == 0 ? "" : String(decoding: UnsafeBufferPointer(rebasing: b[0..<n]), as: UTF8.self)
  }
}

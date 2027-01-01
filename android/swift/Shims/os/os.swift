@_exported import Foundation

public struct OSAllocatedUnfairLock<State>: @unchecked Sendable {
  private final class Box { let lock = NSLock(); var value: State; init(_ v: State) { value = v } }
  private let box: Box
  public init(initialState: State) { box = Box(initialState) }
  public init(uncheckedState: State) { box = Box(uncheckedState) }
  public func withLock<R>(_ f: (inout State) throws -> R) rethrows -> R { box.lock.lock(); defer { box.lock.unlock() }; return try f(&box.value) }
  public func withLockUnchecked<R>(_ f: (inout State) throws -> R) rethrows -> R { try withLock(f) }
}
extension OSAllocatedUnfairLock where State == Void { public init() { self.init(initialState: ()) }; public func lock() {}; public func unlock() {} }

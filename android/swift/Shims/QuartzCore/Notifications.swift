// Foundation on Linux and Android only watches with closures, so the selector form is built on that.
extension NotificationCenter {
  private final class Watch { weak var owner: AnyObject?; let token: NSObjectProtocol; let name: NSNotification.Name?; init(_ o: AnyObject, _ t: NSObjectProtocol, _ n: NSNotification.Name?) { (owner, token, name) = (o, t, n) } }
  nonisolated(unsafe) private static var watches = [Watch](); private static let gate = NSLock()
  public func addObserver(_ o: AnyObject, selector: Selector, name: NSNotification.Name?, object: Any?) {
    let token = addObserver(forName: name, object: object, queue: nil) { [weak o] n in nonisolated(unsafe) let n = n; if Thread.isMainThread { MainActor.assumeIsolated { if let o { selector.send(to: o, n) } } } else { DispatchQueue.main.async { if let o { selector.send(to: o, n) } } } }
    Self.gate.withLock { Self.watches.removeAll { if $0.owner == nil { removeObserver($0.token as Any); return true }; return false }; Self.watches.append(Watch(o, token, name)) }
  }
  /// Chosen over Foundation's version for views and controllers.
  public func removeObserver(_ o: AnyObject) { Self.gate.withLock { Self.watches.removeAll { if $0.owner === o || $0.token === o { removeObserver($0.token as Any); return true }; return false } } }
  public func removeObserver(_ o: AnyObject, name: NSNotification.Name?, object: Any?) { Self.gate.withLock { Self.watches.removeAll { if $0.owner === o, name == nil || $0.name == name { removeObserver($0.token as Any); return true }; return false } } }
}

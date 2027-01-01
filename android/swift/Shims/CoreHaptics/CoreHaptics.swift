@_exported import Foundation

public let CHHapticTimeImmediate: TimeInterval = 0
public struct CHHapticEventParameter: Sendable { public enum ID: Sendable { case hapticIntensity, hapticSharpness, attackTime, decayTime, releaseTime, sustained }; public var parameterID: ID, value: Float; public init(parameterID: ID, value: Float) { (self.parameterID, self.value) = (parameterID, value) } }
public struct CHHapticEvent: Sendable { public enum EventType: Sendable { case hapticTransient, hapticContinuous }; public let type: EventType, eventParameters: [CHHapticEventParameter], relativeTime, duration: TimeInterval; public init(eventType: EventType, parameters: [CHHapticEventParameter], relativeTime: TimeInterval, duration: TimeInterval = 0) { (type, eventParameters, self.relativeTime, self.duration) = (eventType, parameters, relativeTime, duration) }
  var force: Float { eventParameters.first { $0.parameterID == .hapticIntensity }?.value ?? 1 } }
public struct CHHapticDynamicParameter: Sendable { public enum ID: Sendable { case hapticIntensityControl, hapticSharpnessControl }; public var parameterID: ID, value: Float, relativeTime: TimeInterval; public init(parameterID: ID, value: Float, relativeTime: TimeInterval) { (self.parameterID, self.value, self.relativeTime) = (parameterID, value, relativeTime) } }
public struct CHHapticParameterCurve: Sendable { public struct ControlPoint: Sendable { public var relativeTime: TimeInterval, value: Float; public init(relativeTime: TimeInterval, value: Float) { (self.relativeTime, self.value) = (relativeTime, value) } }; public let parameterID: CHHapticDynamicParameter.ID, controlPoints: [ControlPoint], relativeTime: TimeInterval; public init(parameterID: CHHapticDynamicParameter.ID, controlPoints: [ControlPoint], relativeTime: TimeInterval) { (self.parameterID, self.controlPoints, self.relativeTime) = (parameterID, controlPoints, relativeTime) }
  func value(_ t: Double) -> Float { let p = controlPoints, u = t - relativeTime; guard let a = p.first, let b = p.last else { return 1 }; if u <= a.relativeTime { return a.value }; if u >= b.relativeTime { return b.value }; let i = p.lastIndex { $0.relativeTime <= u }!, c = p[i], d = p[i + 1]; return c.value + (d.value - c.value) * Float((u - c.relativeTime) / max(1e-6, d.relativeTime - c.relativeTime)) } }
public final class CHHapticPattern: @unchecked Sendable {
  let events: [CHHapticEvent], curves: [CHHapticParameterCurve]
  public init(events: [CHHapticEvent], parameterCurves: [CHHapticParameterCurve]) throws { (self.events, curves) = (events, parameterCurves) }
  public init(events: [CHHapticEvent], parameters: [CHHapticDynamicParameter]) throws { (self.events, curves) = (events, []) }
  /// Strength for every 10 ms, the shape Android's vibrator takes.
  var wave: [UInt8] {
    let end = events.map { $0.relativeTime + max(0.02, $0.duration) }.max() ?? 0, n = min(400, Int((end / 0.01).rounded(.up))); let level = curves.first { $0.parameterID == .hapticIntensityControl }
    return (0..<n).map { i in let t = Double(i) * 0.01; var v: Float = 0; for e in events { if e.type == .hapticTransient { if t >= e.relativeTime - 0.005, t < e.relativeTime + 0.015 { v = max(v, e.force) } } else if t >= e.relativeTime, t < e.relativeTime + e.duration { v = max(v, e.force * (level?.value(t) ?? 1)) } }; return UInt8(max(0, min(1, v)) * 255) }
  }
}
public protocol CHHapticPatternPlayer: AnyObject { func start(atTime t: TimeInterval) throws; func stop(atTime t: TimeInterval) throws; func cancel() throws; var isMuted: Bool { get set } }
public protocol CHHapticDeviceCapability { var supportsHaptics: Bool { get }; var supportsAudio: Bool { get } }
/// The host plays a strip of strengths, one per 10 ms, after a delay in seconds.
public enum ReverieVibrator { nonisolated(unsafe) public static var available = false, play: (([UInt8], Double) -> Void)?, stop: (() -> Void)? }
public final class CHHapticEngine: @unchecked Sendable {
  public enum StoppedReason: Int, Sendable { case audioSessionInterrupt = 1, applicationSuspended, idleTimeout, notifyWhenFinished, engineDestroyed, gameControllerDisconnect, systemError = -1 }; public enum FinishedAction: Int, Sendable { case stopEngine = 1, leaveEngineRunning }
  private struct Capability: CHHapticDeviceCapability { var supportsHaptics: Bool { ReverieVibrator.available }; let supportsAudio = false }
  private final class Player: CHHapticPatternPlayer { let wave: [UInt8]; var isMuted = false; init(_ p: CHHapticPattern) { wave = p.wave }; func start(atTime t: TimeInterval) throws { if !isMuted { ReverieVibrator.play?(wave, t == 0 ? 0 : max(0, t - ProcessInfo.processInfo.systemUptime)) } }; func stop(atTime t: TimeInterval) throws { ReverieVibrator.stop?() }; func cancel() throws { ReverieVibrator.stop?() } }
  public static func capabilitiesForHardware() -> CHHapticDeviceCapability { Capability() }
  public init() throws {}
  public var currentTime: TimeInterval { ProcessInfo.processInfo.systemUptime }
  public var playsHapticsOnly = true, isAutoShutdownEnabled = false, isMutedForAudio = false; public var resetHandler: () -> Void = {}; public var stoppedHandler: (StoppedReason) -> Void = { _ in }
  public func start() throws {}; public func start(completionHandler: ((Error?) -> Void)?) { completionHandler?(nil) }; public func stop(completionHandler: ((Error?) -> Void)? = nil) { ReverieVibrator.stop?(); completionHandler?(nil) }
  public func makePlayer(with p: CHHapticPattern) throws -> CHHapticPatternPlayer { Player(p) }
  public func notifyWhenPlayersFinished(finishedHandler: @escaping (Error?) -> FinishedAction) { _ = finishedHandler(nil) }
}

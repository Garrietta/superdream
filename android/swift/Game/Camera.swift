// A calmer battle camera for tall, narrow screens. The game's own camera leans into every blow and back, which fills a
// wide screen nicely but swings a narrow one from side to side several times in two seconds.
import Foundation
import simd

public enum ReverieCamera {
  /// The player's choice. Off leaves the camera as the game has it.
  nonisolated(unsafe) public static var calm = true
  /// The view while both wait for a command, and the one on screen now.
  nonisolated(unsafe) private static var rest: BattleLens?, shown: BattleLens?
  nonisolated(unsafe) private static var share: Float = 1, waited = 0
  /// How much of a move's own camera is left, and how slowly the view follows it.
  private static let kept: Float = 0.3

  static func steady(_ e: Encounter, _ poses: [Int32: Pose], aspect: Float, _ center: inout SIMD3<Float>, _ theta: inout Float, _ slope: inout Float, _ roll: inout Float, _ size: inout Float) {
    let lens = BattleLens(tick: e.tick, aspect: aspect, center: center, values: SIMD4(theta, slope, roll, size))
    guard calm, aspect < 1.2 else { (rest, shown, share, waited) = (nil, nil, 1, 0); return }
    let dt = Float(e.tick - (shown?.tick ?? e.tick)), fresh = shown.map { dt < 0 || dt > 30 || abs($0.aspect - aspect) > 0.01 } ?? true
    if fresh { (rest, shown, share, waited) = (nil, lens, 1, 0); return }
    // Entrances, throws and captures show one thing at a time and keep their camera.
    let inset = e.trainerOpening && e.releaseFrame < 63 || (e.foeThrow ?? -1) >= 0 || e.duel.capture != nil || e.duel.breach.clock != nil || e.departing
    let blow = e.shot, both = poses[e.allySlot] != nil && poses[e.foeSlot] != nil
    waited = blow == nil && !inset && both ? waited + Int(dt) : 0
    if waited > 45 { rest = lens }
    var wanted: Float = 1
    if let blow, !inset, rest != nil {
      // Whoever leaps or flies high still has to stay in the picture.
      let high = max(poses[blow.side > 0 ? e.allySlot : e.foeSlot]?.lift ?? 0, poses[blow.side > 0 ? e.foeSlot : e.allySlot]?.lift ?? 0)
      wanted = kept + (1 - kept) * min(1, max(0, (high - 0.7) / 1.1))
    }
    share += min(dt / 20, max(-dt / 20, wanted - share))
    var goal = lens
    if let rest, share < 1 { goal.center = rest.center + (lens.center - rest.center) * share; goal.values = rest.values + (lens.values - rest.values) * share }
    let slow = 0.5 + 0.38 * (1 - share) / (1 - kept), answer = 1 - powf(slow, dt), was = shown!
    goal.center = was.center + (goal.center - was.center) * answer; goal.values = was.values + (goal.values - was.values) * answer
    shown = goal; (center, theta, slope, roll, size) = (goal.center, goal.values.x, goal.values.y, goal.values.z, goal.values.w)
  }
}

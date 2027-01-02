// The other trainer at the start of a battle. The game's camera travels to their side while they speak, but nobody stands
// there until they have lost. Here they wait at their mark, and walk off to the side from which their first ball comes.
import Foundation
import ReverieCast
import simd

struct ReverieRival {
  private var look: Int32?, spoke = false, leaving: Int?, age = 0

  init() {}
  init(portrait: Int32) { look = MoveFinish.looks(portrait).first }

  /// Once for each frame of the game, with the line on screen.
  mutating func hear(_ line: String, thrown: Bool) {
    guard look != nil else { return }; age += 1
    if line.contains("would like") { spoke = true }
    if leaving == nil, thrown || (spoke && !line.isEmpty && !line.contains("would like")) { leaving = 0 }
    if let n = leaving { leaving = n + 1; if n > 80 { look = nil } }
  }
  func stage(_ poses: inout [Int32: Pose]) {
    guard let look, poses[8135] == nil else { return }
    // The same mark and the same way out as when they come back after the battle.
    let t = Float(leaving ?? 0), turn = smooth(t, 0, 12), walk = smooth(t, 4, 52), breath = sin(Float(age) * 0.053), way = SIMD2<Float>(3.88, -1.41)
    poses[8135] = Pose(position: SIMD2(10.99, 14.31) + way * walk, graphic: look, scale: 1.04, tilt: 0.007 * breath, yaw: -0.70 + (atan2(way.x, way.y) + 0.70) * turn + 0.013 * breath, phase: walk * 18.2, weight: min(1, sin(.pi * walk) * 2.7))
  }
  /// Who belongs to each of the game's battle portraits, by the figure that those trainers have in the field. Two names mean a pair.
  static let portraits: [Int32: [Int32]] = [
    0: [55], 1: [117], 2: [20], 3: [33], 4: [66], 5: [39], 6: [118], 7: [42], 8: [119], 9: [21], 10: [117], 11: [44], 12: [118], 13: [195], 14: [40], 15: [20], 16: [55], 17: [68, 110], 18: [53], 19: [54], 20: [34], 21: [20], 22: [45], 23: [15], 24: [22],
    25: [39], 26: [120], 27: [66], 28: [66], 29: [31], 30: [32], 31: [39], 32: [65], 33: [37], 34: [47], 35: [48], 36: [121], 37: [122], 38: [123], 39: [124], 40: [125], 41: [126], 42: [127], 43: [128], 44: [129], 45: [130], 46: [132, 131], 47: [218],
    48: [38], 49: [14], 50: [47, 47], 51: [25], 52: [18], 53: [35], 54: [133], 55: [50], 58: [51], 59: [52], 60: [42], 61: [43], 62: [33], 63: [5], 64: [14], 65: [34], 66: [43], 67: [6, 6], 68: [49], 69: [119], 70: [135], 71: [0], 72: [89], 73: [36],
    74: [31], 75: [32], 76: [196], 77: [47], 78: [26, 65], 79: [22, 21], 81: [134], 82: [70], 83: [71], 84: [73], 85: [72], 86: [74], 87: [75], 88: [234], 89: [230], 90: [231], 91: [0], 92: [89],
  ]
}
private func smooth(_ x: Float, _ a: Float, _ b: Float) -> Float { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }

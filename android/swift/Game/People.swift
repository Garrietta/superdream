// Puts the player's own people into the game. They come as finished packs, like the game's own, from the Cast module.
import EmeraldC
import Foundation
import ReverieCast

extension HumanCatalog {
  /// The player's own figure for battles, which the game draws from behind as it throws. The save says whether it is the boy or the girl.
  static var thrower: URL? {
    var girl = ReveriePeople.thrower(girl: false) == nil
    if let port = gameReadFrame()?.pointee, port.crc32 == 0x1f1c_08fb { let save = port.word(0x0300_5d90); if save & 3 == 0, (0x0200_0000..<0x0203_f000).contains(save) { girl = port.byte(save + 8) == 1 } }
    return ReveriePeople.thrower(girl: girl)
  }
  /// Props that a test puts on stage. Empty in the app.
  nonisolated(unsafe) static var staged = [Int32: URL](), extras = [Int32: Pose]()
  /// The player's own model for one of the balls of a battle, or for the bag they came in. Ball 401 knows its kind while it
  /// is thrown to catch. A model made for that kind keeps its own paint. Otherwise the game paints the plain one.
  static func thing(_ id: Int32, _ poses: inout [Int32: Pose]) -> URL? {
    if let u = staged[id] { return u }; if id == 400 { return ReveriePeople.bag }; guard (401...403).contains(id) || id == FlightArrival.shell, let pose = poses[id] else { return nil }
    let kind = id == 401 ? Int(pose.action.y) : 0; guard let (url, own) = ReveriePeople.ball((1...12).contains(kind) ? kind : 0) else { return nil }; if own { poses[id]?.action.y = 0 }; return url
  }
}
public enum EmeraldPeople { public static func prepare() { ReveriePeople.read = { try Packs.data($0) } } }

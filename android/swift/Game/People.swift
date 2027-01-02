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
}
public enum EmeraldPeople { public static func prepare() { ReveriePeople.read = { try Packs.data($0) } } }

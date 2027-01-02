// Which things can be replaced. Their numbers start at 1000, above those of people.
import Foundation

extension Role {
  /// The balls in the order of the game's item list: 1 is the Master Ball and 4 the plain one.
  static let balls: [(String, [String])] = [
    ("Master Ball", ["master ball", "masterball"]), ("Ultra Ball", ["ultra ball", "ultraball", "hyper ball", "hyperball"]), ("Great Ball", ["great ball", "greatball", "super ball", "superball"]), ("Poké Ball", ["poke ball", "pokeball", "pokeballs", "monster ball", "monsterball"]),
    ("Safari Ball", ["safari ball", "safariball"]), ("Net Ball", ["net ball", "netball"]), ("Dive Ball", ["dive ball", "diveball"]), ("Nest Ball", ["nest ball", "nestball"]), ("Repeat Ball", ["repeat ball", "repeatball"]), ("Timer Ball", ["timer ball", "timerball"]), ("Luxury Ball", ["luxury ball", "luxuryball", "gorgeous ball"]), ("Premier Ball", ["premier ball", "premierball", "premium ball"]),
  ]
  /// The berries in the order of the game's list, which is also how the graphics pack numbers them.
  static let berries = ["Cheri", "Chesto", "Pecha", "Rawst", "Aspear", "Leppa", "Oran", "Persim", "Lum", "Sitrus", "Figy", "Wiki", "Mago", "Aguav", "Iapapa", "Razz", "Bluk", "Nanab", "Wepear", "Pinap", "Pomeg", "Kelpsy", "Qualot", "Hondew", "Grepa", "Tamato", "Cornn", "Magost", "Rabuta", "Nomel", "Spelon", "Pamtre", "Watmel", "Durin", "Belue", "Liechi", "Ganlon", "Salac", "Petaya", "Apicot", "Lansat", "Starf", "Enigma"]
  public static let things: [Role] = {
    var l = [Role](); for k in [3, 2, 1, 0] + Array(4..<12) { l.append(Role(1001 + k, k == 3 ? "Poké Ball (also on the ground)" : balls[k].0, balls[k].1)) }
    l += [Role(1100, "Item on the ground", ["item ball", "itemball", "item"]), Role(1101, "Balls on Birch’s table", ["lab ball"]), Role(1102, "Professor Birch’s bag", ["birch bag", "birchs bag", "professors bag", "bag"]), Role(1110, "Strength boulder", ["boulder", "strength rock"]), Role(1111, "Rock Smash rock", ["smash rock", "rock smash", "breakable rock", "cracked rock"]), Role(1112, "Cut tree", ["cut tree", "small tree", "sapling"]), Role(1113, "Fossil", ["fossil", "root fossil", "claw fossil"]), Role(1114, "Trick House puzzle", ["puzzle"])]
    for (i, b) in berries.enumerated() { l.append(Role(1201 + i, b + " Berry", [b.lowercased() + " berry", b.lowercased() + "berry", b.lowercased()])) }; return l
  }()
  init(_ id: Int, _ name: String, _ also: [String]) { (self.id, self.name, self.also) = (id, name, also) }
  static func isThing(_ id: Int) -> Bool { id >= 1000 }

  enum Use { case ball, prop(String), bag }
  /// Where the game shows a thing. Later people of this list win, so that an own model for items on the ground beats the plain ball.
  static func uses(_ id: Int) -> [(slot: Int, use: Use)] {
    switch id {
    case 1004: return [(2004, .ball), (2100, .prop("item")), (2101, .prop("lab-ball"))]
    case 1001...1012: return [(id + 1000, .ball)]
    case 1102: return [(2102, .bag)]
    default: return prop(id + 1000).map { [(id + 1000, .prop($0))] } ?? []
    }
  }
  /// The name of a prop's folder in the graphics pack.
  static func prop(_ slot: Int) -> String? {
    switch slot { case 2100: return "item"; case 2101: return "lab-ball"; case 2110: return "boulder"; case 2111: return "smash"; case 2112: return "sapling"; case 2113: return "fossil"; case 2114: return "puzzle"; case 2201...2243: return "fruit-\(slot - 2200)"; default: return nil }
  }
}

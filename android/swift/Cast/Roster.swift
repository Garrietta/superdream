// Who can be replaced. The numbers are those of the game's own list of field pictures. Trainers of many classes share a
// picture, so a file that is named after a class goes to the picture that the class uses.
import Foundation

public struct Role: Sendable {
  public let id: Int, name: String, also: [String]
  init(_ id: Int, _ name: String, _ also: String...) { (self.id, self.name, self.also) = (id, name, also) }

  public static let all: [Role] = people + things
  public static let people: [Role] = [
    Role(0, "Brendan (you)", "brendan", "yuuki", "ruby hero"), Role(89, "May (you)", "may", "haruka"), Role(64, "Professor Birch", "professor birch", "prof birch", "birch", "odamaki"), Role(215, "Mom", "mom", "mother", "player s mother"),
    Role(135, "Wally", "wally", "mitsuru"), Role(134, "Steven Stone", "steven", "steven stone", "daigo"), Role(133, "Wallace", "wallace", "mikuri"), Role(218, "Juan", "juan", "adan"), Role(219, "Scott", "scott", "enishida"),
    Role(125, "Roxanne", "roxanne", "tsutsuji"), Role(126, "Brawly", "brawly", "touki"), Role(127, "Wattson", "wattson", "tessen"), Role(128, "Flannery", "flannery", "asuna"), Role(129, "Norman", "norman", "senri"), Role(130, "Winona", "winona", "nagi"), Role(131, "Liza", "liza", "lan"), Role(132, "Tate", "tate", "fuu"),
    Role(121, "Sidney", "sidney", "kagetsu"), Role(122, "Phoebe", "phoebe", "fuyou"), Role(123, "Glacia", "glacia", "prim"), Role(124, "Drake", "drake", "genji"),
    Role(195, "Archie", "archie", "aogiri"), Role(196, "Maxie", "maxie", "matsubusa"), Role(117, "Team Aqua grunt, man", "aqua grunt m", "aqua m", "aqua grunt", "team aqua", "matt", "ushio"), Role(118, "Team Aqua grunt, woman", "aqua grunt f", "aqua f", "shelly", "izumi"), Role(119, "Team Magma grunt, man", "magma grunt m", "magma m", "magma grunt", "team magma", "tabitha", "homura"), Role(120, "Team Magma grunt, woman", "magma grunt f", "magma f", "courtney", "kagari"),
    Role(75, "Lucy", "lucy", "azami"), Role(70, "Anabel", "anabel", "lila"), Role(71, "Tucker", "tucker", "heath"), Role(72, "Greta", "greta", "kogomi"), Role(73, "Spenser", "spenser", "ukon"), Role(74, "Noland", "noland", "dahlia"), Role(234, "Brandon", "brandon", "jindai"), Role(230, "Red", "red"), Role(231, "Leaf", "leaf"),
    Role(58, "Nurse", "nurse", "nurse joy", "joy"), Role(83, "Mart clerk", "mart employee", "mart clerk", "clerk", "shop clerk", "shopkeeper"), Role(28, "Receptionist", "receptionist", "link receptionist"), Role(46, "Scientist", "scientist", "scientist m", "lab assistant"), Role(115, "Scientist, second look", "scientist 2", "scientist f"), Role(116, "Devon employee", "devon", "devon employee", "office worker", "worker"), Role(190, "Contest judge", "contest judge", "judge"),
    Role(67, "Reporter, man", "reporter m", "reporter", "ty"), Role(68, "Reporter, woman", "reporter f", "gabby", "interviewer"), Role(110, "Cameraman", "cameraman"), Role(85, "Contest lady", "teala"), Role(84, "Saleswoman", "saleswoman"), Role(99, "Artist", "artist", "painter"), Role(69, "Bard", "bard"), Role(27, "Cook", "cook", "chef"), Role(189, "Game Boy kid", "game boy kid"), Role(223, "Mystery Gift man", "mystery gift man", "deliveryman"), Role(227, "Union Room attendant", "union room attendant"),
    Role(35, "Youngster", "youngster"), Role(36, "Bug Catcher", "bug catcher"), Role(47, "Lass, Psychic (woman)", "lass", "psychic f"), Role(14, "Battle Girl, School Kid (girl)", "battle girl", "school kid f", "schoolkid f", "schoolgirl"), Role(38, "School Kid (boy)", "school kid m", "schoolkid m", "school kid", "schoolkid", "schoolboy"), Role(15, "Rich Boy", "rich boy"), Role(5, "Ninja Boy", "ninja boy"), Role(6, "Twins", "twin", "twins"),
    Role(31, "Camper, Ranger (man)", "camper", "pokemon ranger m", "ranger m", "pokemon ranger"), Role(32, "Picnicker, Ranger (woman)", "picnicker", "pokemon ranger f", "ranger f"), Role(33, "Ace Trainer, Dragon Tamer (man)", "ace trainer m", "cooltrainer m", "ace trainer", "cooltrainer", "dragon tamer", "veteran m"), Role(34, "Ace Trainer, Parasol Lady (woman)", "ace trainer f", "cooltrainer f", "parasol lady", "veteran f"),
    Role(66, "Bird Keeper, Kindler, Guitarist", "bird keeper", "kindler", "guitarist", "delinquent m", "street thug"), Role(65, "Breeder (man), young man", "pokemon breeder m", "breeder m", "pokemon breeder", "young couple m"), Role(20, "Lady, Aroma Lady, Breeder (woman)", "aroma lady", "lady", "pokemon breeder f", "breeder f"), Role(26, "Young woman", "young couple f", "young woman", "waitress", "fairy tale girl"),
    Role(37, "Psychic (man)", "psychic m", "psychic"), Role(40, "Hex Maniac", "hex maniac"), Role(39, "Collector, Poké Maniac, Bug Maniac", "collector", "poke maniac", "pokemaniac", "bug maniac", "maniac"), Role(55, "Hiker, Ruin Maniac", "hiker", "ruin maniac", "backpacker"), Role(44, "Black Belt", "black belt"), Role(45, "Beauty", "beauty"), Role(48, "Gentleman", "gentleman"), Role(49, "Sailor", "sailor"), Role(50, "Fisherman", "fisherman", "angler"),
    Role(42, "Swimmer, man", "swimmer m", "swimmer", "swimmer boy", "free diver m", "scuba diver m"), Role(43, "Swimmer, woman", "swimmer f", "swimmer girl", "free diver", "free diver f", "scuba diver"), Role(53, "Tuber, girl", "tuber f", "tuber"), Role(54, "Tuber, boy", "tuber m"), Role(51, "Triathlete, man, running", "triathlete m", "triathlete", "runner m", "runner"), Role(52, "Triathlete, woman, running", "triathlete f", "runner f"),
    Role(25, "Poké Fan, man", "pokefan m", "poke fan m", "pokefan", "poke fan"), Role(18, "Poké Fan, woman", "pokefan f", "poke fan f"), Role(21, "Expert, man", "expert m", "expert", "old couple m"), Role(22, "Expert, woman", "expert f", "old couple f"), Role(29, "Old man", "old man", "elder", "grandpa"), Role(30, "Old woman", "old woman", "grandma"), Role(139, "Hot spring granny", "hot spring granny"),
    Role(17, "Heavy man", "fat man", "heavy man"), Role(4, "Chubby boy", "quinty", "chubby boy"), Role(19, "Man 1", "man 1"), Role(23, "Man 2", "man 2"), Role(16, "Woman 1", "woman 1", "woman", "housewife"), Role(24, "Woman 3", "woman 3"), Role(7, "Boy 1", "boy 1", "boy", "preschooler m"), Role(9, "Boy 2", "boy 2"), Role(13, "Boy 3", "boy 3"), Role(8, "Girl 1", "girl 1", "girl", "preschooler f"), Role(10, "Girl 2", "girl 2"), Role(11, "Little boy", "little boy"), Role(12, "Little girl", "little girl"),
  ]
  public static func named(_ id: Int) -> String { all.first { $0.id == id }?.name ?? "Number \(id)" }

  /// The looks that go with someone: the player also swims, rides and throws.
  enum Look: Sendable { case walk, race, trick, pitch }
  static func looks(_ id: Int) -> [(slot: Int, look: Look)] {
    switch id {
    case 0: return [(0, .walk), (3, .walk), (2, .walk), (111, .walk), (137, .walk), (1, .race), (63, .trick), (410, .pitch)]
    case 89: return [(89, .walk), (93, .walk), (92, .walk), (112, .walk), (138, .walk), (90, .race), (91, .trick), (411, .pitch)]
    default: return [(id, .walk)]
    }
  }

  // MARK: Finding people by the names of files
  static func words(_ s: String) -> [String] {
    var t = s.replacingOccurrences(of: "♂", with: " m ").replacingOccurrences(of: "♀", with: " f ").folding(options: .diacriticInsensitive, locale: Locale(identifier: "en")), out = [String](), now = ""; t.append(" ")
    for c in t {
      let digit = c.isNumber, letter = c.isLetter; if (!digit && !letter) || (c.isUppercase && now.last?.isLowercase == true) || (digit && now.last?.isLetter == true) || (letter && now.last?.isNumber == true) { if !now.isEmpty { out.append(now.lowercased()) }; now = "" }
      if digit || letter { now.append(c) }
    }
    return out.map { ["male": "m", "man": "m", "boy": "boy", "female": "f", "girl": "girl"][$0] ?? $0 }
  }
  private static let names: [(Int, [String])] = all.flatMap { r in r.also.map { (r.id, words($0)) } }
  /// The people that a path such as "Team Magma/Courtney/model.smd" may be about, the surest first.
  static func guess(_ path: String) -> [(id: Int, sure: Int)] {
    let pieces = path.split(separator: "/").map(String.init); var best = [Int: Int]()
    for (k, piece) in pieces.reversed().enumerated().prefix(4) {
      let w = words(k == 0 ? (piece as NSString).deletingPathExtension : piece); if w.isEmpty { continue }; let plain = w.filter { $0.first?.isLetter == true }.count
      // Short words such as "red" are only a name when little else stands there.
      for (id, n) in names where n.count <= w.count && (n.count > 1 || n[0].count > 3 || plain < 3) { for i in 0...(w.count - n.count) where Array(w[i..<i + n.count]) == n {
        // More words say more, a name in front says more than one behind, and the file says more than its folder.
        let sure = n.count * 100 + n.reduce(0) { $0 + $1.count } * 4 - k * 60 - min(i, 5) * 3 - (w.count - n.count); best[id] = max(best[id] ?? .min, sure); break } }
    }
    return best.map { ($0.key, $0.value) }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
  }
}

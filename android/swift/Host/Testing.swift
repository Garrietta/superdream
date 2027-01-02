// What the tests on a build machine use. It has no window, so pictures are read back from the graphics processor.
import CartridgeCore
import CartridgeUI
import Emerald
import MetalKit

@MainActor public enum ReverieTest {
  public static func picture(_ file: String) { if let d = Host.shared.picture()?.pngData() { try? d.write(to: URL(fileURLWithPath: file)); print("wrote", file) } else { print("no picture for", file) } }
  public static func size(_ w: Int, _ h: Int, _ density: CGFloat) { Host.shared.size(w, h, density) }
  public static func ask(_ q: [String: Any]) { Host.shared.ask(q) }
  public static func events() -> [[String: Any]] { guard let p = Host.shared.take() else { return [] }; return (try? JSONSerialization.jsonObject(with: Data(String(cString: p).utf8))) as? [[String: Any]] ?? [] }
  /// The handheld's own picture, for noticing that the game reacts.
  public static func video() -> Data { gameVideo().map { Data(bytes: $0, count: Int(gameWidth() * gameHeight()) * 4) } ?? Data() }
  public static func show(_ v: UIView) { let c = UIViewController(); c.view.backgroundColor = UIColor(red: 0.2, green: 0.36, blue: 0.3, alpha: 1); c.view.addSubview(v); Host.shared.window.rootViewController = c }
  #if REVERIE_TEST
  /// The renderer on its own, with the installed graphics.
  public typealias Studio = ReverieStudio
  public static func studio(_ rom: String, _ w: Int, _ h: Int) throws -> ReverieStudio? { try Host.shared.ready.map { try ReverieStudio(content: $0, rom: URL(fileURLWithPath: rom), width: w, height: h) } }
  public static func write(_ i: CGImage, _ file: String) { if let d = UIImage(cgImage: i).pngData() { try? d.write(to: URL(fileURLWithPath: file)); print("wrote", file) } }
  public static func standIn(_ on: Bool) { ReverieShelf.standIn = on ? EmeraldPackage.revision : nil }
  #endif
}

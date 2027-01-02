// Runs the host without a phone: draws interface samples, installs the public graphics and boots a homebrew game.
import Foundation
import ReverieHost
import MetalKit

setvbuf(stdout, nil, _IOLBF, 0)
let args = CommandLine.arguments, support = args[1], assets = args[2], out = args[3], steps = Set(args.dropFirst(4)); var bad = 0
/// A line with the time, so that a stuck run shows how far it came.
let origin = CACurrentMediaTime()
func step(_ s: String) { print(String(format: "[%.1f s]", CACurrentMediaTime() - origin), s) }
func fail(_ s: String) { print("FAILED:", s); bad += 1 }

MainActor.assumeIsolated {
  if let e = reverieStart(support, assets, "test", true) { print("start:", String(cString: e)); exit(1) }
  ReverieTest.size(2184, 1968, 2.625); var now = CACurrentMediaTime()
  /// Runs frames until something happens or time is up.
  @MainActor func run(_ seconds: Double, until done: ([String: Any]) -> Bool = { _ in false }) -> [String: Any]? {
    let end = CACurrentMediaTime() + seconds
    while CACurrentMediaTime() < end {
      now = max(now + 1 / 60.0, CACurrentMediaTime()); _ = reverieFrame(now, now + 1 / 60.0, 60)
      for e in ReverieTest.events() { let k = e["event"] as? String ?? ""; if k == "models" || k == "people" { var s = e; s["rows"] = nil; print("event", s); if let r = e["rows"] as? [[String: Any]], !r.isEmpty { print("  first of \(r.count):", r[0]) } } else if k != "roster", k != "progress", k != "wave", k != "tick" { print("event", e) }; if k == "error" { fail("\(e["text"] ?? "")") }; if done(e) { return e } }
      usleep(2000)
    }
    return nil
  }
  if steps.contains("interface") {
    for (name, view) in sampleViews() { ReverieTest.show(view); _ = run(0.3); ReverieTest.picture("\(out)/\(name).png") }
  }
  if steps.contains("graphics") {
    ReverieTest.ask(["do": "status"]); let s = run(600) { $0["event"] as? String == "status" && $0["busy"] as? Bool == false }; print("status", s ?? [:])
    if s?["pack"] as? Bool != true {
      let t = CACurrentMediaTime(); ReverieTest.ask(["do": "download"]); var last = 0.0
      let e = run(1500) { e in if e["event"] as? String == "progress", let a = e["bytes"] as? Double, let b = e["all"] as? Double, a / b > last + 0.1 { last = a / b; print("downloaded", Int(last * 100), "%") }; return e["event"] as? String == "installed" || e["event"] as? String == "error" }
      if e?["event"] as? String == "installed" { print(String(format: "graphics installed in %.0f s", CACurrentMediaTime() - t)) } else { fail("graphics not installed") }; _ = run(1)
    }
  }
  #if REVERIE_TEST
  // Places of the 3D world, without a cartridge. People stand where their shadows are easy to see.
  if steps.contains("world"), let rom = args.last {
    ReverieTest.standIn(true); ReverieTest.ask(["do": "status"]); _ = run(600) { $0["event"] as? String == "status" && $0["busy"] as? Bool == false }
    do {
      guard let studio = try ReverieTest.studio(rom, 936, 1480) else { throw CocoaError(.fileNoSuchFile) }; step("studio")
      let shots: [(String, Int32, Float, Float, [ReverieTest.Studio.Person])] = [
        ("town", 0x900, 10, 9, [.init(1, 6, 12, 10, 0), .init(2, 17, 8, 11, 1)]), ("house", 0x0001, 8, 7, [.init(1001, 17, 6, 6, 0.4)]), ("lab", 0x0401, 6, 8, [.init(1002, 64, 6, 5, 0)]), ("route", 0x1000, 10, 14, []), ("edge", 0x1100, 20, 9, []), ("wide", 0x900, 9, 7, [.init(1, 6, 11, 8, 0)]),
      ]
      for (name, map, x, z, people) in shots {
        let (image, spent) = try studio.show(map: map, x: x, z: z, people: people, size: name == "wide" ? (1714, 1294) : (936, 1480)); ReverieTest.write(image, "\(out)/world-\(name).png")
        step(name + String(format: ": processor %.1f ms a frame, ", spent.dropFirst(2).reduce(0, +) / Double(max(1, spent.count - 2))) + studio.sun()); print("light", studio.light)
      }
      // The land outside the maps: as the original shows it, and with trees wherever they belong.
      for (name, map, x, z, open) in [("bare", Int32(0x1100), Float(26), Float(7), false), ("forest", 0x1100, 26, 7, true), ("south", 0x1100, 20, 17, true), ("coast", 0x1300, 26, 12, true), ("ash", 0x1c00, 50, 8, true), ("sea", 0x2800, 40, 6, true), ("desert", 0x1a00, 34, 60, true)] {
        let (image, _) = try studio.show(map: map, x: x, z: z, size: (936, 1480), patience: 9, outside: open); ReverieTest.write(image, "\(out)/outside-\(name).png"); step("outside " + name)
      }
      let (image, _) = try studio.battle(size: (936, 1480)); ReverieTest.write(image, "\(out)/world-battle.png"); step("battle: " + studio.sun()); print("light", studio.light)
    } catch { fail("studio: \(error)") }
  }
  // The player's own models: invented boxes, named like the real thing, go through matching, conversion and installing.
  if steps.contains("models"), let folder = args.last {
    ReverieTest.standIn(true); ReverieTest.ask(["do": "import", "path": folder + "/blank.gba"]); _ = run(600) { $0["event"] as? String == "status" && $0["busy"] as? Bool == false && $0["pack"] as? Bool == true }; ReverieTest.ask(["do": "models", "act": "open"])
    @MainActor func until(_ stage: String, _ seconds: Double = 300) -> [String: Any]? { let e = run(seconds) { ($0["event"] as? String == "models") && ($0["stage"] as? String == stage) && $0["busy"] == nil || $0["trouble"] != nil }; if e?["trouble"] != nil || e == nil { fail("models: no \(stage): \(e ?? [:])"); return nil }; return e }
    let list = (try? FileManager.default.contentsOfDirectory(atPath: folder + "/models"))?.sorted().map { folder + "/models/" + $0 } ?? []
    if until("source") != nil { step("models open"); ReverieTest.ask(["do": "models", "act": "scan", "kind": "files", "paths": list])
      if let m = until("matches") { step("matched \(m["chosen"] ?? 0) of \(m["files"] ?? 0)"); if m["chosen"] as? Int != list.count - 1 { fail("wrong number of matches") }; ReverieTest.ask(["do": "models", "act": "convert"])
        if let c = until("motion", 600) { step("converted \(c["chosen"] ?? 0), failed \(c["failed"] ?? 0)"); if c["chosen"] as? Int != list.count - 1 { fail("not every model was converted: \(c)") }; for r in c["rows"] as? [[String: Any]] ?? [] { print("  ", r["name"] ?? "", "|", r["note"] ?? ""); if r["note"] as? String != "Moves in battle." { fail("a model stands still") }; if let f = r["face"] as? String, !f.isEmpty { try? FileManager.default.copyItem(atPath: f, toPath: "\(out)/model-\(r["id"] ?? "").png") } }; ReverieTest.ask(["do": "models", "act": "finish"])
          if until("installed", 900) != nil { step("installed"); ReverieTest.ask(["do": "models", "act": "close"]); ReverieTest.ask(["do": "models", "act": "open"])
            if let s = until("source") { step("the game now uses \(s["mine"] ?? 0) of them"); if s["mine"] as? Int != list.count - 1 { fail("the models are not in use") } }
            ReverieTest.ask(["do": "models", "act": "remove"]); if let s = run(600, until: { $0["event"] as? String == "models" && $0["stage"] as? String == "source" && $0["busy"] == nil && $0["mine"] as? Int == 0 }) { step("removed, \(s["mine"] ?? 0) left") } else { fail("the models did not go away") } } } } }
    ReverieTest.ask(["do": "models", "act": "close"]); _ = run(0.3)
  }
  // The player's own people: invented figures in every format are matched, prepared and then stand in the world.
  if steps.contains("people"), let folder = args.last {
    ReverieTest.standIn(true); ReverieTest.ask(["do": "import", "path": folder + "/blank.gba"]); _ = run(600) { $0["event"] as? String == "status" && $0["busy"] as? Bool == false && $0["pack"] as? Bool == true }; ReverieTest.ask(["do": "people", "act": "open"])
    @MainActor func until(_ stage: String, _ seconds: Double = 300, _ more: @escaping ([String: Any]) -> Bool = { _ in true }) -> [String: Any]? { let e = run(seconds) { $0["event"] as? String == "people" && ($0["trouble"] != nil || $0["stage"] as? String == stage && $0["busy"] == nil && more($0)) }; if e?["trouble"] != nil || e == nil { fail("people: no \(stage): \(e ?? [:])"); return nil }; return e }
    if until("source") != nil { step("people open"); ReverieTest.ask(["do": "people", "act": "scan", "paths": [folder + "/people"]])
      if let m = until("matches", 300, { ($0["rows"] as? [[String: Any]])?.allSatisfy { $0["face"] as? String != "" } == true }) { step("matched \(m["chosen"] ?? 0) people in \(m["files"] ?? 0) files"); if m["chosen"] as? Int != 6 { fail("wrong matches: \(m["rows"] ?? "")") }; ReverieTest.ask(["do": "people", "act": "convert"])
        if let c = until("installed", 900) { step("prepared \(c["chosen"] ?? 0), failed \(c["failed"] ?? 0)"); if c["chosen"] as? Int != 6 { fail("not everyone was prepared") }; for r in c["rows"] as? [[String: Any]] ?? [] { print("  ", r["name"] ?? "", "|", r["note"] ?? ""); if let f = r["face"] as? String, !f.isEmpty { try? FileManager.default.copyItem(atPath: f, toPath: "\(out)/person-\(r["id"] ?? "").png") } } } }
      ReverieTest.ask(["do": "people", "act": "close"]); _ = run(0.5)
      do {
        guard let studio = try ReverieTest.studio(folder + "/blank.gba", 936, 1480) else { throw CocoaError(.fileNoSuchFile) }
        let (image, _) = try studio.show(map: 0x900, x: 10, z: 9, people: [.init(1001, 36, 8.6, 9.6, 0.3), .init(1002, 58, 11.4, 9.6, -0.3), .init(1003, 64, 8.6, 11, 0.9, step: 0.05), .init(1004, 1, 11.6, 11.4, 1.1, step: 0.6)]); ReverieTest.write(image, "\(out)/people-town.png")
        for (name, scale) in [("original", 1.0), ("large", 1.4), ("largest", 1.75)] { ReverieTest.ask(["do": "size", "scale": scale]); _ = run(0.1)
          let (picture, _) = try studio.show(map: 0x900, x: 10, z: 9, people: [.init(1001, 35, 8.6, 9.6, 0.3), .init(1002, 58, 11.4, 9.6, -0.3), .init(1003, 64, 5, 8.2, 0), .init(1004, 1, 11.6, 11.4, 1.1, step: 0.6)], props: [("item", 9.3, 10.4), ("lab-ball", 10, 10.6), ("boulder", 10.9, 10.6), ("fruit-7", 9.3, 11.2)]); ReverieTest.write(picture, "\(out)/size-\(name).png") }
        ReverieTest.ask(["do": "size", "scale": 1.4]); _ = run(0.1)
        let (rival, _) = try studio.opening(size: (936, 1480), portrait: 53); ReverieTest.write(rival, "\(out)/people-rival.png")
        let (open, _) = try studio.opening(size: (936, 1480), portrait: 53, ball: (0.8, 0)); ReverieTest.write(open, "\(out)/people-ball.png")
        _ = try studio.show(map: 0x900, x: 10, z: 9, size: (936, 1480), frames: 2)   // The camera starts anew
        let (battle, _) = try studio.battle(size: (936, 1480), throwing: 6); ReverieTest.write(battle, "\(out)/people-battle.png"); step("people drawn")
      } catch { fail("people: \(error)") }
      ReverieTest.ask(["do": "people", "act": "open"]); _ = run(0.5); ReverieTest.ask(["do": "people", "act": "remove"]); if run(30, until: { $0["event"] as? String == "people" && $0["mine"] as? Int == 0 }) == nil { fail("the people did not go away") }; ReverieTest.ask(["do": "people", "act": "close"])
    }
  }
  if steps.contains("play"), let rom = args.last, rom.hasSuffix(".gba") {
    ReverieTest.standIn(true); ReverieTest.ask(["do": "import", "path": rom]); _ = run(2); ReverieTest.ask(["do": "play"])
    let e = run(60) { $0["event"] as? String == "alert" }; ReverieTest.picture("\(out)/boot.png")
    if let b = e?["buttons"] as? [String], let i = b.firstIndex(of: "Classic") { ReverieTest.ask(["do": "choose", "index": i]) } else { fail("no offer to play in Classic") }
    step("wide"); _ = run(60); ReverieTest.picture("\(out)/classic-inner.png"); ReverieTest.size(1968, 2184, 2.625); step("tall"); _ = run(45); ReverieTest.picture("\(out)/classic-tall.png"); ReverieTest.size(1080, 2520, 2.625); _ = run(10); ReverieTest.picture("\(out)/classic-cover.png")
    step("touch")
    // A thumb on the right arrow of the cross has to move the bee. Nothing else may.
    let rest = ReverieTest.video(); _ = run(1); let still = ReverieTest.video(); reverieTouch(0, 0, 355, 1752, now); _ = run(1.5); let moved = ReverieTest.video(); reverieTouch(0, 2, 355, 1752, now); _ = run(0.3)
    func changed(_ a: Data, _ b: Data) -> Int { zip(a, b).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) } }
    print("picture bytes that changed: at rest \(changed(rest, still)), pressing right \(changed(still, moved))"); if moved.isEmpty || changed(still, moved) <= 2 * changed(rest, still) { fail("the cross does nothing") }
    step("fold"); ReverieTest.size(2184, 1968, 2.625); reverieInsets(0, 0, 0, 0, 1092, 0, 1092, 1968); _ = run(20); ReverieTest.picture("\(out)/classic-folded.png"); step("leave"); ReverieTest.ask(["do": "leave"]); _ = run(1)
    let kept = (try? FileManager.default.contentsOfDirectory(atPath: support))?.filter { $0.hasSuffix(".state") || $0.hasSuffix(".sav") } ?? []; print("kept", kept); if !kept.contains(where: { $0.hasSuffix(".state") }) { fail("leaving did not keep the place") }
    step("again"); ReverieTest.ask(["do": "play"]); step("opened"); if run(5, until: { $0["event"] as? String == "alert" && ($0["title"] as? String)?.contains("open game") == true }) != nil { fail("the kept place does not open again") }; ReverieTest.ask(["do": "leave"]); _ = run(1)
  }
  #endif
}
print(bad == 0 ? "all checks passed" : "\(bad) checks failed"); fflush(stdout)
_exit(bad == 0 ? 0 : 1)   // At once: the graphics driver must not be taken down under the thread that still watches it.

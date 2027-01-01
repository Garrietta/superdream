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
      for e in ReverieTest.events() { let k = e["event"] as? String ?? ""; if k != "progress", k != "wave", k != "tick" { print("event", e) }; if k == "error" { fail("\(e["text"] ?? "")") }; if done(e) { return e } }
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
  if let rom = args.last, rom.hasSuffix(".gba") {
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
print(bad == 0 ? "all checks passed" : "\(bad) checks failed"); exit(bad == 0 ? 0 : 1)

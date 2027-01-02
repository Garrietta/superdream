// Runs the game inside an Android window: one frame, one touch, one sound callback at a time.
import AVFAudio
import CReverie
import CartridgeCore
import CartridgeUI
import CoreHaptics
import ReverieLibc
import Emerald
import MetalKit
import ReverieCast
import RvGPU

@MainActor final class Host {
  static let shared = Host()
  private static let package: GamePackage.Type = EmeraldPackage.self
  let window = UIWindow(frame: .zero)
  private var compositor: LayerCompositor?, surface: OpaquePointer?, density: CGFloat = 1, pixels = CGSize.zero, edges = UIEdgeInsets.zero, fold = CGRect.zero
  private var events = [[String: Any]](), text: UnsafeMutablePointer<CChar>?, game: (UIViewController & GameSession)?, alert: UIAlertController?
  private var job: Task<Void, Never>?, checked = false, said = -1.0; private(set) var ready: URL?
  /// For the log: frames drawn, and where their time went.
  private var count = 0, since = 0.0, slowest = 0.0, late = 0, ticks = 0, spent = Spent()
  private struct Spent { var game = 0.0, busy = 0.0, window = 0.0, interface = 0.0, pictures = 0 }
  /// Frames a second at most. Twice as many are smoother, and warm the phone.
  private var pace = 60.0, ran = -1.0
  // Steady pictures. If one in four comes late for three seconds, every second one is left out. Now and then full speed gets another try.
  private var late60 = 0, seen = 0, heavy = 0, turned = 0.0, patience = 20.0
  private func keepTime(_ gap: Double, _ step: Double, _ now: Double) {
    guard game != nil, gap < 0.25 else { (late60, seen) = (0, 0); return }; seen += 1; if gap > step * 1.4 { late60 += 1 }; if seen < 60 { return }
    let bad = late60 > 15; (late60, seen) = (0, 0)
    if ReveriePicture.stride == 1 { heavy = bad ? heavy + 1 : 0; if !bad, now - turned > 30 { patience = 20 }; if heavy < 3, !(bad && now - turned < 4) { return }; if now - turned < 12 { patience = min(160, patience * 2) }; ReveriePicture.stride = 2; (heavy, turned) = (0, now); NSLog("Pictures at half speed, steadily") }
    else if now - turned > patience { ReveriePicture.stride = 1; (heavy, turned) = (0, now); NSLog("Trying full speed again") }
  }

  /// The screen for the player's own models, while it is open.
  private var models: ReverieModels?, asked = 0.0
  private func model(_ q: [String: Any]) {
    let id = q["id"] as? String ?? "", on = q["on"] as? Bool ?? false
    if q["act"] as? String == "open" {
      guard game == nil, ready != nil, let c = cartridge else { tell("models", ["stage": "closed", "trouble": "Add your game and the 3D graphics first."]); return }
      let m = models ?? ReverieModels(Self.package) { [weak self] u in self?.ready = u; self?.status() }; models = m; m.open(c); return
    }
    guard let m = models else { return }
    switch q["act"] as? String {
    case "scan": let p = q["paths"] as? [String] ?? [], kind = q["kind"] as? String ?? ""
      if kind == "pack", let f = p.first, let c = cartridge { m.add(pack: URL(fileURLWithPath: f), c) } else { m.scan(kind: kind, kind == "github" ? p.compactMap { URL(string: $0) } : p.map { URL(fileURLWithPath: $0, isDirectory: kind == "folder") }) }
    case "toggle": if q["stage"] as? String == "matches" || m.matching { m.choose(id, on: on) } else { m.keep(id) }
    case "all": m.chooseAll(on)
    case "keepAll": m.keepAll(movingOnly: q["moving"] as? Bool ?? false)
    case "convert": m.convert()
    case "finish": m.finish()
    case "resume": m.resume()
    case "discard": m.discard()
    case "remove": if let c = cartridge { m.remove(c) }
    case "back": m.back()
    case "cancel": m.cancel()
    case "close": m.close(); models = nil
    default: break
    }
  }

  /// The screen for the player's own people, while it is open.
  private var wardrobe: ReverieWardrobe?, heard = 0.0
  private func people(_ q: [String: Any]) {
    let act = q["act"] as? String, id = q["id"] as? String ?? ""
    if act == "open" {
      guard game == nil, let c = ready, cartridge != nil else { tell("people", ["people": true, "stage": "closed", "trouble": "Add your game and the 3D graphics first."]); return }
      let w = wardrobe ?? ReverieWardrobe(c); wardrobe = w; w.open(); tell("roster", ["people": ReverieWardrobe.roster]); return
    }
    guard let w = wardrobe else { return }
    switch act {
    case "scan": w.scan((q["paths"] as? [String] ?? []).map { URL(fileURLWithPath: $0) })
    case "choose": w.choose(id, q["who"] as? [Int] ?? [])
    case "all": q["on"] as? Bool == true ? w.suggest() : w.clear()
    case "convert": w.convert()
    case "remove": w.remove(Int(id))
    case "back": w.back()
    case "cancel": w.cancel()
    case "close": w.close(); wardrobe = nil
    default: break
    }
  }

  func start(support: String, assets: String, version: String, validate: Bool) -> String? {
    ReverieFolders.support = URL(fileURLWithPath: support, isDirectory: true); ReverieFolders.assets = URL(fileURLWithPath: assets, isDirectory: true); ReverieFolders.version = version
    ReverieFonts.directory = ReverieFolders.assets.appendingPathComponent("fonts", isDirectory: true); ReverieShelf.open([Self.package]); EmeraldPeople.prepare()
    do {
      try FileManager.default.createDirectory(at: ReverieFolders.support, withIntermediateDirectories: true)
      // The app puts older shaders here when the driver crashed on the new ones.
      let older = ReverieFolders.assets.appendingPathComponent("shaders-use.bin"), safe = FileManager.default.fileExists(atPath: older.path); if safe { NSLog("Using the shaders of an earlier version") }
      let shaders = try Data(contentsOf: safe ? older : ReverieFolders.assets.appendingPathComponent("shaders.bin"), options: .mappedIfSafe)
      guard ReverieGPU.start(shaders: shaders, cache: ReverieFolders.support.appendingPathComponent("pipelines.cache").path, validate: validate), let d = MTLCreateSystemDefaultDevice() else { return "Vulkan: " + (ReverieGPU.failure ?? "no device") }
      NSLog("Reverie on %@", d.name)
    } catch { return error.localizedDescription }
    window.backgroundColor = UIColor(red: 0.075, green: 0.055, blue: 0.125, alpha: 1); window.makeKeyAndVisible()
    UIViewController.showAlert = { [weak self] a in self?.show(a) }
    UIApplication.keepAwake = { [weak self] on in self?.tell("awake", ["on": on]) }; UIApplication.open = { [weak self] u in self?.tell("open", ["url": u.absoluteString]) }; UIAccessibility.announce = { [weak self] s in self?.tell("say", ["text": s]) }
    ReverieHaptics.play = { f, s in MainActor.assumeIsolated { Host.shared.tell("tick", ["force": f, "seconds": s]) } }
    ReverieVibrator.available = true; ReverieVibrator.play = { w, d in MainActor.assumeIsolated { Host.shared.tell("wave", ["levels": w.map(Int.init), "delay": d]) } }; ReverieVibrator.stop = { MainActor.assumeIsolated { Host.shared.tell("still", [:]) } }
    ReverieSound.start = { MainActor.assumeIsolated { Host.shared.tell("sound", ["on": true]) }; return true }; ReverieSound.stop = { MainActor.assumeIsolated { Host.shared.tell("sound", ["on": false]) } }
    return nil
  }
  func tell(_ what: String, _ more: [String: Any]) { events.append(more.merging(["event": what]) { a, _ in a }) }
  /// The next batch of events as JSON.
  func take() -> UnsafePointer<CChar>? {
    guard !events.isEmpty, let d = try? JSONSerialization.data(withJSONObject: events) else { events = []; return nil }; events = []; free(text); text = strdup(String(decoding: d, as: UTF8.self)); return UnsafePointer(text)
  }

  // MARK: Window
  func attach(_ native: UnsafeMutableRawPointer?, _ w: Int, _ h: Int, _ d: CGFloat) {
    guard let gpu = MTLCreateSystemDefaultDevice() else { return }
    if let surface { rvDeviceWaitIdle(gpu.raw); rvRelease(UnsafeMutableRawPointer(surface)) }; surface = nil; guard let native, w > 0, h > 0 else { return }
    surface = rvSurfaceCreate(gpu.raw, native); if surface == nil { tell("error", ["text": "Window: " + String(cString: rvDeviceError())]); return }
    if compositor == nil { compositor = LayerCompositor(gpu, format: .bgra8Unorm); if compositor == nil { tell("error", ["text": "Interface shaders: " + String(cString: rvDeviceError())]) } }; size(w, h, d)
  }
  func size(_ w: Int, _ h: Int, _ d: CGFloat) { density = d; UIScreen.density = d; pixels = CGSize(width: w, height: h); arrange(); CALayer.changes &+= 1 }
  func inset(_ i: UIEdgeInsets, _ f: CGRect) { edges = i; fold = f; arrange() }
  private func arrange() {
    if pixels.width <= 0 { return }; let k = 1 / density
    window.resize(CGSize(width: pixels.width * k, height: pixels.height * k), insets: UIEdgeInsets(top: edges.top * k, left: edges.left * k, bottom: edges.bottom * k, right: edges.right * k))
    // Android calls a fold without a gap zero wide. The game keeps its picture and keys a little away from it.
    if fold.width <= 0 && fold.height <= 0 { window.hinge = nil; return }; let f = CGRect(x: fold.minX * k, y: fold.minY * k, width: fold.width * k, height: fold.height * k)
    window.hinge = f.insetBy(dx: f.width < 16 ? (f.width - 16) / 2 : 0, dy: f.height < 16 ? (f.height - 16) / 2 : 0)
  }
  func frame(_ now: Double, _ next: Double, _ rate: Double) -> Bool {
    let step = max(1 / rate, 1 / pace) * ReveriePicture.stride; if now - ran < step - 0.5 / rate { return false }; keepTime(now - ran, step, now); ran = now; let rate = 1 / step; if let models, now - asked > 0.15 { asked = now; if let n = models.news() { tell("models", n) } }; if let wardrobe, now - heard > 0.15 { heard = now; if let n = wardrobe.news() { tell("people", n) } }
    CADisplayLink.screenRate = rate; let begun = CACurrentMediaTime(), work = processorTime(); RunLoop.main.run(until: Date.distantPast)
    window.tick(now, next: now + 1 / rate); check(now); let told = CACurrentMediaTime(), worked = processorTime(); spent.game += told - begun; spent.busy += worked - work; ticks += 1; defer { measure(now, CACurrentMediaTime() - begun) }
    guard let surface, let compositor, compositor.needed(window.layer), let raw = rvSurfaceNext(surface) else { return false }; let open = CACurrentMediaTime(); spent.window += open - told
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(pixels.width), height: Int(pixels.height), mipmapped: false); d.usage = .renderTarget
    let target = MTLTexture(MTLCreateSystemDefaultDevice()!, raw, d)
    compositor.draw(window.layer, into: target, scale: density, time: now) { rvCommandsPresent($0.raw, surface) }; count += 1; spent.interface += CACurrentMediaTime() - open; spent.pictures += compositor.drawnPictures; return true
  }
  private func processorTime() -> Double { var t = timespec(); clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }
  /// For tests: the window as it would look, into a picture.
  func picture() -> CGImage? {
    guard let gpu = MTLCreateSystemDefaultDevice() else { return nil }; if compositor == nil { compositor = LayerCompositor(gpu, format: .rgba8Unorm) }; guard let compositor else { return nil }
    let w = Int(pixels.width), h = Int(pixels.height), d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: false); d.usage = [.renderTarget, .shaderRead]; guard let t = gpu.makeTexture(descriptor: d) else { return nil }
    var wait: MTLCommandBuffer?; compositor.draw(window.layer, into: t, scale: density, time: CACurrentMediaTime()) { wait = $0 }; wait?.waitUntilCompleted()
    var out = [UInt8](repeating: 0, count: w * h * 4); out.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0) }; return CGImage(width: w, height: h, pixels: out)
  }
  // MARK: Light check
  /// Draws the same moment several times, each time without one part of the sunlight, and keeps a picture of each.
  private struct Check { var step = 0, next = 0.0, files = [String]() }
  private var checking: Check?
  private func check(_ now: Double) {
    guard var c = checking, game != nil, window.rootViewController != nil else { return }
    if c.next == 0 { c.next = now + 6; checking = c; return }; if now < c.next { return }   // Time to open the kept place
    if alert != nil { c.next = now + 3; checking = c; return }
    let i = c.step; NSLog("Light check %d, %@: %@", i, ReverieLight.names[i], i < 2 ? ReverieSun.report() : "")
    let f = ReverieFolders.support.appendingPathComponent("light-\(i).png"); if let p = snapshot()?.pngData() { try? p.write(to: f); c.files.append(f.path) }
    c.step += 1; c.next = now + 0.7; let more = c.step < ReverieLight.names.count; ReverieLight.mode = more ? c.step : 0; checking = more ? c : nil
    if !more { tell("light", ["files": c.files, "names": ReverieLight.names]) }
  }
  /// The window as it looks now. The compositor draws it once more, into a picture of the same kind as the window.
  private func snapshot() -> UIImage? {
    guard let gpu = MTLCreateSystemDefaultDevice(), let compositor else { return nil }; let w = Int(pixels.width), h = Int(pixels.height), d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    d.usage = [.renderTarget, .shaderRead]; guard let t = gpu.makeTexture(descriptor: d) else { return nil }; var wait: MTLCommandBuffer?
    compositor.draw(window.layer, into: t, scale: density, time: CACurrentMediaTime()) { wait = $0 }; wait?.waitUntilCompleted(); var px = [UInt8](repeating: 0, count: w * h * 4)
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0) }; for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2); px[i + 3] = 255 }
    return UIImage(cgImage: CGImage(width: w, height: h, pixels: px))
  }
  private func measure(_ now: Double, _ took: Double) {
    slowest = max(slowest, took); if took > 1 / 50.0 { late += 1 }; if now - since < 10 { return }
    if count > 0, since > 0, let gpu = MTLCreateSystemDefaultDevice() {
      let n = Double(max(1, ticks)), k = 1000 / n; var text = [CChar](repeating: 0, count: 1200); rvDeviceTimes(gpu.raw, n, &text, text.count)
      NSLog("%d frames in %.0f s, %d slow, longest %.0f ms. Each: game %.1f ms, %.1f of it waiting, window %.1f, interface %.1f with %d pictures in all. Heat %d. Graphics: %@", count, now - since, late, slowest * 1000, spent.game * k, (spent.game - spent.busy) * k, spent.window * k, spent.interface * k, spent.pictures, ProcessInfo.reportedThermalState.rawValue, String(cString: text))
    }; (count, since, slowest, late, ticks, spent) = (0, now, 0, 0, 0, Spent())
  }
  func touch(_ id: Int, _ phase: Int, _ p: CGPoint, _ t: Double) { window.touch(id, phase, CGPoint(x: p.x / density, y: p.y / density), t) }

  // MARK: Requests
  func ask(_ q: [String: Any]) {
    switch q["do"] as? String {
    case "status": status()
    case "import": add(URL(fileURLWithPath: q["path"] as? String ?? ""))
    case "download": download()
    case "cancel": job?.cancel()
    case "play": play()
    case "leave": leave()
    case "light": checking = Check()
    case "models": model(q)
    case "people": people(q)
    case "pace": pace = q["fps"] as? Double ?? Double(q["fps"] as? Int ?? 60); ReveriePicture.limit = q["full"] as? Bool == true ? 1e9 : 3.0e6
    case "size": ReverieScale.people = min(2, max(0.5, Float(q["scale"] as? Double ?? 1.3)))
    case "camera": ReverieCamera.calm = q["calm"] as? Bool ?? true
    case "heat": ProcessInfo.reportedThermalState = .init(rawValue: min(3, q["level"] as? Int ?? 0)) ?? .nominal; ProcessInfo.reportedPowerSaving = q["saving"] as? Bool ?? false
    case "choose": if let a = alert, let i = q["index"] as? Int, a.actions.indices.contains(i) { alert = nil; a.choose(i) }
    default: break
    }
  }
  private var cartridge: Cartridge? { try? ReverieShelf.games().first { $0.digest == Self.package.revision } }
  private func status() {
    let rom = cartridge, others = (try? ReverieShelf.games())?.count ?? 0
    if checked || job != nil { tell("status", ["rom": rom != nil, "games": others, "pack": ready != nil, "busy": job != nil]); return }
    let p = Self.package, r = p.revision; tell("status", ["rom": rom != nil, "games": others, "pack": false, "busy": true, "checking": true])
    job = Task { let found = await Task.detached { () -> Result<URL?, Error> in Result { try ReverieShelf.content(p, revision: r) } }.value; job = nil; checked = true; if case .success(let u) = found { ready = u } else if case .failure(let e) = found { tell("error", ["text": "The installed graphics can’t be used: " + e.localizedDescription]) }; status() }
  }
  private func add(_ u: URL) {
    do { let c = try ReverieShelf.add(u); tell("imported", ["title": c.title, "emerald": c.digest == Self.package.revision, "digest": c.digest]) } catch { tell("error", ["text": error.localizedDescription]) }; status()
  }
  private func download() {
    if job != nil { return }; let p = Self.package, r = p.revision, a = p.artworkAssembly
    job = Task {
      do { let u = try await ReverieShelf.fetch(p, revision: r, assembly: a) { a, b in DispatchQueue.main.async { Host.shared.progress(a, b) } }; job = nil; ready = u; checked = true; tell("installed", [:]) }
      catch { job = nil; if error is CancellationError { tell("cancelled", [:]) } else { tell("error", ["text": error.localizedDescription]) } }
      status()
    }; status()
  }
  private func progress(_ a: Int64, _ b: Int64) { let t = CACurrentMediaTime(); if a < b, t - said < 0.2 { return }; said = t; tell("progress", ["bytes": a, "all": b]) }
  private func play() {
    if let game { game.resume(); return }; guard let root = ready, let c = cartridge else { status(); return }
    let g = Self.package.makeController(for: c, content: root) { [weak self] in self?.tell("library", [:]) }; game = g; window.rootViewController = g
  }
  private func leave() {
    guard let game else { return }; do { try game.endSession() } catch { tell("error", ["text": "Couldn’t save your place: " + error.localizedDescription]) }; self.game = nil; window.rootViewController = nil; ReverieGPU.saveCache()
  }
  func active(_ on: Bool) { UIApplication.shared.setActive(on); if !on { ReverieGPU.saveCache() } }
  private func show(_ a: UIAlertController) { alert = a; tell("alert", ["title": a.title ?? "", "message": a.message ?? "", "buttons": a.actions.map { $0.title ?? "" }]) }
}

// MARK: C
@_cdecl("reverie_start") public func reverieStart(_ support: UnsafePointer<CChar>, _ assets: UnsafePointer<CChar>, _ version: UnsafePointer<CChar>, _ validate: Bool) -> UnsafePointer<CChar>? {
  let (s, a, v) = (String(cString: support), String(cString: assets), String(cString: version)); let bad = MainActor.assumeIsolated { Host.shared.start(support: s, assets: a, version: v, validate: validate) }; return bad.map { UnsafePointer(strdup($0)) }
}
@_cdecl("reverie_window") public func reverieWindow(_ native: UnsafeMutableRawPointer?, _ w: Int32, _ h: Int32, _ d: Float) { nonisolated(unsafe) let native = native; MainActor.assumeIsolated { Host.shared.attach(native, Int(w), Int(h), CGFloat(d)) } }
@_cdecl("reverie_insets") public func reverieInsets(_ l: Float, _ t: Float, _ r: Float, _ b: Float, _ fl: Float, _ ft: Float, _ fr: Float, _ fb: Float) { MainActor.assumeIsolated { Host.shared.inset(UIEdgeInsets(top: CGFloat(t), left: CGFloat(l), bottom: CGFloat(b), right: CGFloat(r)), CGRect(x: CGFloat(fl), y: CGFloat(ft), width: CGFloat(fr - fl), height: CGFloat(fb - ft))) } }
@_cdecl("reverie_frame") public func reverieFrame(_ now: Double, _ next: Double, _ rate: Double) -> Bool { MainActor.assumeIsolated { Host.shared.frame(now, next, rate) } }
@_cdecl("reverie_touch") public func reverieTouch(_ id: Int32, _ phase: Int32, _ x: Float, _ y: Float, _ t: Double) { MainActor.assumeIsolated { Host.shared.touch(Int(id), Int(phase), CGPoint(x: CGFloat(x), y: CGFloat(y)), t) } }
@_cdecl("reverie_pad") public func reveriePad(_ keys: Int32, _ x: Float, _ y: Float) { MainActor.assumeIsolated { ReveriePad.held = keys; ReveriePad.stick = SIMD2(x, y) } }
@_cdecl("reverie_active") public func reverieActive(_ on: Bool) { MainActor.assumeIsolated { Host.shared.active(on) } }
@_cdecl("reverie_events") public func reverieEvents() -> UnsafePointer<CChar>? { nonisolated(unsafe) var p: UnsafePointer<CChar>?; MainActor.assumeIsolated { p = Host.shared.take() }; return p }
@_cdecl("reverie_ask") public func reverieAsk(_ json: UnsafePointer<CChar>) { let d = Data(String(cString: json).utf8); MainActor.assumeIsolated { if let q = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] { Host.shared.ask(q) } } }
@_cdecl("reverie_sound") public func reverieSound(_ out: UnsafeMutablePointer<Float>, _ frames: Int32) {
  let n = Int(frames); withUnsafeTemporaryAllocation(of: Float.self, capacity: n * 2) { b in let l = b.baseAddress!, r = l + n; ReverieSound.render(l, r, n); for i in 0..<n { out[i * 2] = l[i]; out[i * 2 + 1] = r[i] } }
}
#if os(Android)
/// Android calls this when the app loads the library.
@_cdecl("JNI_OnLoad") public func reverieLoad(_ vm: UnsafeMutableRawPointer, _ reserved: UnsafeMutableRawPointer?) -> Int32 { reverie_bridge(vm) }
#endif

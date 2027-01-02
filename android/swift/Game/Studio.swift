#if REVERIE_TEST
// Draws places of the 3D world without a cartridge, for the tests on a build machine: the scene state that the
// game would supply is set by hand, and everything after that is the game's own renderer.
import CartridgeUI
import EmeraldC
import Foundation
import MetalKit
import simd

@MainActor public final class ReverieStudio {
  private let renderer: Renderer, view: MTKView, profile = EmeraldProfile(), game: Session
  private var time = 100.0
  public struct Person { let id: Int32, graphic: Int32, at: SIMD2<Float>, yaw: Float; public init(_ id: Int32, _ graphic: Int32, _ x: Float, _ z: Float, _ yaw: Float) { (self.id, self.graphic, at, self.yaw) = (id, graphic, SIMD2(x, z), yaw) } }
  public enum Failure: Error { case device, town, pipelines, picture }

  public init(content: URL, rom: URL, width: Int, height: Int) throws {
    guard let device = MTLCreateSystemDefaultDevice() else { throw Failure.device }
    EmeraldGeneration.beginSession(in: content)
    renderer = try Renderer(device); view = MTKView(frame: CGRect(x: 0, y: 0, width: width, height: height), device: device)
    view.colorPixelFormat = .bgra8Unorm_srgb; view.autoResizeDrawable = false; view.drawableSize = CGSize(width: width, height: height)
    let item = ReverieShelf.sample(rom, EmeraldPackage.revision), profile = profile
    guard renderer.prepare(item) != nil else { throw Failure.town }
    game = try Session(item, enhancement: Enhancement(pack: .littleroot, manifest: "scene.json", label: "Studio") { profile })
    profile.encounter.available = renderer.supportsRescue
  }
  /// Draws `frames` frames of a map and returns the last, as a picture, and the milliseconds the processor spent on each.
  public func show(map: Int32, x: Float, z: Float, people: [Person] = [], size: (Int, Int)? = nil, frames: Int = 6) throws -> (CGImage, [Double]) {
    if let size { view.drawableSize = CGSize(width: size.0, height: size.1) }
    profile.mapID = map; profile.region = RegionStream.catalog[map]; profile.missing = []
    if profile.region == nil && map != Region.town { print("no region for", map) }
    var hero = FieldActor(); hero.id = 255; hero.x = x; hero.z = z; hero.face = 1; hero.phase = 1; profile.player = hero
    profile.follow.position = SIMD2(x, z); profile.poses = [255: Pose(position: SIMD2(x, z), graphic: 0, yaw: 0.6)]
    for p in people { profile.poses[p.id] = Pose(position: p.at, graphic: p.graphic, yaw: p.yaw) }
    let limit = CACurrentMediaTime() + 420
    while !renderer.ready(game) { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05)); if CACurrentMediaTime() > limit { throw Failure.pipelines } }
    var spent = [Double]()
    for i in 0..<frames {
      time += 1 / 60.0; let a = processor(); renderer.present(game, in: view, time: time); spent.append((processor() - a) * 1000); view.draw()
      RunLoop.main.run(until: Date(timeIntervalSinceNow: i == 0 ? 1.5 : 0.01))   // Plants and people load beside the first frames
    }
    guard let t = (view.layer as? CAMetalLayer)?.front else { throw Failure.picture }
    var px = [UInt8](repeating: 0, count: t.width * t.height * 4)
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 4, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0) }
    for i in stride(from: 0, to: px.count, by: 4) { px.swapAt(i, i + 2); px[i + 3] = 255 }
    return (CGImage(width: t.width, height: t.height, pixels: px), spent)
  }
  /// What the sun's depth map holds: the share of it that something covers, and its range.
  public func sun() -> String {
    guard let t = renderer.studioSun else { return "no sun map" }
    var px = [UInt16](repeating: 0, count: t.width * t.height)
    px.withUnsafeMutableBytes { t.getBytes($0.baseAddress!, bytesPerRow: t.width * 2, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0) }
    let hit = px.filter { $0 < 65535 }
    return String(format: "sun map %d, covered %.1f %%, from %.3f to %.3f", t.width, 100 * Double(hit.count) / Double(px.count), Double(hit.min() ?? 0) / 65535, Double(hit.max() ?? 0) / 65535)
  }
  public var light: simd_float4x4 { renderer.studioLight }
  private func processor() -> Double { var t = timespec(); clock_gettime(CLOCK_THREAD_CPUTIME_ID, &t); return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9 }
}
#endif

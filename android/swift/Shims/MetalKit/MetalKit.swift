@_exported import UIKit
import CPlutoVG

@preconcurrency @MainActor public protocol MTKViewDelegate: AnyObject { func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize); func draw(in view: MTKView) }

/// Draws only when told to, the one way this game uses it.
@preconcurrency @MainActor open class MTKView: UIView {
  public override class var layerClass: AnyClass { CAMetalLayer.self }
  private var sheet: CAMetalLayer { layer as! CAMetalLayer }
  public weak var delegate: MTKViewDelegate?; public var device: MTLDevice? { didSet { sheet.device = device } }
  public var colorPixelFormat = MTLPixelFormat.bgra8Unorm { didSet { sheet.pixelFormat = colorPixelFormat } }; public var depthStencilPixelFormat = MTLPixelFormat.invalid, depthStencilStorageMode = MTLStorageMode.private, sampleCount = 1, clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1), clearDepth = 1.0, isPaused = false, enableSetNeedsDisplay = false, autoResizeDrawable = true, framebufferOnly = true, preferredFramesPerSecond = 60, presentsWithTransaction = false
  public var drawableSize: CGSize { get { sheet.drawableSize } set { if newValue != sheet.drawableSize { delegate?.mtkView(self, drawableSizeWillChange: newValue); sheet.drawableSize = newValue } } }
  private var drawable: CAMetalDrawable?, depth: MTLTexture?
  public init(frame: CGRect, device: MTLDevice?) { self.device = device; super.init(frame: frame); sheet.device = device; layer.contentsScale = UIScreen.density }
  public required init?(coder: NSCoder) { nil }
  open override var hasDrawing: Bool { false }
  public var currentDrawable: CAMetalDrawable? { if drawable == nil { drawable = sheet.nextDrawable() }; return drawable }
  public var currentRenderPassDescriptor: MTLRenderPassDescriptor? {
    guard let t = currentDrawable?.texture else { return nil }; let p = MTLRenderPassDescriptor()
    p.colorAttachments[0].texture = t; p.colorAttachments[0].loadAction = .clear; p.colorAttachments[0].storeAction = .store; p.colorAttachments[0].clearColor = clearColor
    if depthStencilPixelFormat != .invalid {
      if depth?.width != t.width || depth?.height != t.height { let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: depthStencilPixelFormat, width: t.width, height: t.height, mipmapped: false); d.usage = .renderTarget; d.storageMode = depthStencilStorageMode; depth = device?.makeTexture(descriptor: d) }
      p.depthAttachment.texture = depth; p.depthAttachment.loadAction = .clear; p.depthAttachment.storeAction = .dontCare; p.depthAttachment.clearDepth = clearDepth
    }
    return p
  }
  public func draw() { delegate?.draw(in: self); drawable = nil }
  open override func draw(_ r: CGRect) {}
  open override func layoutSubviews() { super.layoutSubviews(); if autoResizeDrawable { drawableSize = CGSize(width: bounds.width * contentScaleFactor, height: bounds.height * contentScaleFactor) } }
}

public final class MTKTextureLoader: @unchecked Sendable {
  public struct Option: Hashable, Sendable { let id: String; public static let SRGB = Self(id: "srgb"), generateMipmaps = Self(id: "mips"), allocateMipmaps = Self(id: "allocate"), textureUsage = Self(id: "usage"), textureStorageMode = Self(id: "storage"), textureCPUCacheMode = Self(id: "cache"), origin = Self(id: "origin") }
  public enum Failure: Error { case unreadable }
  public let device: MTLDevice; private let queue: MTLCommandQueue?
  public init(device: MTLDevice) { self.device = device; queue = device.makeCommandQueue() }
  public func newTexture(URL u: URL, options: [Option: Any]? = nil) throws -> MTLTexture { try newTexture(data: Data(contentsOf: u, options: .mappedIfSafe), options: options) }
  public func newTexture(data: Data, options o: [Option: Any]? = nil) throws -> MTLTexture {
    var w: Int32 = 0, h: Int32 = 0, n: Int32 = 0
    guard let p = data.withUnsafeBytes({ $0.baseAddress.flatMap { b in reverie_image_decode(b, data.count, &w, &h, &n) } }) else { throw Failure.unreadable }; defer { reverie_image_free(p) }
    return try upload(p, Int(w), Int(h), o)
  }
  public func newTexture(cgImage i: CGImage, options o: [Option: Any]? = nil) throws -> MTLTexture { guard let d = i.dataProvider?.data else { throw Failure.unreadable }; return try d.withUnsafeBytes { try upload($0.baseAddress!, i.width, i.height, o) } }
  private func upload(_ p: UnsafeRawPointer, _ w: Int, _ h: Int, _ o: [Option: Any]?) throws -> MTLTexture {
    let mips = o?[.generateMipmaps] as? Bool ?? false, d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: o?[.SRGB] as? Bool ?? true ? .rgba8Unorm_srgb : .rgba8Unorm, width: w, height: h, mipmapped: mips)
    d.usage = (o?[.textureUsage] as? UInt).map { MTLTextureUsage(rawValue: $0) } ?? .shaderRead; d.storageMode = .shared
    guard let t = device.makeTexture(descriptor: d) else { throw Failure.unreadable }; t.replace(region: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0, withBytes: p, bytesPerRow: w * 4)
    if mips, t.mipmapLevelCount > 1, let c = queue?.makeCommandBuffer(), let b = c.makeBlitCommandEncoder() { b.generateMipmaps(for: t); b.endEncoding(); c.commit() }
    return t
  }
}

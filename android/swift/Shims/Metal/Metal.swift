// The part of Metal the game uses, over the Vulkan layer in android/gpu.
@_exported import Foundation
@_exported import simd
@_exported import Dispatch
import RvGPU

// MARK: Values
@frozen public struct MTLOrigin: Sendable { public var x, y, z: Int; public init(x: Int = 0, y: Int = 0, z: Int = 0) { (self.x, self.y, self.z) = (x, y, z) } }
@frozen public struct MTLSize: Sendable { public var width, height, depth: Int; public init(width: Int, height: Int, depth: Int) { (self.width, self.height, self.depth) = (width, height, depth) } }
@frozen public struct MTLRegion: Sendable { public var origin: MTLOrigin, size: MTLSize; public init(origin: MTLOrigin, size: MTLSize) { (self.origin, self.size) = (origin, size) } }
public func MTLOriginMake(_ x: Int, _ y: Int, _ z: Int) -> MTLOrigin { .init(x: x, y: y, z: z) }
public func MTLSizeMake(_ w: Int, _ h: Int, _ d: Int) -> MTLSize { .init(width: w, height: h, depth: d) }
public func MTLRegionMake2D(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> MTLRegion { .init(origin: .init(x: x, y: y, z: 0), size: .init(width: w, height: h, depth: 1)) }
public func MTLRegionMake3D(_ x: Int, _ y: Int, _ z: Int, _ w: Int, _ h: Int, _ d: Int) -> MTLRegion { .init(origin: .init(x: x, y: y, z: z), size: .init(width: w, height: h, depth: d)) }
@frozen public struct MTLClearColor: Sendable { public var red, green, blue, alpha: Double; public init(red: Double = 0, green: Double = 0, blue: Double = 0, alpha: Double = 1) { (self.red, self.green, self.blue, self.alpha) = (red, green, blue, alpha) } }
public func MTLClearColorMake(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> MTLClearColor { .init(red: r, green: g, blue: b, alpha: a) }
@frozen public struct MTLViewport: Sendable {
  public var originX, originY, width, height, znear, zfar: Double
  public init(originX: Double, originY: Double, width: Double, height: Double, znear: Double, zfar: Double) { (self.originX, self.originY, self.width, self.height, self.znear, self.zfar) = (originX, originY, width, height, znear, zfar) }
}
@frozen public struct MTLScissorRect: Sendable { public var x, y, width, height: Int; public init(x: Int, y: Int, width: Int, height: Int) { (self.x, self.y, self.width, self.height) = (x, y, width, height) } }
@frozen public struct MTLPackedFloat3: Sendable { public var x, y, z: Float; public init() { (x, y, z) = (0, 0, 0) }; public init(_ x: Float, _ y: Float, _ z: Float) { (self.x, self.y, self.z) = (x, y, z) } }
public func MTLPackedFloat3Make(_ x: Float, _ y: Float, _ z: Float) -> MTLPackedFloat3 { .init(x, y, z) }

public enum MTLPixelFormat: UInt, Sendable {
  case invalid = 0, r8Unorm = 10, r16Float = 25, rg8Unorm = 30, rg8Sint = 34, r32Float = 55, rg16Float = 65, rgba8Unorm = 70, rgba8Unorm_srgb = 71, bgra8Unorm = 80, bgra8Unorm_srgb = 81
  case rgba16Float = 115, rgba32Float = 125, astc_6x6_srgb = 190, astc_6x6_ldr = 210, depth16Unorm = 250, depth32Float = 252
}
public enum MTLTextureType: UInt, Sendable { case type2D = 2, type2DArray = 3, type2DMultisample = 4, typeCube = 5, type3D = 7 }
public enum MTLStorageMode: UInt, Sendable { case shared = 0, managed = 1, `private` = 2, memoryless = 3 }
public enum MTLCPUCacheMode: UInt, Sendable { case defaultCache = 0, writeCombined = 1 }
public enum MTLHazardTrackingMode: UInt, Sendable { case `default` = 0, untracked = 1, tracked = 2 }
public struct MTLResourceOptions: OptionSet, Sendable {
  public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }
  public static let storageModeShared = Self([]), cpuCacheModeWriteCombined = Self(rawValue: 1), storageModePrivate = Self(rawValue: 32), hazardTrackingModeUntracked = Self(rawValue: 256)
}
public struct MTLTextureUsage: OptionSet, Sendable {
  public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }
  public static let shaderRead = Self(rawValue: 1), shaderWrite = Self(rawValue: 2), renderTarget = Self(rawValue: 4), pixelFormatView = Self(rawValue: 16)
}
public enum MTLLoadAction: UInt, Sendable { case dontCare = 0, load = 1, clear = 2 }
public enum MTLStoreAction: UInt, Sendable { case dontCare = 0, store = 1, multisampleResolve = 2, storeAndMultisampleResolve = 3 }
public enum MTLMultisampleDepthResolveFilter: UInt, Sendable { case sample0 = 0, min = 1, max = 2 }
public enum MTLCompareFunction: UInt, Sendable { case never = 0, less, equal, lessEqual, greater, notEqual, greaterEqual, always }
public enum MTLBlendOperation: UInt, Sendable { case add = 0, subtract, reverseSubtract, min, max }
public enum MTLBlendFactor: UInt, Sendable {
  case zero = 0, one, sourceColor, oneMinusSourceColor, sourceAlpha, oneMinusSourceAlpha, destinationColor, oneMinusDestinationColor, destinationAlpha, oneMinusDestinationAlpha
  case sourceAlphaSaturated, blendColor, oneMinusBlendColor, blendAlpha, oneMinusBlendAlpha, source1Color, oneMinusSource1Color, source1Alpha, oneMinusSource1Alpha
}
public struct MTLColorWriteMask: OptionSet, Sendable {
  public let rawValue: UInt; public init(rawValue: UInt) { self.rawValue = rawValue }
  public static let alpha = Self(rawValue: 1), blue = Self(rawValue: 2), green = Self(rawValue: 4), red = Self(rawValue: 8), all = Self(rawValue: 15)
}
public enum MTLPrimitiveType: UInt, Sendable { case point = 0, line, lineStrip, triangle, triangleStrip }
public enum MTLIndexType: UInt, Sendable { case uint16 = 0, uint32 = 1 }
public enum MTLCullMode: UInt, Sendable { case none = 0, front, back }
public enum MTLWinding: UInt, Sendable { case clockwise = 0, counterClockwise }
public enum MTLDataType: UInt, Sendable { case float = 3, int = 29, uint = 33, bool = 53 }
public enum MTLGPUFamily: Int, Sendable { case apple1 = 1001, apple2, apple3, apple4, apple5, apple6, apple7, apple8, apple9, mac2 = 2002, metal3 = 5001 }
public enum MTLCommandBufferStatus: UInt, Sendable { case notEnqueued = 0, enqueued, committed, scheduled, completed, error }
public struct MTLCommandBufferError: Error, Sendable {
  public enum Code: Int, Sendable { case none = 0, `internal` = 1, timeout = 2, pageFault = 3, notPermitted = 7, outOfMemory = 8, invalidResource = 9, memoryless = 10 }
  public static let memoryless = Code.memoryless, outOfMemory = Code.outOfMemory
  public var errorCode: Int
}
public struct MTLError: LocalizedError { public let text: String; public var errorDescription: String? { text } }
private func lastError() -> MTLError { MTLError(text: String(cString: rvDeviceError())) }

// MARK: Descriptors
public final class MTLTextureDescriptor: @unchecked Sendable {
  public var textureType = MTLTextureType.type2D, pixelFormat = MTLPixelFormat.rgba8Unorm, width = 1, height = 1, depth = 1, mipmapLevelCount = 1, sampleCount = 1, arrayLength = 1
  public var storageMode = MTLStorageMode.shared, usage = MTLTextureUsage.shaderRead, resourceOptions = MTLResourceOptions(), cpuCacheMode = MTLCPUCacheMode.defaultCache, hazardTrackingMode = MTLHazardTrackingMode.default
  public var allowGPUOptimizedContents = true
  public init() {}
  public static func texture2DDescriptor(pixelFormat: MTLPixelFormat, width: Int, height: Int, mipmapped: Bool) -> MTLTextureDescriptor {
    let d = MTLTextureDescriptor(); (d.pixelFormat, d.width, d.height) = (pixelFormat, width, height)
    if mipmapped { d.mipmapLevelCount = Int.bitWidth - Swift.max(width, height, 1).leadingZeroBitCount }
    return d
  }
}
public final class MTLDepthStencilDescriptor { public var depthCompareFunction = MTLCompareFunction.always, isDepthWriteEnabled = false, label: String?; public init() {} }
public final class MTLDepthStencilState: @unchecked Sendable { let compare: UInt32, write: Bool; init(_ d: MTLDepthStencilDescriptor) { (compare, write) = (UInt32(d.depthCompareFunction.rawValue), d.isDepthWriteEnabled) } }
public final class MTLFunctionConstantValues {
  var values = [RvConstant]()
  public init() {}
  public func setConstantValue(_ value: UnsafeRawPointer, type: MTLDataType, index: Int) {
    let bits: UInt32 = type == .bool ? (value.load(as: UInt8.self) != 0 ? 1 : 0) : value.loadUnaligned(as: UInt32.self)
    values.removeAll { $0.index == UInt32(index) }
    values.append(RvConstant(index: UInt32(index), type: type == .bool ? 0 : type == .uint ? 1 : type == .float ? 2 : 3, bits: bits))
  }
}
public final class MTLFunction: @unchecked Sendable { public let name: String, device: MTLDevice; let constants: [RvConstant]; init(_ name: String, _ device: MTLDevice, _ constants: [RvConstant]) { (self.name, self.device, self.constants) = (name, device, constants) } }
public final class MTLCompileOptions { public init() {}; public var fastMathEnabled = true }
public final class MTLLibrary: @unchecked Sendable {
  public let device: MTLDevice; public var label: String?
  init(_ device: MTLDevice) { self.device = device }
  public func makeFunction(name: String) -> MTLFunction? { rvFunctionExists(device.raw, name) ? MTLFunction(name, device, []) : nil }
  public func makeFunction(name: String, constantValues: MTLFunctionConstantValues) throws -> MTLFunction {
    guard rvFunctionExists(device.raw, name) else { throw MTLError(text: "No shader named \(name)") }
    return MTLFunction(name, device, constantValues.values)
  }
}
public final class MTLRenderPipelineColorAttachmentDescriptor {
  public var pixelFormat = MTLPixelFormat.invalid, isBlendingEnabled = false, writeMask = MTLColorWriteMask.all
  public var rgbBlendOperation = MTLBlendOperation.add, alphaBlendOperation = MTLBlendOperation.add
  public var sourceRGBBlendFactor = MTLBlendFactor.one, destinationRGBBlendFactor = MTLBlendFactor.zero, sourceAlphaBlendFactor = MTLBlendFactor.one, destinationAlphaBlendFactor = MTLBlendFactor.zero
}
/// Metal's attachment arrays return implicitly unwrapped elements.
public final class MTLAttachmentArray<Element> { private var items: [Element]; init(_ make: () -> Element) { items = (0..<4).map { _ in make() } }; public subscript(i: Int) -> Element! { get { items[i] } set { items[i] = newValue } } }
public final class MTLRenderPipelineDescriptor {
  public var label: String?, vertexFunction: MTLFunction?, fragmentFunction: MTLFunction?, rasterSampleCount = 1, isAlphaToCoverageEnabled = false, isRasterizationEnabled = true
  public var depthAttachmentPixelFormat = MTLPixelFormat.invalid, stencilAttachmentPixelFormat = MTLPixelFormat.invalid
  public let colorAttachments = MTLAttachmentArray<MTLRenderPipelineColorAttachmentDescriptor> { .init() }
  public init() {}
}
public class MTLRenderPassAttachmentDescriptor {
  public var texture: MTLTexture?, level = 0, slice = 0, depthPlane = 0, resolveTexture: MTLTexture?, resolveLevel = 0, resolveSlice = 0, loadAction = MTLLoadAction.dontCare, storeAction = MTLStoreAction.dontCare
}
public final class MTLRenderPassColorAttachmentDescriptor: MTLRenderPassAttachmentDescriptor { public var clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1) }
public final class MTLRenderPassDepthAttachmentDescriptor: MTLRenderPassAttachmentDescriptor { public var clearDepth = 1.0, depthResolveFilter = MTLMultisampleDepthResolveFilter.sample0 }
public final class MTLRenderPassDescriptor {
  public let colorAttachments = MTLAttachmentArray<MTLRenderPassColorAttachmentDescriptor> { .init() }
  public var depthAttachment: MTLRenderPassDepthAttachmentDescriptor! = .init()
  public var renderTargetWidth = 0, renderTargetHeight = 0, tileWidth = 0, tileHeight = 0
  public init() {}
}

// MARK: Objects
public protocol MTLResource: AnyObject { var device: MTLDevice { get } }
public final class MTLBuffer: MTLResource, @unchecked Sendable {
  public let device: MTLDevice, length: Int; public var label: String?, storageMode = MTLStorageMode.shared; package let raw: OpaquePointer
  init(_ device: MTLDevice, _ raw: OpaquePointer, _ length: Int) { (self.device, self.raw, self.length) = (device, raw, length) }
  deinit { rvRelease(UnsafeMutableRawPointer(raw)) }
  public func contents() -> UnsafeMutableRawPointer { rvBufferContents(raw)! }
  public var allocatedSize: Int { length }
}
public final class MTLTexture: MTLResource, @unchecked Sendable {
  public let device: MTLDevice, textureType: MTLTextureType, pixelFormat: MTLPixelFormat, width: Int, height: Int, depth: Int, mipmapLevelCount: Int, arrayLength: Int, sampleCount: Int, usage: MTLTextureUsage, storageMode: MTLStorageMode
  public var label: String?; package let raw: OpaquePointer
  package init(_ device: MTLDevice, _ raw: OpaquePointer, _ d: MTLTextureDescriptor) {
    (self.device, self.raw, textureType, pixelFormat, width, height, depth) = (device, raw, d.textureType, d.pixelFormat, d.width, d.height, d.depth)
    (mipmapLevelCount, arrayLength, sampleCount, usage, storageMode) = (d.mipmapLevelCount, d.arrayLength, d.sampleCount, d.usage, d.storageMode)
  }
  deinit { rvRelease(UnsafeMutableRawPointer(raw)) }
  public var allocatedSize: Int { width * height * 4 * sampleCount * arrayLength * max(1, depth) }
  public func replace(region r: MTLRegion, mipmapLevel: Int, withBytes bytes: UnsafeRawPointer, bytesPerRow: Int) { replace(region: r, mipmapLevel: mipmapLevel, slice: 0, withBytes: bytes, bytesPerRow: bytesPerRow, bytesPerImage: 0) }
  public func replace(region r: MTLRegion, mipmapLevel: Int, slice: Int, withBytes bytes: UnsafeRawPointer, bytesPerRow: Int, bytesPerImage: Int) {
    rvTextureReplace(raw, UInt32(r.origin.x), UInt32(r.origin.y), UInt32(r.origin.z), UInt32(r.size.width), UInt32(r.size.height), UInt32(max(1, r.size.depth)), UInt32(mipmapLevel), UInt32(slice), bytes, bytesPerRow, bytesPerImage)
  }
  public func getBytes(_ bytes: UnsafeMutableRawPointer, bytesPerRow: Int, from r: MTLRegion, mipmapLevel: Int) {
    rvTextureGetBytes(raw, bytes, bytesPerRow, UInt32(r.origin.x), UInt32(r.origin.y), UInt32(r.size.width), UInt32(r.size.height), UInt32(mipmapLevel))
  }
}
public final class MTLRenderPipelineState: @unchecked Sendable { package let raw: OpaquePointer; public let device: MTLDevice; public var label: String?; init(_ raw: OpaquePointer, _ device: MTLDevice) { (self.raw, self.device) = (raw, device) }; deinit { rvRelease(UnsafeMutableRawPointer(raw)) } }
public final class MTLComputePipelineState: @unchecked Sendable {
  let raw: OpaquePointer; public let device: MTLDevice, threadExecutionWidth = 32, maxTotalThreadsPerThreadgroup = 1024
  init(_ raw: OpaquePointer, _ device: MTLDevice) { (self.raw, self.device) = (raw, device) }
  deinit { rvRelease(UnsafeMutableRawPointer(raw)) }
}
public final class MTLDevice: @unchecked Sendable, Equatable {
  package let raw: OpaquePointer
  init(_ raw: OpaquePointer) { self.raw = raw }
  public static func == (a: MTLDevice, b: MTLDevice) -> Bool { a === b }
  public var name: String { String(cString: rvDeviceName(raw)) }
  public func supportsTextureSampleCount(_ n: Int) -> Bool { rvDeviceSamples(raw, Int32(n)) }
  /// True for tile-based phones. The layer ignores memoryless where the driver has none.
  public func supportsFamily(_ f: MTLGPUFamily) -> Bool { f.rawValue <= MTLGPUFamily.apple4.rawValue }
  public func makeCommandQueue() -> MTLCommandQueue? { MTLCommandQueue(self) }
  public func makeDefaultLibrary() -> MTLLibrary? { MTLLibrary(self) }
  public func makeLibrary(source: String, options: MTLCompileOptions?) throws -> MTLLibrary { MTLLibrary(self) }   // Compiled ahead by android/shaders
  public func makeDepthStencilState(descriptor: MTLDepthStencilDescriptor) -> MTLDepthStencilState? { MTLDepthStencilState(descriptor) }
  public func makeBuffer(length: Int, options: MTLResourceOptions = []) -> MTLBuffer? { rvBufferCreate(raw, nil, length).map { MTLBuffer(self, $0, length) } }
  public func makeBuffer(bytes: UnsafeRawPointer, length: Int, options: MTLResourceOptions = []) -> MTLBuffer? { rvBufferCreate(raw, bytes, length).map { MTLBuffer(self, $0, length) } }
  /// Vulkan needs its own memory, so this copies and hands the original straight back.
  public func makeBuffer(bytesNoCopy: UnsafeMutableRawPointer, length: Int, options: MTLResourceOptions = [], deallocator: ((UnsafeMutableRawPointer, Int) -> Void)? = nil) -> MTLBuffer? {
    guard let b = makeBuffer(bytes: bytesNoCopy, length: length, options: options) else { return nil }
    deallocator?(bytesNoCopy, length); return b
  }
  public func makeTexture(descriptor d: MTLTextureDescriptor) -> MTLTexture? {
    var q = RvTextureDesc(); q.type = d.textureType == .type2DArray ? 1 : d.textureType == .type2DMultisample ? 2 : d.textureType == .type3D ? 3 : 0
    q.format = UInt32(d.pixelFormat.rawValue); q.width = UInt32(d.width); q.height = UInt32(d.height); q.depth = UInt32(d.depth); q.mips = UInt32(d.mipmapLevelCount); q.layers = UInt32(d.arrayLength)
    q.samples = UInt32(d.textureType == .type2DMultisample ? d.sampleCount : 1); q.usage = UInt32(d.usage.rawValue & 7); q.memoryless = d.storageMode == .memoryless
    return rvTextureCreate(raw, &q).map { MTLTexture(self, $0, d) }
  }
  public func makeComputePipelineState(function f: MTLFunction) throws -> MTLComputePipelineState {
    guard let p = f.constants.withUnsafeBufferPointer({ rvComputePipelineCreate(raw, f.name, $0.baseAddress, UInt32($0.count)) }) else { throw lastError() }
    return MTLComputePipelineState(p, self)
  }
  public func makeRenderPipelineState(descriptor d: MTLRenderPipelineDescriptor) throws -> MTLRenderPipelineState {
    guard let v = d.vertexFunction else { throw MTLError(text: "A pipeline needs a vertex function") }
    var q = RvPipelineDesc(); q.samples = UInt32(d.rasterSampleCount); q.depthFormat = UInt32(d.depthAttachmentPixelFormat.rawValue); q.alphaToCoverage = d.isAlphaToCoverageEnabled
    withUnsafeMutableBytes(of: &q.colors) { raw in
      let c = raw.bindMemory(to: RvColorState.self)
      for i in 0..<4 {
        let a = d.colorAttachments[i]!; if a.pixelFormat == .invalid { break }
        q.colorCount = UInt32(i + 1)
        c[i] = RvColorState(format: UInt32(a.pixelFormat.rawValue), writeMask: UInt32(a.writeMask.rawValue), blend: a.isBlendingEnabled, rgbOp: UInt32(a.rgbBlendOperation.rawValue), alphaOp: UInt32(a.alphaBlendOperation.rawValue),
          srcRGB: UInt32(a.sourceRGBBlendFactor.rawValue), dstRGB: UInt32(a.destinationRGBBlendFactor.rawValue), srcAlpha: UInt32(a.sourceAlphaBlendFactor.rawValue), dstAlpha: UInt32(a.destinationAlphaBlendFactor.rawValue))
      }
    }
    let f = d.fragmentFunction
    let made: OpaquePointer? = v.name.withCString { vn in (f?.name ?? "").withCString { fn in v.constants.withUnsafeBufferPointer { vc in (f?.constants ?? []).withUnsafeBufferPointer { fc in
      q.vertex = vn; q.fragment = f == nil ? nil : fn; q.vertexConstants = vc.baseAddress; q.vertexConstantCount = UInt32(vc.count); q.fragmentConstants = fc.baseAddress; q.fragmentConstantCount = UInt32(fc.count)
      return rvPipelineCreate(raw, &q)
    } } } }
    guard let made else { throw lastError() }
    return MTLRenderPipelineState(made, self)
  }
}
public final class MTLCommandQueue: @unchecked Sendable { public let device: MTLDevice; public var label: String?; init(_ d: MTLDevice) { device = d }; public func makeCommandBuffer() -> MTLCommandBuffer? { rvCommandsCreate(device.raw).map { MTLCommandBuffer($0, device) } } }

public protocol MTLDrawable: AnyObject { var texture: MTLTexture { get }; func present(with commands: MTLCommandBuffer) }
private final class Done { let call: (Double, Double, Bool) -> Void; init(_ c: @escaping (Double, Double, Bool) -> Void) { call = c } }
public final class MTLCommandBuffer: @unchecked Sendable {
  package let raw: OpaquePointer; public let device: MTLDevice; public var label: String?
  public private(set) var gpuStartTime = 0.0, gpuEndTime = 0.0, error: Error?, status = MTLCommandBufferStatus.notEnqueued
  private var handlers = [(MTLCommandBuffer) -> Void](), scheduled = [(MTLCommandBuffer) -> Void]()
  init(_ raw: OpaquePointer, _ device: MTLDevice) { (self.raw, self.device) = (raw, device) }
  deinit { rvRelease(UnsafeMutableRawPointer(raw)) }
  public func addCompletedHandler(_ h: @escaping (MTLCommandBuffer) -> Void) { handlers.append(h) }
  public func addScheduledHandler(_ h: @escaping (MTLCommandBuffer) -> Void) { scheduled.append(h) }
  public func makeRenderCommandEncoder(descriptor: MTLRenderPassDescriptor) -> MTLRenderCommandEncoder? { MTLRenderCommandEncoder(self, descriptor) }
  public func makeComputeCommandEncoder() -> MTLComputeCommandEncoder? { MTLComputeCommandEncoder(self) }
  public func makeBlitCommandEncoder() -> MTLBlitCommandEncoder? { MTLBlitCommandEncoder(self) }
  public func present(_ d: MTLDrawable) { d.present(with: self) }
  public func commit() {
    let box = Done { [self] a, b, bad in   // Keeps this object until the GPU is done
      (gpuStartTime, gpuEndTime, status) = (a, b, bad ? .error : .completed)
      if bad { error = NSError(domain: "MTLCommandBufferErrorDomain", code: 1) }
      for h in handlers { h(self) }
      handlers = []
    }
    rvCommandsOnDone(raw, { context, a, b, bad in Unmanaged<Done>.fromOpaque(context!).takeRetainedValue().call(a, b, bad) }, Unmanaged.passRetained(box).toOpaque())
    status = .committed; rvCommandsCommit(raw)
    for h in scheduled { h(self) }
    scheduled = []
  }
  public func waitUntilCompleted() { rvCommandsWait(raw) }
}
public class MTLCommandEncoder { let commands: MTLCommandBuffer; var raw: OpaquePointer { commands.raw }; public var label: String?; init(_ c: MTLCommandBuffer) { commands = c }; public var device: MTLDevice { commands.device }; public func pushDebugGroup(_ s: String) {}; public func popDebugGroup() {}; public func endEncoding() {} }
public final class MTLRenderCommandEncoder: MTLCommandEncoder {
  init?(_ c: MTLCommandBuffer, _ d: MTLRenderPassDescriptor) {
    super.init(c); var q = RvPass()
    func fill(_ a: MTLRenderPassAttachmentDescriptor, _ clear: (Float, Float, Float, Float), _ filter: UInt) -> RvAttachment {
      var r = RvAttachment(); r.texture = a.texture?.raw; r.resolve = a.resolveTexture?.raw; r.level = UInt32(a.level); r.slice = UInt32(a.slice); r.plane = UInt32(a.depthPlane)
      r.load = UInt32(a.loadAction.rawValue); r.store = UInt32(a.storeAction.rawValue); r.resolveFilter = UInt32(filter); r.clear = clear; return r
    }
    withUnsafeMutableBytes(of: &q.colors) { raw in
      let out = raw.bindMemory(to: RvAttachment.self)
      for i in 0..<4 { let a = d.colorAttachments[i]!; if a.texture == nil { break }; q.colorCount = UInt32(i + 1); let k = a.clearColor; out[i] = fill(a, (Float(k.red), Float(k.green), Float(k.blue), Float(k.alpha)), 0) }
    }
    if let z = d.depthAttachment, z.texture != nil { q.depth = fill(z, (Float(z.clearDepth), 0, 0, 0), z.depthResolveFilter.rawValue) }
    guard q.colorCount > 0 || q.depth.texture != nil else { return nil }
    rvRenderBegin(raw, &q)
  }
  public override func endEncoding() { rvRenderEnd(raw) }
  public func setRenderPipelineState(_ p: MTLRenderPipelineState) { rvRenderPipeline(raw, p.raw) }
  public func setDepthStencilState(_ s: MTLDepthStencilState?) { rvRenderDepth(raw, s?.compare ?? 7, s?.write ?? false) }
  public func setDepthBias(_ bias: Float, slopeScale: Float, clamp: Float) { rvRenderDepthBias(raw, bias, slopeScale, clamp) }
  public func setCullMode(_ m: MTLCullMode) { rvRenderCull(raw, UInt32(m.rawValue)) }
  public func setFrontFacing(_ w: MTLWinding) { rvRenderFront(raw, w == .counterClockwise) }
  public func setViewport(_ v: MTLViewport) { rvRenderViewport(raw, v.originX, v.originY, v.width, v.height, v.znear, v.zfar) }
  public func setScissorRect(_ r: MTLScissorRect) { rvRenderScissor(raw, UInt32(r.x), UInt32(r.y), UInt32(r.width), UInt32(r.height)) }
  public func setBlendColor(red: Float, green: Float, blue: Float, alpha: Float) { rvRenderBlendColor(raw, red, green, blue, alpha) }
  public func setVertexBuffer(_ b: MTLBuffer?, offset: Int, index: Int) { rvSetBuffer(raw, 0, b?.raw, offset, UInt32(index)) }
  public func setFragmentBuffer(_ b: MTLBuffer?, offset: Int, index: Int) { rvSetBuffer(raw, 1, b?.raw, offset, UInt32(index)) }
  public func setVertexBufferOffset(_ offset: Int, index: Int) { rvSetBufferOffset(raw, 0, offset, UInt32(index)) }
  public func setFragmentBufferOffset(_ offset: Int, index: Int) { rvSetBufferOffset(raw, 1, offset, UInt32(index)) }
  public func setVertexBytes(_ p: UnsafeRawPointer, length: Int, index: Int) { rvSetBytes(raw, 0, p, length, UInt32(index)) }
  public func setFragmentBytes(_ p: UnsafeRawPointer, length: Int, index: Int) { rvSetBytes(raw, 1, p, length, UInt32(index)) }
  public func setVertexTexture(_ t: MTLTexture?, index: Int) { rvSetTexture(raw, 0, t?.raw, UInt32(index)) }
  public func setFragmentTexture(_ t: MTLTexture?, index: Int) { rvSetTexture(raw, 1, t?.raw, UInt32(index)) }
  public func setFragmentTextures(_ t: [MTLTexture?], range: Range<Int>) { for (t, i) in zip(t, range) { setFragmentTexture(t, index: i) } }
  public func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int) { rvDraw(raw, UInt32(type.rawValue), UInt32(vertexStart), UInt32(vertexCount), 1, 0) }
  public func drawPrimitives(type: MTLPrimitiveType, vertexStart: Int, vertexCount: Int, instanceCount: Int, baseInstance: Int = 0) { rvDraw(raw, UInt32(type.rawValue), UInt32(vertexStart), UInt32(vertexCount), UInt32(instanceCount), UInt32(baseInstance)) }
  public func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: MTLBuffer, indexBufferOffset: Int) { rvDrawIndexed(raw, UInt32(type.rawValue), UInt32(indexCount), indexType == .uint32, indexBuffer.raw, indexBufferOffset, 1, 0, 0) }
  public func drawIndexedPrimitives(type: MTLPrimitiveType, indexCount: Int, indexType: MTLIndexType, indexBuffer: MTLBuffer, indexBufferOffset: Int, instanceCount: Int, baseVertex: Int = 0, baseInstance: Int = 0) {
    rvDrawIndexed(raw, UInt32(type.rawValue), UInt32(indexCount), indexType == .uint32, indexBuffer.raw, indexBufferOffset, UInt32(instanceCount), Int32(baseVertex), UInt32(baseInstance))
  }
}
public final class MTLComputeCommandEncoder: MTLCommandEncoder {
  override init(_ c: MTLCommandBuffer) { super.init(c); rvComputeBegin(raw) }
  public override func endEncoding() { rvComputeEnd(raw) }
  public func setComputePipelineState(_ p: MTLComputePipelineState) { rvComputePipeline(raw, p.raw) }
  public func setBuffer(_ b: MTLBuffer?, offset: Int, index: Int) { rvSetBuffer(raw, 2, b?.raw, offset, UInt32(index)) }
  public func setBytes(_ p: UnsafeRawPointer, length: Int, index: Int) { rvSetBytes(raw, 2, p, length, UInt32(index)) }
  public func setTexture(_ t: MTLTexture?, index: Int) { rvSetTexture(raw, 2, t?.raw, UInt32(index)) }
  public func dispatchThreadgroups(_ n: MTLSize, threadsPerThreadgroup t: MTLSize) { rvDispatch(raw, UInt32(n.width * t.width), UInt32(n.height * t.height), UInt32(n.depth * t.depth)) }
  public func dispatchThreads(_ n: MTLSize, threadsPerThreadgroup: MTLSize) { rvDispatch(raw, UInt32(n.width), UInt32(n.height), UInt32(n.depth)) }
}
public final class MTLBlitCommandEncoder: MTLCommandEncoder {
  public func generateMipmaps(for t: MTLTexture) { rvBlitMipmaps(raw, t.raw) }
  public func fill(buffer: MTLBuffer, range: Range<Int>, value: UInt8) { rvBlitFill(raw, buffer.raw, range.lowerBound, range.count, value) }
  public func copy(from a: MTLBuffer, sourceOffset: Int, to b: MTLBuffer, destinationOffset: Int, size: Int) { rvBlitBuffer(raw, a.raw, sourceOffset, b.raw, destinationOffset, size) }
  public func copy(from a: MTLTexture, to b: MTLTexture) { copy(from: a, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(), sourceSize: MTLSize(width: a.width, height: a.height, depth: a.depth), to: b, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin()) }
  public func copy(from a: MTLTexture, sourceSlice: Int, sourceLevel: Int, sourceOrigin o: MTLOrigin, sourceSize s: MTLSize, to b: MTLTexture, destinationSlice: Int, destinationLevel: Int, destinationOrigin q: MTLOrigin) {
    rvBlitTexture(raw, a.raw, UInt32(sourceSlice), UInt32(sourceLevel), [UInt32(o.x), UInt32(o.y), UInt32(o.z)], [UInt32(s.width), UInt32(s.height), UInt32(s.depth)], b.raw, UInt32(destinationSlice), UInt32(destinationLevel), [UInt32(q.x), UInt32(q.y), UInt32(q.z)])
  }
  public func synchronize(resource: MTLResource) {}
}

// MARK: The one device
public enum ReverieGPU {
  nonisolated(unsafe) private static var device: MTLDevice?
  nonisolated(unsafe) public private(set) static var failure: String?
  /// Call once at launch, before anything asks for a device.
  @discardableResult public static func start(shaders: Data, cache: String?, validate: Bool = false) -> Bool {
    if device != nil { return true }
    guard let raw = shaders.withUnsafeBytes({ rvDeviceCreate($0.baseAddress!, $0.count, cache, validate) }) else { failure = String(cString: rvDeviceError()); return false }
    device = MTLDevice(raw); return true
  }
  public static var shared: MTLDevice? { device }
  public static func saveCache() { if let device { rvDeviceSaveCache(device.raw) } }
}
public func MTLCreateSystemDefaultDevice() -> MTLDevice? { ReverieGPU.shared }

// One stereo source feeding the phone's speaker. The host's audio callback pulls from `render`.
@_exported import Foundation

public typealias OSStatus = Int32
public typealias AVAudioFrameCount = UInt32
public let noErr: OSStatus = 0, kAudio_ParamError: OSStatus = -50
public struct AudioBuffer { public var mNumberChannels: UInt32, mDataByteSize: UInt32, mData: UnsafeMutableRawPointer? }
public struct AudioBufferList { var left, right: UnsafeMutablePointer<Float>, frames: Int }
public struct UnsafeMutableAudioBufferListPointer { let list: AudioBufferList; public init(_ p: UnsafeMutablePointer<AudioBufferList>) { list = p.pointee }; public var count: Int { 2 }; public subscript(i: Int) -> AudioBuffer { AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(list.frames * 4), mData: UnsafeMutableRawPointer(i == 0 ? list.left : list.right)) } }
public struct AudioTimeStamp { public var mHostTime: UInt64 = 0 }
public class AVAudioNode {}
public final class AVAudioMixerNode: AVAudioNode { public var outputVolume: Float = 1 }
public final class AVAudioFormat: @unchecked Sendable { public let sampleRate: Double, channelCount: UInt32; public init?(standardFormatWithSampleRate r: Double, channels: UInt32) { (sampleRate, channelCount) = (r, channels) } }
public typealias AVAudioSourceNodeRenderBlock = (UnsafeMutablePointer<Bool>, UnsafePointer<AudioTimeStamp>, AVAudioFrameCount, UnsafeMutablePointer<AudioBufferList>) -> OSStatus
public final class AVAudioSourceNode: AVAudioNode { let block: AVAudioSourceNodeRenderBlock; public init(format: AVAudioFormat, renderBlock: @escaping AVAudioSourceNodeRenderBlock) { block = renderBlock } }
public enum ReverieSound {
  /// The host opens or closes the speaker.
  nonisolated(unsafe) public static var start: (() -> Bool)?, stop: (() -> Void)?
  private static let gate = NSLock(); nonisolated(unsafe) private static var source: AVAudioSourceNode?
  static func play(_ s: AVAudioSourceNode?) -> Bool { gate.withLock { source = s }; if s == nil { stop?(); return true }; return start?() ?? true }
  /// Two separate channels of floats at 48 kHz. Silent when nothing plays.
  public static func render(_ l: UnsafeMutablePointer<Float>, _ r: UnsafeMutablePointer<Float>, _ n: Int) {
    gate.lock(); defer { gate.unlock() }; var quiet = false, time = AudioTimeStamp(), list = AudioBufferList(left: l, right: r, frames: n)
    if let source, source.block(&quiet, &time, UInt32(n), &list) == noErr { return }; l.update(repeating: 0, count: n); r.update(repeating: 0, count: n)
  }
}
public final class AVAudioEngine {
  public enum Failure: Error { case unavailable }
  private var source: AVAudioSourceNode?; public let mainMixerNode = AVAudioMixerNode(); public private(set) var isRunning = false; public init() {}
  public func attach(_ n: AVAudioNode) { if let s = n as? AVAudioSourceNode { source = s } }; public func connect(_ a: AVAudioNode, to: AVAudioNode, format: AVAudioFormat?) {}; public func prepare() {}
  public func start() throws { if !ReverieSound.play(source) { throw Failure.unavailable }; isRunning = true }
  public func stop() { isRunning = false; _ = ReverieSound.play(nil) }; public func pause() { stop() }
}

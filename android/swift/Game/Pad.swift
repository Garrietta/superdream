// A game controller, in the handheld's own bits. The host reports what is held.
public enum ReveriePad {
  nonisolated(unsafe) public static var held: Int32 = 0, stick = SIMD2<Float>.zero
  nonisolated(unsafe) private static var last: Int32 = 0, pushed = false
  static func merge(_ pad: inout Pad) {
    pad.keys = pad.keys & ~last | held; pad.taps |= held & ~last; last = held
    let on = (stick * stick).sum() > 0.04; if on { pad.stick = stick } else if pushed { pad.stick = .zero }; pushed = on
  }
}

@_exported import CoreGraphics

@frozen public struct CATransform3D: Equatable, Sendable {
  public var m11, m12, m13, m14, m21, m22, m23, m24, m31, m32, m33, m34, m41, m42, m43, m44: CGFloat
  public init() { self = CATransform3DIdentity }
  public init(m11: CGFloat, m12: CGFloat, m13: CGFloat, m14: CGFloat, m21: CGFloat, m22: CGFloat, m23: CGFloat, m24: CGFloat, m31: CGFloat, m32: CGFloat, m33: CGFloat, m34: CGFloat, m41: CGFloat, m42: CGFloat, m43: CGFloat, m44: CGFloat) {
    (self.m11, self.m12, self.m13, self.m14, self.m21, self.m22, self.m23, self.m24) = (m11, m12, m13, m14, m21, m22, m23, m24); (self.m31, self.m32, self.m33, self.m34, self.m41, self.m42, self.m43, self.m44) = (m31, m32, m33, m34, m41, m42, m43, m44)
  }
  package var rows: [[CGFloat]] { [[m11, m12, m13, m14], [m21, m22, m23, m24], [m31, m32, m33, m34], [m41, m42, m43, m44]] }
  package init(rows r: [[CGFloat]]) { self.init(m11: r[0][0], m12: r[0][1], m13: r[0][2], m14: r[0][3], m21: r[1][0], m22: r[1][1], m23: r[1][2], m24: r[1][3], m31: r[2][0], m32: r[2][1], m33: r[2][2], m34: r[2][3], m41: r[3][0], m42: r[3][1], m43: r[3][2], m44: r[3][3]) }
}
public let CATransform3DIdentity = CATransform3D(m11: 1, m12: 0, m13: 0, m14: 0, m21: 0, m22: 1, m23: 0, m24: 0, m31: 0, m32: 0, m33: 1, m34: 0, m41: 0, m42: 0, m43: 0, m44: 1)
public func CATransform3DConcat(_ a: CATransform3D, _ b: CATransform3D) -> CATransform3D { let p = a.rows, q = b.rows; var r = p; for i in 0..<4 { for j in 0..<4 { var n: CGFloat = 0; for k in 0..<4 { n += p[i][k] * q[k][j] }; r[i][j] = n } }; return CATransform3D(rows: r) }
public func CATransform3DMakeTranslation(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D { var t = CATransform3DIdentity; (t.m41, t.m42, t.m43) = (x, y, z); return t }
public func CATransform3DMakeScale(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D { var t = CATransform3DIdentity; (t.m11, t.m22, t.m33) = (x, y, z); return t }
public func CATransform3DMakeRotation(_ a: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D {
  let l = (x * x + y * y + z * z).squareRoot(); if l == 0 { return CATransform3DIdentity }; let (x, y, z) = (x / l, y / l, z / l), s = sin(a), c = cos(a), k = 1 - c; var t = CATransform3DIdentity
  let xy = x * y * k, xz = x * z * k, yz = y * z * k, xs = x * s, ys = y * s, zs = z * s
  t.m11 = c + x * x * k; t.m12 = xy + zs; t.m13 = xz - ys; t.m21 = xy - zs; t.m22 = c + y * y * k; t.m23 = yz + xs; t.m31 = xz + ys; t.m32 = yz - xs; t.m33 = c + z * z * k; return t
}
public func CATransform3DTranslate(_ t: CATransform3D, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D { CATransform3DConcat(CATransform3DMakeTranslation(x, y, z), t) }
public func CATransform3DScale(_ t: CATransform3D, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D { CATransform3DConcat(CATransform3DMakeScale(x, y, z), t) }
public func CATransform3DRotate(_ t: CATransform3D, _ a: CGFloat, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CATransform3D { CATransform3DConcat(CATransform3DMakeRotation(a, x, y, z), t) }
public func CATransform3DMakeAffineTransform(_ m: CGAffineTransform) -> CATransform3D { var t = CATransform3DIdentity; (t.m11, t.m12, t.m21, t.m22, t.m41, t.m42) = (m.a, m.b, m.c, m.d, m.tx, m.ty); return t }
public func CATransform3DGetAffineTransform(_ t: CATransform3D) -> CGAffineTransform { CGAffineTransform(a: t.m11, b: t.m12, c: t.m21, d: t.m22, tx: t.m41, ty: t.m42) }
public func CATransform3DIsIdentity(_ t: CATransform3D) -> Bool { t == CATransform3DIdentity }

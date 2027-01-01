#!/usr/bin/env python3
"""Writes simd/Vectors.swift: one plain overload per size, so the optimizer sees ordinary SIMD arithmetic."""
import os
out = ["// Written by generate_simd.py. The names and meanings follow Apple's simd module.", "#if canImport(Android)", "@_exported import Android", "#elseif canImport(Glibc)", "@_exported import Glibc", "#endif", ""]
I = "@inlinable @inline(__always) public func "
for T in ("Float", "Double"):
    t = T.lower()
    out += [f"{I}sign(_ x: {T}) -> {T} {{ x > 0 ? 1 : x < 0 ? -1 : 0 }}", f"{I}fract(_ x: {T}) -> {T} {{ Swift.min(x - x.rounded(.down), {'0.99999994' if T == 'Float' else '0.9999999999999999'}) }}",
            f"{I}simd_fract(_ x: {T}) -> {T} {{ fract(x) }}", f"{I}rsqrt(_ x: {T}) -> {T} {{ 1 / x.squareRoot() }}", f"{I}recip(_ x: {T}) -> {T} {{ 1 / x }}",
            f"{I}step(_ x: {T}, edge: {T}) -> {T} {{ x < edge ? 0 : 1 }}", f"{I}simd_step(_ edge: {T}, _ x: {T}) -> {T} {{ x < edge ? 0 : 1 }}",
            f"{I}mix(_ x: {T}, _ y: {T}, t: {T}) -> {T} {{ x + t * (y - x) }}", f"{I}simd_mix(_ x: {T}, _ y: {T}, _ t: {T}) -> {T} {{ x + t * (y - x) }}",
            f"{I}clamp(_ x: {T}, min lo: {T}, max hi: {T}) -> {T} {{ Swift.min(Swift.max(x, lo), hi) }}", f"{I}simd_clamp(_ x: {T}, _ lo: {T}, _ hi: {T}) -> {T} {{ Swift.min(Swift.max(x, lo), hi) }}",
            f"{I}simd_min(_ x: {T}, _ y: {T}) -> {T} {{ Swift.min(x, y) }}", f"{I}simd_max(_ x: {T}, _ y: {T}) -> {T} {{ Swift.max(x, y) }}", f"{I}simd_abs(_ x: {T}) -> {T} {{ Swift.abs(x) }}",
            f"{I}smoothstep(_ x: {T}, edge0: {T}, edge1: {T}) -> {T} {{ let u = Swift.min(Swift.max((x - edge0) / (edge1 - edge0), 0), 1); return u * u * (3 - 2 * u) }}",
            f"{I}simd_smoothstep(_ edge0: {T}, _ edge1: {T}, _ x: {T}) -> {T} {{ smoothstep(x, edge0: edge0, edge1: edge1) }}"]
    for n in (2, 3, 4):
        V = f"SIMD{n}<{T}>"; c = "xyzw"[:n]
        out.append(f"public typealias simd_{t}{n} = {V}")
        each = lambda f: f"{V}(" + ", ".join(f("x." + k) for k in c) + ")"
        plus = lambda f: " + ".join(f(k) for k in c)
        out += [f"{I}dot(_ x: {V}, _ y: {V}) -> {T} {{ let p = x * y; return {plus(lambda k: 'p.' + k)} }}", f"{I}simd_dot(_ x: {V}, _ y: {V}) -> {T} {{ dot(x, y) }}",
                f"{I}length_squared(_ x: {V}) -> {T} {{ dot(x, x) }}", f"{I}simd_length_squared(_ x: {V}) -> {T} {{ dot(x, x) }}", f"{I}length(_ x: {V}) -> {T} {{ dot(x, x).squareRoot() }}", f"{I}simd_length(_ x: {V}) -> {T} {{ dot(x, x).squareRoot() }}",
                f"{I}distance(_ x: {V}, _ y: {V}) -> {T} {{ length(x - y) }}", f"{I}simd_distance(_ x: {V}, _ y: {V}) -> {T} {{ length(x - y) }}", f"{I}distance_squared(_ x: {V}, _ y: {V}) -> {T} {{ length_squared(x - y) }}", f"{I}simd_distance_squared(_ x: {V}, _ y: {V}) -> {T} {{ length_squared(x - y) }}",
                f"{I}normalize(_ x: {V}) -> {V} {{ x * (1 / dot(x, x).squareRoot()) }}", f"{I}simd_normalize(_ x: {V}) -> {V} {{ normalize(x) }}",
                f"{I}abs(_ x: {V}) -> {V} {{ x.replacing(with: -x, where: x .< 0) }}", f"{I}simd_abs(_ x: {V}) -> {V} {{ abs(x) }}",
                f"{I}min(_ x: {V}, _ y: {V}) -> {V} {{ x.replacing(with: y, where: y .< x) }}", f"{I}min(_ x: {V}, _ y: {T}) -> {V} {{ min(x, {V}(repeating: y)) }}", f"{I}max(_ x: {V}, _ y: {V}) -> {V} {{ x.replacing(with: y, where: y .> x) }}", f"{I}max(_ x: {V}, _ y: {T}) -> {V} {{ max(x, {V}(repeating: y)) }}",
                f"{I}simd_min(_ x: {V}, _ y: {V}) -> {V} {{ min(x, y) }}", f"{I}simd_max(_ x: {V}, _ y: {V}) -> {V} {{ max(x, y) }}",
                f"{I}clamp(_ x: {V}, min lo: {V}, max hi: {V}) -> {V} {{ min(max(x, lo), hi) }}", f"{I}clamp(_ x: {V}, min lo: {T}, max hi: {T}) -> {V} {{ min(max(x, lo), hi) }}", f"{I}simd_clamp(_ x: {V}, _ lo: {V}, _ hi: {V}) -> {V} {{ min(max(x, lo), hi) }}",
                f"{I}mix(_ x: {V}, _ y: {V}, t: {V}) -> {V} {{ x + t * (y - x) }}", f"{I}mix(_ x: {V}, _ y: {V}, t: {T}) -> {V} {{ x + t * (y - x) }}", f"{I}simd_mix(_ x: {V}, _ y: {V}, _ t: {V}) -> {V} {{ x + t * (y - x) }}",
                f"{I}step(_ x: {V}, edge: {V}) -> {V} {{ {V}(repeating: 1).replacing(with: 0, where: x .< edge) }}", f"{I}simd_step(_ edge: {V}, _ x: {V}) -> {V} {{ step(x, edge: edge) }}",
                f"{I}smoothstep(_ x: {V}, edge0: {V}, edge1: {V}) -> {V} {{ let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }}", f"{I}simd_smoothstep(_ edge0: {V}, _ edge1: {V}, _ x: {V}) -> {V} {{ smoothstep(x, edge0: edge0, edge1: edge1) }}",
                f"{I}fract(_ x: {V}) -> {V} {{ min(x - x.rounded(.down), {'0.99999994' if T == 'Float' else '0.9999999999999999'}) }}", f"{I}simd_fract(_ x: {V}) -> {V} {{ fract(x) }}",
                f"{I}sign(_ x: {V}) -> {V} {{ {V}.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }}",
                f"{I}floor(_ x: {V}) -> {V} {{ x.rounded(.down) }}", f"{I}ceil(_ x: {V}) -> {V} {{ x.rounded(.up) }}", f"{I}trunc(_ x: {V}) -> {V} {{ x.rounded(.towardZero) }}", f"{I}round(_ x: {V}) -> {V} {{ x.rounded(.toNearestOrAwayFromZero) }}",
                f"{I}sqrt(_ x: {V}) -> {V} {{ x.squareRoot() }}", f"{I}rsqrt(_ x: {V}) -> {V} {{ 1 / x.squareRoot() }}", f"{I}recip(_ x: {V}) -> {V} {{ 1 / x }}",
                f"{I}project(_ x: {V}, _ y: {V}) -> {V} {{ (dot(x, y) / dot(y, y)) * y }}", f"{I}simd_project(_ x: {V}, _ y: {V}) -> {V} {{ project(x, y) }}", f"{I}reflect(_ x: {V}, n: {V}) -> {V} {{ x - 2 * dot(x, n) * n }}", f"{I}simd_reflect(_ x: {V}, _ n: {V}) -> {V} {{ reflect(x, n: n) }}",
                f"{I}reduce_add(_ x: {V}) -> {T} {{ {plus(lambda k: 'x.' + k)} }}", f"{I}simd_reduce_add(_ x: {V}) -> {T} {{ reduce_add(x) }}", f"{I}reduce_min(_ x: {V}) -> {T} {{ x.min() }}", f"{I}reduce_max(_ x: {V}) -> {T} {{ x.max() }}", f"{I}simd_reduce_min(_ x: {V}) -> {T} {{ x.min() }}", f"{I}simd_reduce_max(_ x: {V}) -> {T} {{ x.max() }}"]
        for f in ("sin", "cos", "tan", "exp", "exp2", "log", "log2", "atan", "asin", "acos", "tanh"): out.append(f"{I}{f}(_ x: {V}) -> {V} {{ {each(lambda k: f'{f}({k})')} }}")
        out.append(f"{I}pow(_ x: {V}, _ y: {V}) -> {V} {{ {V}(" + ", ".join(f"pow(x.{k}, y.{k})" for k in c) + ") }")
        if n == 3: out += [f"{I}cross(_ x: {V}, _ y: {V}) -> {V} {{ {V}(x.y * y.z - x.z * y.y, x.z * y.x - x.x * y.z, x.x * y.y - x.y * y.x) }}", f"{I}simd_cross(_ x: {V}, _ y: {V}) -> {V} {{ cross(x, y) }}"]
        if n == 2: out += [f"{I}cross(_ x: {V}, _ y: {V}) -> SIMD3<{T}> {{ SIMD3<{T}>(0, 0, x.x * y.y - x.y * y.x) }}", f"{I}simd_cross(_ x: {V}, _ y: {V}) -> SIMD3<{T}> {{ cross(x, y) }}"]
for T, t in (("Int32", "int"), ("UInt32", "uint"), ("Int16", "short"), ("UInt16", "ushort"), ("UInt8", "uchar"), ("Int8", "char")):
    for n in (2, 3, 4):
        V = f"SIMD{n}<{T}>"; out.append(f"public typealias simd_{t}{n} = {V}")
        if t in ("int", "uint"): out += [f"{I}min(_ x: {V}, _ y: {V}) -> {V} {{ x.replacing(with: y, where: y .< x) }}", f"{I}max(_ x: {V}, _ y: {V}) -> {V} {{ x.replacing(with: y, where: y .> x) }}", f"{I}clamp(_ x: {V}, min lo: {V}, max hi: {V}) -> {V} {{ min(max(x, lo), hi) }}", f"{I}simd_min(_ x: {V}, _ y: {V}) -> {V} {{ min(x, y) }}", f"{I}simd_max(_ x: {V}, _ y: {V}) -> {V} {{ max(x, y) }}", f"{I}simd_reduce_min(_ x: {V}) -> {T} {{ x.min() }}", f"{I}simd_reduce_max(_ x: {V}) -> {T} {{ x.max() }}"]
for T, t in (("Float", "float"), ("Double", "double")):
    for n in (2, 3, 4):
        M = f"simd_{t}{n}x{n}"; V = f"SIMD{n}<{T}>"; c = "xyzw"[:n]; cols = ", ".join([V] * n)
        unit = lambda i: f"{V}(" + ", ".join("1" if i == k else "0" for k in range(n)) + ")"
        cc = [f"columns.{i}" for i in range(n)]
        out += [f"@frozen public struct {M}: Equatable, Sendable, CustomDebugStringConvertible {{", f"  public var columns: ({cols})",
                f"  @inlinable @inline(__always) public init() {{ columns = (" + ", ".join([".zero"] * n) + ") }",
                f"  @inlinable @inline(__always) public init(columns: ({cols})) {{ self.columns = columns }}",
                f"  @inlinable @inline(__always) public init(" + ", ".join(f"_ c{i}: {V}" for i in range(n)) + ") { columns = (" + ", ".join(f"c{i}" for i in range(n)) + ") }",
                f"  @inlinable public init(_ c: [{V}]) {{ precondition(c.count == {n}); columns = (" + ", ".join(f"c[{i}]" for i in range(n)) + ") }",
                f"  @inlinable public init(rows r: [{V}]) {{ precondition(r.count == {n}); columns = (" + ", ".join(f"{V}(" + ", ".join(f"r[{k}].{a}" for k in range(n)) + ")" for a in c) + ") }",
                f"  @inlinable @inline(__always) public init(_ s: {T}) {{ self.init(diagonal: {V}(repeating: s)) }}",
                f"  @inlinable @inline(__always) public init(diagonal d: {V}) {{ columns = (" + ", ".join(f"{V}(" + ", ".join(f"d.{a}" if i == k else "0" for k in range(n)) + ")" for i, a in enumerate(c)) + ") }",
                f"  @inlinable public subscript(column: Int) -> {V} {{", "    @inline(__always) get { switch column { " + "; ".join(f"case {i}: return columns.{i}" for i in range(n - 1)) + f"; default: return columns.{n - 1} }} }}",
                "    @inline(__always) set { switch column { " + "; ".join(f"case {i}: columns.{i} = newValue" for i in range(n - 1)) + f"; default: columns.{n - 1} = newValue }} }}", "  }",
                f"  @inlinable public subscript(column: Int, row: Int) -> {T} {{ get {{ self[column][row] }} set {{ self[column][row] = newValue }} }}",
                f"  @inlinable @inline(__always) public var transpose: {M} {{ {M}(" + ", ".join(f"{V}(" + ", ".join(f"{k}.{a}" for k in cc) + ")" for a in c) + ") }",
                f"  @inlinable public static func == (a: {M}, b: {M}) -> Bool {{ " + " && ".join(f"a.{k} == b.{k}" for k in cc) + " }",
                f"  @inlinable @inline(__always) public static func + (a: {M}, b: {M}) -> {M} {{ {M}(" + ", ".join(f"a.{k} + b.{k}" for k in cc) + ") }",
                f"  @inlinable @inline(__always) public static func - (a: {M}, b: {M}) -> {M} {{ {M}(" + ", ".join(f"a.{k} - b.{k}" for k in cc) + ") }",
                f"  @inlinable @inline(__always) public static prefix func - (a: {M}) -> {M} {{ {M}(" + ", ".join(f"-a.{k}" for k in cc) + ") }",
                f"  @inlinable @inline(__always) public static func * (a: {M}, b: {T}) -> {M} {{ {M}(" + ", ".join(f"a.{k} * b" for k in cc) + ") }", f"  @inlinable @inline(__always) public static func * (a: {T}, b: {M}) -> {M} {{ b * a }}",
                f"  @inlinable @inline(__always) public static func * (a: {M}, v: {V}) -> {V} {{ " + " + ".join(f"a.{k} * v.{x}" for k, x in zip(cc, c)) + " }",
                f"  @inlinable @inline(__always) public static func * (v: {V}, a: {M}) -> {V} {{ {V}(" + ", ".join(f"dot(v, a.{k})" for k in cc) + ") }",
                f"  @inlinable @inline(__always) public static func * (a: {M}, b: {M}) -> {M} {{ {M}(" + ", ".join(f"a * b.{k}" for k in cc) + ") }",
                f"  @inlinable @inline(__always) public static func *= (a: inout {M}, b: {M}) {{ a = a * b }}", f"  @inlinable @inline(__always) public static func *= (a: inout {M}, b: {T}) {{ a = a * b }}", f"  @inlinable @inline(__always) public static func += (a: inout {M}, b: {M}) {{ a = a + b }}", f"  @inlinable @inline(__always) public static func -= (a: inout {M}, b: {M}) {{ a = a - b }}",
                f'  public var debugDescription: String {{ "{M}(' + ", ".join(f"\\({k})" for k in cc) + ')" }']
        if n == 2: out += [f"  @inlinable public var determinant: {T} {{ columns.0.x * columns.1.y - columns.0.y * columns.1.x }}", f"  @inlinable public var inverse: {M} {{ let k = 1 / determinant; return {M}({V}(columns.1.y, -columns.0.y) * k, {V}(-columns.1.x, columns.0.x) * k) }}"]
        if n == 3: out += [f"  @inlinable public var determinant: {T} {{ dot(columns.0, cross(columns.1, columns.2)) }}", f"  @inlinable public var inverse: {M} {{", "    let a = cross(columns.1, columns.2), b = cross(columns.2, columns.0), c = cross(columns.0, columns.1), k = 1 / dot(columns.0, a)", f"    return {M}(a * k, b * k, c * k).transpose", "  }"]
        if n == 4: out += [f"  @inlinable public var determinant: {T} {{ adjugate.1 }}", f"  @inlinable public var inverse: {M} {{ let (m, d) = adjugate; return m * (1 / d) }}", f"  @usableFromInline var adjugate: ({M}, {T}) {{",
                "    let (a, b, c, d) = columns",
                "    let s0 = a.x * b.y - a.y * b.x, s1 = a.x * b.z - a.z * b.x, s2 = a.x * b.w - a.w * b.x, s3 = a.y * b.z - a.z * b.y, s4 = a.y * b.w - a.w * b.y, s5 = a.z * b.w - a.w * b.z",
                "    let c5 = c.z * d.w - c.w * d.z, c4 = c.y * d.w - c.w * d.y, c3 = c.y * d.z - c.z * d.y, c2 = c.x * d.w - c.w * d.x, c1 = c.x * d.z - c.z * d.x, c0 = c.x * d.y - c.y * d.x",
                f"    let det: {T} = s0 * c5 - s1 * c4 + s2 * c3 + s3 * c2 - s4 * c1 + s5 * c0",
                f"    let m0 = {V}(b.y * c5 - b.z * c4 + b.w * c3, -a.y * c5 + a.z * c4 - a.w * c3, d.y * s5 - d.z * s4 + d.w * s3, -c.y * s5 + c.z * s4 - c.w * s3)",
                f"    let m1 = {V}(-b.x * c5 + b.z * c2 - b.w * c1, a.x * c5 - a.z * c2 + a.w * c1, -d.x * s5 + d.z * s2 - d.w * s1, c.x * s5 - c.z * s2 + c.w * s1)",
                f"    let m2 = {V}(b.x * c4 - b.y * c2 + b.w * c0, -a.x * c4 + a.y * c2 - a.w * c0, d.x * s4 - d.y * s2 + d.w * s0, -c.x * s4 + c.y * s2 - c.w * s0)",
                f"    let m3 = {V}(-b.x * c3 + b.y * c1 - b.z * c0, a.x * c3 - a.y * c1 + a.z * c0, -d.x * s3 + d.y * s1 - d.z * s0, c.x * s3 - c.y * s1 + c.z * s0)",
                f"    return ({M}(m0, m1, m2, m3), det)", "  }"]
        out += ["}", f"public typealias {t}{n}x{n} = {M}", f"public typealias matrix_{t}{n}x{n} = {M}", f"public let matrix_identity_{t}{n}x{n} = {M}(1)",
                f"{I}simd_mul(_ a: {M}, _ b: {M}) -> {M} {{ a * b }}", f"{I}simd_mul(_ a: {M}, _ b: {V}) -> {V} {{ a * b }}", f"{I}simd_inverse(_ a: {M}) -> {M} {{ a.inverse }}", f"{I}simd_transpose(_ a: {M}) -> {M} {{ a.transpose }}", f"{I}simd_determinant(_ a: {M}) -> {T} {{ a.determinant }}"]
    V3, V4, Q, M3, M4 = f"SIMD3<{T}>", f"SIMD4<{T}>", f"simd_quat{t[0]}", f"simd_{t}3x3", f"simd_{t}4x4"
    out.append(f"""@frozen public struct {Q}: Equatable, Sendable {{
  public var vector: {V4}
  @inlinable @inline(__always) public init() {{ vector = .zero }}
  @inlinable @inline(__always) public init(vector: {V4}) {{ self.vector = vector }}
  @inlinable @inline(__always) public init(ix: {T}, iy: {T}, iz: {T}, r: {T}) {{ vector = {V4}(ix, iy, iz, r) }}
  @inlinable @inline(__always) public init(real: {T}, imag: {V3}) {{ vector = {V4}(imag.x, imag.y, imag.z, real) }}
  @inlinable @inline(__always) public init(angle: {T}, axis: {V3}) {{ let h = angle * 0.5, s = sin(h); vector = {V4}(axis.x * s, axis.y * s, axis.z * s, cos(h)) }}
  /// The shortest turn between two unit vectors.
  @inlinable public init(from: {V3}, to: {V3}) {{
    let d = dot(from, to)
    if d >= 0 {{ let h = normalize(from + to); self.init(real: dot(from, h), imag: cross(from, h)); return }}
    // Two steps keep precision past a right angle. Opposite vectors need any perpendicular axis.
    let sum = from + to
    if dot(sum, sum) < 1e-12 {{
      let a = abs(from), e: {V3} = a.x <= a.y && a.x <= a.z ? {V3}(1, 0, 0) : a.y <= a.z ? {V3}(0, 1, 0) : {V3}(0, 0, 1)
      self.init(real: 0, imag: normalize(cross(from, e))); return
    }}
    let h = normalize(sum), m = normalize(from + h), n = normalize(h + to)
    self = {Q}(real: dot(h, n), imag: cross(h, n)) * {Q}(real: dot(from, m), imag: cross(from, m))
  }}
  @inlinable public init(_ m: {M3}) {{
    let (a, b, c) = m.columns, trace = a.x + b.y + c.z
    if trace >= 0 {{ let r = 2 * (1 + trace).squareRoot(), k = 1 / r; self.init(ix: k * (b.z - c.y), iy: k * (c.x - a.z), iz: k * (a.y - b.x), r: r / 4) }}
    else if a.x >= b.y && a.x >= c.z {{ let r = 2 * (1 - b.y - c.z + a.x).squareRoot(), k = 1 / r; self.init(ix: r / 4, iy: k * (b.x + a.y), iz: k * (c.x + a.z), r: k * (b.z - c.y)) }}
    else if b.y >= c.z {{ let r = 2 * (1 - a.x - c.z + b.y).squareRoot(), k = 1 / r; self.init(ix: k * (b.x + a.y), iy: r / 4, iz: k * (c.y + b.z), r: k * (c.x - a.z)) }}
    else {{ let r = 2 * (1 - a.x - b.y + c.z).squareRoot(), k = 1 / r; self.init(ix: k * (c.x + a.z), iy: k * (c.y + b.z), iz: r / 4, r: k * (a.y - b.x)) }}
  }}
  @inlinable public init(_ m: {M4}) {{ self.init({M3}({V3}(m.columns.0.x, m.columns.0.y, m.columns.0.z), {V3}(m.columns.1.x, m.columns.1.y, m.columns.1.z), {V3}(m.columns.2.x, m.columns.2.y, m.columns.2.z))) }}
  @inlinable @inline(__always) public var real: {T} {{ get {{ vector.w }} set {{ vector.w = newValue }} }}
  @inlinable @inline(__always) public var imag: {V3} {{ get {{ {V3}(vector.x, vector.y, vector.z) }} set {{ vector = {V4}(newValue.x, newValue.y, newValue.z, vector.w) }} }}
  @inlinable public var angle: {T} {{ 2 * atan2(simd_length(imag), vector.w) }}
  @inlinable public var axis: {V3} {{ normalize(imag) }}
  @inlinable @inline(__always) public var conjugate: {Q} {{ {Q}(vector: vector * {V4}(-1, -1, -1, 1)) }}
  @inlinable public var inverse: {Q} {{ {Q}(vector: conjugate.vector * (1 / dot(vector, vector))) }}
  @inlinable public var length: {T} {{ simd_length(vector) }}
  @inlinable public var normalized: {Q} {{ let d = dot(vector, vector); return d == 0 ? {Q}(ix: 0, iy: 0, iz: 0, r: 1) : {Q}(vector: vector * (1 / d.squareRoot())) }}
  @inlinable @inline(__always) public func act(_ v: {V3}) -> {V3} {{ let i = imag, t = 2 * cross(i, v); return v + vector.w * t + cross(i, t) }}
  @inlinable @inline(__always) public static func * (p: {Q}, q: {Q}) -> {Q} {{
    let a = p.vector, b = q.vector
    return {Q}(ix: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, iy: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, iz: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, r: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z)
  }}
  @inlinable @inline(__always) public static func *= (p: inout {Q}, q: {Q}) {{ p = p * q }}
  @inlinable @inline(__always) public static func * (p: {Q}, k: {T}) -> {Q} {{ {Q}(vector: p.vector * k) }}
  @inlinable @inline(__always) public static func * (k: {T}, p: {Q}) -> {Q} {{ {Q}(vector: p.vector * k) }}
  @inlinable @inline(__always) public static func / (p: {Q}, k: {T}) -> {Q} {{ {Q}(vector: p.vector / k) }}
  @inlinable @inline(__always) public static func / (p: {Q}, q: {Q}) -> {Q} {{ p * q.inverse }}
  @inlinable @inline(__always) public static func + (p: {Q}, q: {Q}) -> {Q} {{ {Q}(vector: p.vector + q.vector) }}
  @inlinable @inline(__always) public static func - (p: {Q}, q: {Q}) -> {Q} {{ {Q}(vector: p.vector - q.vector) }}
  @inlinable @inline(__always) public static prefix func - (p: {Q}) -> {Q} {{ {Q}(vector: -p.vector) }}
}}
{I}simd_act(_ q: {Q}, _ v: {V3}) -> {V3} {{ q.act(v) }}
{I}simd_mul(_ p: {Q}, _ q: {Q}) -> {Q} {{ p * q }}
{I}simd_dot(_ p: {Q}, _ q: {Q}) -> {T} {{ dot(p.vector, q.vector) }}
{I}dot(_ p: {Q}, _ q: {Q}) -> {T} {{ dot(p.vector, q.vector) }}
{I}simd_normalize(_ q: {Q}) -> {Q} {{ q.normalized }}
{I}simd_negate(_ q: {Q}) -> {Q} {{ -q }}
{I}simd_inverse(_ q: {Q}) -> {Q} {{ q.inverse }}
{I}simd_conjugate(_ q: {Q}) -> {Q} {{ q.conjugate }}
{I}simd_length(_ q: {Q}) -> {T} {{ q.length }}
@inlinable func sinc(_ x: {T}) -> {T} {{ x == 0 ? 1 : sin(x) / x }}
/// Along the shorter arc, normalized, like Apple's.
@inlinable public func simd_slerp(_ a: {Q}, _ b: {Q}, _ t: {T}) -> {Q} {{ dot(a, b) >= 0 ? slerpInternal(a, b, t) : slerpInternal(a, -b, t) }}
@inlinable public func simd_slerp_longest(_ a: {Q}, _ b: {Q}, _ t: {T}) -> {Q} {{ dot(a, b) >= 0 ? slerpInternal(a, -b, t) : slerpInternal(a, b, t) }}
@inlinable func slerpInternal(_ a: {Q}, _ b: {Q}, _ t: {T}) -> {Q} {{
  let s = 1 - t, angle = 2 * atan2(simd_length(a.vector - b.vector), simd_length(a.vector + b.vector)), r = 1 / sinc(angle)
  return {Q}(vector: sinc(s * angle) * r * s * a.vector + sinc(t * angle) * r * t * b.vector).normalized
}}
extension {M3} {{
  @inlinable public init(_ q: {Q}) {{
    let v = q.vector
    self.init({V3}(1 - 2 * (v.y * v.y + v.z * v.z), 2 * (v.x * v.y + v.z * v.w), 2 * (v.x * v.z - v.y * v.w)),
              {V3}(2 * (v.x * v.y - v.z * v.w), 1 - 2 * (v.z * v.z + v.x * v.x), 2 * (v.y * v.z + v.x * v.w)),
              {V3}(2 * (v.z * v.x + v.y * v.w), 2 * (v.y * v.z - v.x * v.w), 1 - 2 * (v.y * v.y + v.x * v.x)))
  }}
}}
extension {M4} {{
  @inlinable public init(_ q: {Q}) {{ let m = {M3}(q); self.init({V4}(m.columns.0, 0), {V4}(m.columns.1, 0), {V4}(m.columns.2, 0), {V4}(0, 0, 0, 1)) }}
}}""")
for n in (2, 3, 4):
    for S in ("Int32", "Int64"): out += [f"{I}all(_ x: SIMD{n}<{S}>) -> Bool {{ " + " && ".join(f"x.{k} < 0" for k in "xyzw"[:n]) + " }", f"{I}any(_ x: SIMD{n}<{S}>) -> Bool {{ " + " || ".join(f"x.{k} < 0" for k in "xyzw"[:n]) + " }"]
open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "simd/Vectors.swift"), "w").write("\n".join(out) + "\n")

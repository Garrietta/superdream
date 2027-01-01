// Written by generate_simd.py. The names and meanings follow Apple's simd module.
#if canImport(Android)
@_exported import Android
#elseif canImport(Glibc)
@_exported import Glibc
#endif

@inlinable @inline(__always) public func sign(_ x: Float) -> Float { x > 0 ? 1 : x < 0 ? -1 : 0 }
@inlinable @inline(__always) public func fract(_ x: Float) -> Float { Swift.min(x - x.rounded(.down), 0.99999994) }
@inlinable @inline(__always) public func simd_fract(_ x: Float) -> Float { fract(x) }
@inlinable @inline(__always) public func rsqrt(_ x: Float) -> Float { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: Float) -> Float { 1 / x }
@inlinable @inline(__always) public func step(_ x: Float, edge: Float) -> Float { x < edge ? 0 : 1 }
@inlinable @inline(__always) public func simd_step(_ edge: Float, _ x: Float) -> Float { x < edge ? 0 : 1 }
@inlinable @inline(__always) public func mix(_ x: Float, _ y: Float, t: Float) -> Float { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: Float, _ y: Float, _ t: Float) -> Float { x + t * (y - x) }
@inlinable @inline(__always) public func clamp(_ x: Float, min lo: Float, max hi: Float) -> Float { Swift.min(Swift.max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: Float, _ lo: Float, _ hi: Float) -> Float { Swift.min(Swift.max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: Float, _ y: Float) -> Float { Swift.min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: Float, _ y: Float) -> Float { Swift.max(x, y) }
@inlinable @inline(__always) public func simd_abs(_ x: Float) -> Float { Swift.abs(x) }
@inlinable @inline(__always) public func smoothstep(_ x: Float, edge0: Float, edge1: Float) -> Float { let u = Swift.min(Swift.max((x - edge0) / (edge1 - edge0), 0), 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float { smoothstep(x, edge0: edge0, edge1: edge1) }
public typealias simd_float2 = SIMD2<Float>
@inlinable @inline(__always) public func dot(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { let p = x * y; return p.x + p.y }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD2<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD2<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD2<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD2<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD2<Float>) -> SIMD2<Float> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD2<Float>) -> SIMD2<Float> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD2<Float>) -> SIMD2<Float> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD2<Float>) -> SIMD2<Float> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD2<Float>, _ y: Float) -> SIMD2<Float> { min(x, SIMD2<Float>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD2<Float>, _ y: Float) -> SIMD2<Float> { max(x, SIMD2<Float>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<Float>, min lo: SIMD2<Float>, max hi: SIMD2<Float>) -> SIMD2<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<Float>, min lo: Float, max hi: Float) -> SIMD2<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD2<Float>, _ lo: SIMD2<Float>, _ hi: SIMD2<Float>) -> SIMD2<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD2<Float>, _ y: SIMD2<Float>, t: SIMD2<Float>) -> SIMD2<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD2<Float>, _ y: SIMD2<Float>, t: Float) -> SIMD2<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD2<Float>, _ y: SIMD2<Float>, _ t: SIMD2<Float>) -> SIMD2<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD2<Float>, edge: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD2<Float>, _ x: SIMD2<Float>) -> SIMD2<Float> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD2<Float>, edge0: SIMD2<Float>, edge1: SIMD2<Float>) -> SIMD2<Float> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD2<Float>, _ edge1: SIMD2<Float>, _ x: SIMD2<Float>) -> SIMD2<Float> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD2<Float>) -> SIMD2<Float> { min(x - x.rounded(.down), 0.99999994) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD2<Float>) -> SIMD2<Float> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD2<Float>) -> SIMD2<Float> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD2<Float>) -> SIMD2<Float> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD2<Float>) -> SIMD2<Float> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD2<Float>) -> SIMD2<Float> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD2<Float>) -> SIMD2<Float> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD2<Float>) -> SIMD2<Float> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD2<Float>) -> SIMD2<Float> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD2<Float>, n: SIMD2<Float>) -> SIMD2<Float> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD2<Float>, _ n: SIMD2<Float>) -> SIMD2<Float> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD2<Float>) -> Float { x.x + x.y }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD2<Float>) -> Float { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD2<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD2<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD2<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD2<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(sin(x.x), sin(x.y)) }
@inlinable @inline(__always) public func cos(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(cos(x.x), cos(x.y)) }
@inlinable @inline(__always) public func tan(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(tan(x.x), tan(x.y)) }
@inlinable @inline(__always) public func exp(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(exp(x.x), exp(x.y)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(exp2(x.x), exp2(x.y)) }
@inlinable @inline(__always) public func log(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(log(x.x), log(x.y)) }
@inlinable @inline(__always) public func log2(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(log2(x.x), log2(x.y)) }
@inlinable @inline(__always) public func atan(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(atan(x.x), atan(x.y)) }
@inlinable @inline(__always) public func asin(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(asin(x.x), asin(x.y)) }
@inlinable @inline(__always) public func acos(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(acos(x.x), acos(x.y)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(tanh(x.x), tanh(x.y)) }
@inlinable @inline(__always) public func pow(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD2<Float> { SIMD2<Float>(pow(x.x, y.x), pow(x.y, y.y)) }
@inlinable @inline(__always) public func cross(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD3<Float> { SIMD3<Float>(0, 0, x.x * y.y - x.y * y.x) }
@inlinable @inline(__always) public func simd_cross(_ x: SIMD2<Float>, _ y: SIMD2<Float>) -> SIMD3<Float> { cross(x, y) }
public typealias simd_float3 = SIMD3<Float>
@inlinable @inline(__always) public func dot(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { let p = x * y; return p.x + p.y + p.z }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD3<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD3<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD3<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD3<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD3<Float>) -> SIMD3<Float> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD3<Float>) -> SIMD3<Float> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD3<Float>) -> SIMD3<Float> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD3<Float>) -> SIMD3<Float> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD3<Float>, _ y: Float) -> SIMD3<Float> { min(x, SIMD3<Float>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD3<Float>, _ y: Float) -> SIMD3<Float> { max(x, SIMD3<Float>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<Float>, min lo: SIMD3<Float>, max hi: SIMD3<Float>) -> SIMD3<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<Float>, min lo: Float, max hi: Float) -> SIMD3<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD3<Float>, _ lo: SIMD3<Float>, _ hi: SIMD3<Float>) -> SIMD3<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD3<Float>, _ y: SIMD3<Float>, t: SIMD3<Float>) -> SIMD3<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD3<Float>, _ y: SIMD3<Float>, t: Float) -> SIMD3<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD3<Float>, _ y: SIMD3<Float>, _ t: SIMD3<Float>) -> SIMD3<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD3<Float>, edge: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD3<Float>, _ x: SIMD3<Float>) -> SIMD3<Float> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD3<Float>, edge0: SIMD3<Float>, edge1: SIMD3<Float>) -> SIMD3<Float> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD3<Float>, _ edge1: SIMD3<Float>, _ x: SIMD3<Float>) -> SIMD3<Float> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD3<Float>) -> SIMD3<Float> { min(x - x.rounded(.down), 0.99999994) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD3<Float>) -> SIMD3<Float> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD3<Float>) -> SIMD3<Float> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD3<Float>) -> SIMD3<Float> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD3<Float>) -> SIMD3<Float> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD3<Float>) -> SIMD3<Float> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD3<Float>) -> SIMD3<Float> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD3<Float>) -> SIMD3<Float> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD3<Float>) -> SIMD3<Float> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD3<Float>, n: SIMD3<Float>) -> SIMD3<Float> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD3<Float>, _ n: SIMD3<Float>) -> SIMD3<Float> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD3<Float>) -> Float { x.x + x.y + x.z }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD3<Float>) -> Float { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD3<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD3<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD3<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD3<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(sin(x.x), sin(x.y), sin(x.z)) }
@inlinable @inline(__always) public func cos(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(cos(x.x), cos(x.y), cos(x.z)) }
@inlinable @inline(__always) public func tan(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(tan(x.x), tan(x.y), tan(x.z)) }
@inlinable @inline(__always) public func exp(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(exp(x.x), exp(x.y), exp(x.z)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(exp2(x.x), exp2(x.y), exp2(x.z)) }
@inlinable @inline(__always) public func log(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(log(x.x), log(x.y), log(x.z)) }
@inlinable @inline(__always) public func log2(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(log2(x.x), log2(x.y), log2(x.z)) }
@inlinable @inline(__always) public func atan(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(atan(x.x), atan(x.y), atan(x.z)) }
@inlinable @inline(__always) public func asin(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(asin(x.x), asin(x.y), asin(x.z)) }
@inlinable @inline(__always) public func acos(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(acos(x.x), acos(x.y), acos(x.z)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(tanh(x.x), tanh(x.y), tanh(x.z)) }
@inlinable @inline(__always) public func pow(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(pow(x.x, y.x), pow(x.y, y.y), pow(x.z, y.z)) }
@inlinable @inline(__always) public func cross(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { SIMD3<Float>(x.y * y.z - x.z * y.y, x.z * y.x - x.x * y.z, x.x * y.y - x.y * y.x) }
@inlinable @inline(__always) public func simd_cross(_ x: SIMD3<Float>, _ y: SIMD3<Float>) -> SIMD3<Float> { cross(x, y) }
public typealias simd_float4 = SIMD4<Float>
@inlinable @inline(__always) public func dot(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { let p = x * y; return p.x + p.y + p.z + p.w }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD4<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD4<Float>) -> Float { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD4<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD4<Float>) -> Float { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> Float { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD4<Float>) -> SIMD4<Float> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD4<Float>) -> SIMD4<Float> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD4<Float>) -> SIMD4<Float> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD4<Float>) -> SIMD4<Float> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD4<Float>, _ y: Float) -> SIMD4<Float> { min(x, SIMD4<Float>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD4<Float>, _ y: Float) -> SIMD4<Float> { max(x, SIMD4<Float>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<Float>, min lo: SIMD4<Float>, max hi: SIMD4<Float>) -> SIMD4<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<Float>, min lo: Float, max hi: Float) -> SIMD4<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD4<Float>, _ lo: SIMD4<Float>, _ hi: SIMD4<Float>) -> SIMD4<Float> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD4<Float>, _ y: SIMD4<Float>, t: SIMD4<Float>) -> SIMD4<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD4<Float>, _ y: SIMD4<Float>, t: Float) -> SIMD4<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD4<Float>, _ y: SIMD4<Float>, _ t: SIMD4<Float>) -> SIMD4<Float> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD4<Float>, edge: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD4<Float>, _ x: SIMD4<Float>) -> SIMD4<Float> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD4<Float>, edge0: SIMD4<Float>, edge1: SIMD4<Float>) -> SIMD4<Float> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD4<Float>, _ edge1: SIMD4<Float>, _ x: SIMD4<Float>) -> SIMD4<Float> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD4<Float>) -> SIMD4<Float> { min(x - x.rounded(.down), 0.99999994) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD4<Float>) -> SIMD4<Float> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD4<Float>) -> SIMD4<Float> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD4<Float>) -> SIMD4<Float> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD4<Float>) -> SIMD4<Float> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD4<Float>) -> SIMD4<Float> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD4<Float>) -> SIMD4<Float> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD4<Float>) -> SIMD4<Float> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD4<Float>) -> SIMD4<Float> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD4<Float>, n: SIMD4<Float>) -> SIMD4<Float> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD4<Float>, _ n: SIMD4<Float>) -> SIMD4<Float> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD4<Float>) -> Float { x.x + x.y + x.z + x.w }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD4<Float>) -> Float { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD4<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD4<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD4<Float>) -> Float { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD4<Float>) -> Float { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(sin(x.x), sin(x.y), sin(x.z), sin(x.w)) }
@inlinable @inline(__always) public func cos(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(cos(x.x), cos(x.y), cos(x.z), cos(x.w)) }
@inlinable @inline(__always) public func tan(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(tan(x.x), tan(x.y), tan(x.z), tan(x.w)) }
@inlinable @inline(__always) public func exp(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(exp(x.x), exp(x.y), exp(x.z), exp(x.w)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(exp2(x.x), exp2(x.y), exp2(x.z), exp2(x.w)) }
@inlinable @inline(__always) public func log(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(log(x.x), log(x.y), log(x.z), log(x.w)) }
@inlinable @inline(__always) public func log2(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(log2(x.x), log2(x.y), log2(x.z), log2(x.w)) }
@inlinable @inline(__always) public func atan(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(atan(x.x), atan(x.y), atan(x.z), atan(x.w)) }
@inlinable @inline(__always) public func asin(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(asin(x.x), asin(x.y), asin(x.z), asin(x.w)) }
@inlinable @inline(__always) public func acos(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(acos(x.x), acos(x.y), acos(x.z), acos(x.w)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(tanh(x.x), tanh(x.y), tanh(x.z), tanh(x.w)) }
@inlinable @inline(__always) public func pow(_ x: SIMD4<Float>, _ y: SIMD4<Float>) -> SIMD4<Float> { SIMD4<Float>(pow(x.x, y.x), pow(x.y, y.y), pow(x.z, y.z), pow(x.w, y.w)) }
@inlinable @inline(__always) public func sign(_ x: Double) -> Double { x > 0 ? 1 : x < 0 ? -1 : 0 }
@inlinable @inline(__always) public func fract(_ x: Double) -> Double { Swift.min(x - x.rounded(.down), 0.9999999999999999) }
@inlinable @inline(__always) public func simd_fract(_ x: Double) -> Double { fract(x) }
@inlinable @inline(__always) public func rsqrt(_ x: Double) -> Double { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: Double) -> Double { 1 / x }
@inlinable @inline(__always) public func step(_ x: Double, edge: Double) -> Double { x < edge ? 0 : 1 }
@inlinable @inline(__always) public func simd_step(_ edge: Double, _ x: Double) -> Double { x < edge ? 0 : 1 }
@inlinable @inline(__always) public func mix(_ x: Double, _ y: Double, t: Double) -> Double { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: Double, _ y: Double, _ t: Double) -> Double { x + t * (y - x) }
@inlinable @inline(__always) public func clamp(_ x: Double, min lo: Double, max hi: Double) -> Double { Swift.min(Swift.max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: Double, _ lo: Double, _ hi: Double) -> Double { Swift.min(Swift.max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: Double, _ y: Double) -> Double { Swift.min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: Double, _ y: Double) -> Double { Swift.max(x, y) }
@inlinable @inline(__always) public func simd_abs(_ x: Double) -> Double { Swift.abs(x) }
@inlinable @inline(__always) public func smoothstep(_ x: Double, edge0: Double, edge1: Double) -> Double { let u = Swift.min(Swift.max((x - edge0) / (edge1 - edge0), 0), 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double { smoothstep(x, edge0: edge0, edge1: edge1) }
public typealias simd_double2 = SIMD2<Double>
@inlinable @inline(__always) public func dot(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { let p = x * y; return p.x + p.y }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD2<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD2<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD2<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD2<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD2<Double>) -> SIMD2<Double> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD2<Double>) -> SIMD2<Double> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD2<Double>) -> SIMD2<Double> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD2<Double>) -> SIMD2<Double> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD2<Double>, _ y: Double) -> SIMD2<Double> { min(x, SIMD2<Double>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD2<Double>, _ y: Double) -> SIMD2<Double> { max(x, SIMD2<Double>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<Double>, min lo: SIMD2<Double>, max hi: SIMD2<Double>) -> SIMD2<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<Double>, min lo: Double, max hi: Double) -> SIMD2<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD2<Double>, _ lo: SIMD2<Double>, _ hi: SIMD2<Double>) -> SIMD2<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD2<Double>, _ y: SIMD2<Double>, t: SIMD2<Double>) -> SIMD2<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD2<Double>, _ y: SIMD2<Double>, t: Double) -> SIMD2<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD2<Double>, _ y: SIMD2<Double>, _ t: SIMD2<Double>) -> SIMD2<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD2<Double>, edge: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD2<Double>, edge0: SIMD2<Double>, edge1: SIMD2<Double>) -> SIMD2<Double> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD2<Double>, _ edge1: SIMD2<Double>, _ x: SIMD2<Double>) -> SIMD2<Double> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD2<Double>) -> SIMD2<Double> { min(x - x.rounded(.down), 0.9999999999999999) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD2<Double>) -> SIMD2<Double> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD2<Double>) -> SIMD2<Double> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD2<Double>) -> SIMD2<Double> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD2<Double>) -> SIMD2<Double> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD2<Double>) -> SIMD2<Double> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD2<Double>) -> SIMD2<Double> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD2<Double>) -> SIMD2<Double> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD2<Double>) -> SIMD2<Double> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD2<Double>, n: SIMD2<Double>) -> SIMD2<Double> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD2<Double>, _ n: SIMD2<Double>) -> SIMD2<Double> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD2<Double>) -> Double { x.x + x.y }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD2<Double>) -> Double { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD2<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD2<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD2<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD2<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(sin(x.x), sin(x.y)) }
@inlinable @inline(__always) public func cos(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(cos(x.x), cos(x.y)) }
@inlinable @inline(__always) public func tan(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(tan(x.x), tan(x.y)) }
@inlinable @inline(__always) public func exp(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(exp(x.x), exp(x.y)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(exp2(x.x), exp2(x.y)) }
@inlinable @inline(__always) public func log(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(log(x.x), log(x.y)) }
@inlinable @inline(__always) public func log2(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(log2(x.x), log2(x.y)) }
@inlinable @inline(__always) public func atan(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(atan(x.x), atan(x.y)) }
@inlinable @inline(__always) public func asin(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(asin(x.x), asin(x.y)) }
@inlinable @inline(__always) public func acos(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(acos(x.x), acos(x.y)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(tanh(x.x), tanh(x.y)) }
@inlinable @inline(__always) public func pow(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD2<Double> { SIMD2<Double>(pow(x.x, y.x), pow(x.y, y.y)) }
@inlinable @inline(__always) public func cross(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD3<Double> { SIMD3<Double>(0, 0, x.x * y.y - x.y * y.x) }
@inlinable @inline(__always) public func simd_cross(_ x: SIMD2<Double>, _ y: SIMD2<Double>) -> SIMD3<Double> { cross(x, y) }
public typealias simd_double3 = SIMD3<Double>
@inlinable @inline(__always) public func dot(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { let p = x * y; return p.x + p.y + p.z }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD3<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD3<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD3<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD3<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD3<Double>) -> SIMD3<Double> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD3<Double>) -> SIMD3<Double> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD3<Double>) -> SIMD3<Double> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD3<Double>) -> SIMD3<Double> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD3<Double>, _ y: Double) -> SIMD3<Double> { min(x, SIMD3<Double>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD3<Double>, _ y: Double) -> SIMD3<Double> { max(x, SIMD3<Double>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<Double>, min lo: SIMD3<Double>, max hi: SIMD3<Double>) -> SIMD3<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<Double>, min lo: Double, max hi: Double) -> SIMD3<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD3<Double>, _ lo: SIMD3<Double>, _ hi: SIMD3<Double>) -> SIMD3<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD3<Double>, _ y: SIMD3<Double>, t: SIMD3<Double>) -> SIMD3<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD3<Double>, _ y: SIMD3<Double>, t: Double) -> SIMD3<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD3<Double>, _ y: SIMD3<Double>, _ t: SIMD3<Double>) -> SIMD3<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD3<Double>, edge: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD3<Double>, _ x: SIMD3<Double>) -> SIMD3<Double> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD3<Double>, edge0: SIMD3<Double>, edge1: SIMD3<Double>) -> SIMD3<Double> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD3<Double>, _ edge1: SIMD3<Double>, _ x: SIMD3<Double>) -> SIMD3<Double> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD3<Double>) -> SIMD3<Double> { min(x - x.rounded(.down), 0.9999999999999999) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD3<Double>) -> SIMD3<Double> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD3<Double>) -> SIMD3<Double> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD3<Double>) -> SIMD3<Double> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD3<Double>) -> SIMD3<Double> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD3<Double>) -> SIMD3<Double> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD3<Double>) -> SIMD3<Double> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD3<Double>) -> SIMD3<Double> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD3<Double>) -> SIMD3<Double> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD3<Double>, n: SIMD3<Double>) -> SIMD3<Double> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD3<Double>, _ n: SIMD3<Double>) -> SIMD3<Double> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD3<Double>) -> Double { x.x + x.y + x.z }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD3<Double>) -> Double { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD3<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD3<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD3<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD3<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(sin(x.x), sin(x.y), sin(x.z)) }
@inlinable @inline(__always) public func cos(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(cos(x.x), cos(x.y), cos(x.z)) }
@inlinable @inline(__always) public func tan(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(tan(x.x), tan(x.y), tan(x.z)) }
@inlinable @inline(__always) public func exp(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(exp(x.x), exp(x.y), exp(x.z)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(exp2(x.x), exp2(x.y), exp2(x.z)) }
@inlinable @inline(__always) public func log(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(log(x.x), log(x.y), log(x.z)) }
@inlinable @inline(__always) public func log2(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(log2(x.x), log2(x.y), log2(x.z)) }
@inlinable @inline(__always) public func atan(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(atan(x.x), atan(x.y), atan(x.z)) }
@inlinable @inline(__always) public func asin(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(asin(x.x), asin(x.y), asin(x.z)) }
@inlinable @inline(__always) public func acos(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(acos(x.x), acos(x.y), acos(x.z)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(tanh(x.x), tanh(x.y), tanh(x.z)) }
@inlinable @inline(__always) public func pow(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(pow(x.x, y.x), pow(x.y, y.y), pow(x.z, y.z)) }
@inlinable @inline(__always) public func cross(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { SIMD3<Double>(x.y * y.z - x.z * y.y, x.z * y.x - x.x * y.z, x.x * y.y - x.y * y.x) }
@inlinable @inline(__always) public func simd_cross(_ x: SIMD3<Double>, _ y: SIMD3<Double>) -> SIMD3<Double> { cross(x, y) }
public typealias simd_double4 = SIMD4<Double>
@inlinable @inline(__always) public func dot(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { let p = x * y; return p.x + p.y + p.z + p.w }
@inlinable @inline(__always) public func simd_dot(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { dot(x, y) }
@inlinable @inline(__always) public func length_squared(_ x: SIMD4<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func simd_length_squared(_ x: SIMD4<Double>) -> Double { dot(x, x) }
@inlinable @inline(__always) public func length(_ x: SIMD4<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func simd_length(_ x: SIMD4<Double>) -> Double { dot(x, x).squareRoot() }
@inlinable @inline(__always) public func distance(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func simd_distance(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { length(x - y) }
@inlinable @inline(__always) public func distance_squared(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func simd_distance_squared(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> Double { length_squared(x - y) }
@inlinable @inline(__always) public func normalize(_ x: SIMD4<Double>) -> SIMD4<Double> { x * (1 / dot(x, x).squareRoot()) }
@inlinable @inline(__always) public func simd_normalize(_ x: SIMD4<Double>) -> SIMD4<Double> { normalize(x) }
@inlinable @inline(__always) public func abs(_ x: SIMD4<Double>) -> SIMD4<Double> { x.replacing(with: -x, where: x .< 0) }
@inlinable @inline(__always) public func simd_abs(_ x: SIMD4<Double>) -> SIMD4<Double> { abs(x) }
@inlinable @inline(__always) public func min(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func min(_ x: SIMD4<Double>, _ y: Double) -> SIMD4<Double> { min(x, SIMD4<Double>(repeating: y)) }
@inlinable @inline(__always) public func max(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func max(_ x: SIMD4<Double>, _ y: Double) -> SIMD4<Double> { max(x, SIMD4<Double>(repeating: y)) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { max(x, y) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<Double>, min lo: SIMD4<Double>, max hi: SIMD4<Double>) -> SIMD4<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<Double>, min lo: Double, max hi: Double) -> SIMD4<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_clamp(_ x: SIMD4<Double>, _ lo: SIMD4<Double>, _ hi: SIMD4<Double>) -> SIMD4<Double> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func mix(_ x: SIMD4<Double>, _ y: SIMD4<Double>, t: SIMD4<Double>) -> SIMD4<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func mix(_ x: SIMD4<Double>, _ y: SIMD4<Double>, t: Double) -> SIMD4<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func simd_mix(_ x: SIMD4<Double>, _ y: SIMD4<Double>, _ t: SIMD4<Double>) -> SIMD4<Double> { x + t * (y - x) }
@inlinable @inline(__always) public func step(_ x: SIMD4<Double>, edge: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(repeating: 1).replacing(with: 0, where: x .< edge) }
@inlinable @inline(__always) public func simd_step(_ edge: SIMD4<Double>, _ x: SIMD4<Double>) -> SIMD4<Double> { step(x, edge: edge) }
@inlinable @inline(__always) public func smoothstep(_ x: SIMD4<Double>, edge0: SIMD4<Double>, edge1: SIMD4<Double>) -> SIMD4<Double> { let u = clamp((x - edge0) / (edge1 - edge0), min: 0, max: 1); return u * u * (3 - 2 * u) }
@inlinable @inline(__always) public func simd_smoothstep(_ edge0: SIMD4<Double>, _ edge1: SIMD4<Double>, _ x: SIMD4<Double>) -> SIMD4<Double> { smoothstep(x, edge0: edge0, edge1: edge1) }
@inlinable @inline(__always) public func fract(_ x: SIMD4<Double>) -> SIMD4<Double> { min(x - x.rounded(.down), 0.9999999999999999) }
@inlinable @inline(__always) public func simd_fract(_ x: SIMD4<Double>) -> SIMD4<Double> { fract(x) }
@inlinable @inline(__always) public func sign(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>.zero.replacing(with: 1, where: x .> 0).replacing(with: -1, where: x .< 0) }
@inlinable @inline(__always) public func floor(_ x: SIMD4<Double>) -> SIMD4<Double> { x.rounded(.down) }
@inlinable @inline(__always) public func ceil(_ x: SIMD4<Double>) -> SIMD4<Double> { x.rounded(.up) }
@inlinable @inline(__always) public func trunc(_ x: SIMD4<Double>) -> SIMD4<Double> { x.rounded(.towardZero) }
@inlinable @inline(__always) public func round(_ x: SIMD4<Double>) -> SIMD4<Double> { x.rounded(.toNearestOrAwayFromZero) }
@inlinable @inline(__always) public func sqrt(_ x: SIMD4<Double>) -> SIMD4<Double> { x.squareRoot() }
@inlinable @inline(__always) public func rsqrt(_ x: SIMD4<Double>) -> SIMD4<Double> { 1 / x.squareRoot() }
@inlinable @inline(__always) public func recip(_ x: SIMD4<Double>) -> SIMD4<Double> { 1 / x }
@inlinable @inline(__always) public func project(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { (dot(x, y) / dot(y, y)) * y }
@inlinable @inline(__always) public func simd_project(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { project(x, y) }
@inlinable @inline(__always) public func reflect(_ x: SIMD4<Double>, n: SIMD4<Double>) -> SIMD4<Double> { x - 2 * dot(x, n) * n }
@inlinable @inline(__always) public func simd_reflect(_ x: SIMD4<Double>, _ n: SIMD4<Double>) -> SIMD4<Double> { reflect(x, n: n) }
@inlinable @inline(__always) public func reduce_add(_ x: SIMD4<Double>) -> Double { x.x + x.y + x.z + x.w }
@inlinable @inline(__always) public func simd_reduce_add(_ x: SIMD4<Double>) -> Double { reduce_add(x) }
@inlinable @inline(__always) public func reduce_min(_ x: SIMD4<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func reduce_max(_ x: SIMD4<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD4<Double>) -> Double { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD4<Double>) -> Double { x.max() }
@inlinable @inline(__always) public func sin(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(sin(x.x), sin(x.y), sin(x.z), sin(x.w)) }
@inlinable @inline(__always) public func cos(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(cos(x.x), cos(x.y), cos(x.z), cos(x.w)) }
@inlinable @inline(__always) public func tan(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(tan(x.x), tan(x.y), tan(x.z), tan(x.w)) }
@inlinable @inline(__always) public func exp(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(exp(x.x), exp(x.y), exp(x.z), exp(x.w)) }
@inlinable @inline(__always) public func exp2(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(exp2(x.x), exp2(x.y), exp2(x.z), exp2(x.w)) }
@inlinable @inline(__always) public func log(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(log(x.x), log(x.y), log(x.z), log(x.w)) }
@inlinable @inline(__always) public func log2(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(log2(x.x), log2(x.y), log2(x.z), log2(x.w)) }
@inlinable @inline(__always) public func atan(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(atan(x.x), atan(x.y), atan(x.z), atan(x.w)) }
@inlinable @inline(__always) public func asin(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(asin(x.x), asin(x.y), asin(x.z), asin(x.w)) }
@inlinable @inline(__always) public func acos(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(acos(x.x), acos(x.y), acos(x.z), acos(x.w)) }
@inlinable @inline(__always) public func tanh(_ x: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(tanh(x.x), tanh(x.y), tanh(x.z), tanh(x.w)) }
@inlinable @inline(__always) public func pow(_ x: SIMD4<Double>, _ y: SIMD4<Double>) -> SIMD4<Double> { SIMD4<Double>(pow(x.x, y.x), pow(x.y, y.y), pow(x.z, y.z), pow(x.w, y.w)) }
public typealias simd_int2 = SIMD2<Int32>
@inlinable @inline(__always) public func min(_ x: SIMD2<Int32>, _ y: SIMD2<Int32>) -> SIMD2<Int32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD2<Int32>, _ y: SIMD2<Int32>) -> SIMD2<Int32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<Int32>, min lo: SIMD2<Int32>, max hi: SIMD2<Int32>) -> SIMD2<Int32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD2<Int32>, _ y: SIMD2<Int32>) -> SIMD2<Int32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD2<Int32>, _ y: SIMD2<Int32>) -> SIMD2<Int32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD2<Int32>) -> Int32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD2<Int32>) -> Int32 { x.max() }
public typealias simd_int3 = SIMD3<Int32>
@inlinable @inline(__always) public func min(_ x: SIMD3<Int32>, _ y: SIMD3<Int32>) -> SIMD3<Int32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD3<Int32>, _ y: SIMD3<Int32>) -> SIMD3<Int32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<Int32>, min lo: SIMD3<Int32>, max hi: SIMD3<Int32>) -> SIMD3<Int32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD3<Int32>, _ y: SIMD3<Int32>) -> SIMD3<Int32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD3<Int32>, _ y: SIMD3<Int32>) -> SIMD3<Int32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD3<Int32>) -> Int32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD3<Int32>) -> Int32 { x.max() }
public typealias simd_int4 = SIMD4<Int32>
@inlinable @inline(__always) public func min(_ x: SIMD4<Int32>, _ y: SIMD4<Int32>) -> SIMD4<Int32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD4<Int32>, _ y: SIMD4<Int32>) -> SIMD4<Int32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<Int32>, min lo: SIMD4<Int32>, max hi: SIMD4<Int32>) -> SIMD4<Int32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD4<Int32>, _ y: SIMD4<Int32>) -> SIMD4<Int32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD4<Int32>, _ y: SIMD4<Int32>) -> SIMD4<Int32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD4<Int32>) -> Int32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD4<Int32>) -> Int32 { x.max() }
public typealias simd_uint2 = SIMD2<UInt32>
@inlinable @inline(__always) public func min(_ x: SIMD2<UInt32>, _ y: SIMD2<UInt32>) -> SIMD2<UInt32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD2<UInt32>, _ y: SIMD2<UInt32>) -> SIMD2<UInt32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD2<UInt32>, min lo: SIMD2<UInt32>, max hi: SIMD2<UInt32>) -> SIMD2<UInt32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD2<UInt32>, _ y: SIMD2<UInt32>) -> SIMD2<UInt32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD2<UInt32>, _ y: SIMD2<UInt32>) -> SIMD2<UInt32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD2<UInt32>) -> UInt32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD2<UInt32>) -> UInt32 { x.max() }
public typealias simd_uint3 = SIMD3<UInt32>
@inlinable @inline(__always) public func min(_ x: SIMD3<UInt32>, _ y: SIMD3<UInt32>) -> SIMD3<UInt32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD3<UInt32>, _ y: SIMD3<UInt32>) -> SIMD3<UInt32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD3<UInt32>, min lo: SIMD3<UInt32>, max hi: SIMD3<UInt32>) -> SIMD3<UInt32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD3<UInt32>, _ y: SIMD3<UInt32>) -> SIMD3<UInt32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD3<UInt32>, _ y: SIMD3<UInt32>) -> SIMD3<UInt32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD3<UInt32>) -> UInt32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD3<UInt32>) -> UInt32 { x.max() }
public typealias simd_uint4 = SIMD4<UInt32>
@inlinable @inline(__always) public func min(_ x: SIMD4<UInt32>, _ y: SIMD4<UInt32>) -> SIMD4<UInt32> { x.replacing(with: y, where: y .< x) }
@inlinable @inline(__always) public func max(_ x: SIMD4<UInt32>, _ y: SIMD4<UInt32>) -> SIMD4<UInt32> { x.replacing(with: y, where: y .> x) }
@inlinable @inline(__always) public func clamp(_ x: SIMD4<UInt32>, min lo: SIMD4<UInt32>, max hi: SIMD4<UInt32>) -> SIMD4<UInt32> { min(max(x, lo), hi) }
@inlinable @inline(__always) public func simd_min(_ x: SIMD4<UInt32>, _ y: SIMD4<UInt32>) -> SIMD4<UInt32> { min(x, y) }
@inlinable @inline(__always) public func simd_max(_ x: SIMD4<UInt32>, _ y: SIMD4<UInt32>) -> SIMD4<UInt32> { max(x, y) }
@inlinable @inline(__always) public func simd_reduce_min(_ x: SIMD4<UInt32>) -> UInt32 { x.min() }
@inlinable @inline(__always) public func simd_reduce_max(_ x: SIMD4<UInt32>) -> UInt32 { x.max() }
public typealias simd_short2 = SIMD2<Int16>
public typealias simd_short3 = SIMD3<Int16>
public typealias simd_short4 = SIMD4<Int16>
public typealias simd_ushort2 = SIMD2<UInt16>
public typealias simd_ushort3 = SIMD3<UInt16>
public typealias simd_ushort4 = SIMD4<UInt16>
public typealias simd_uchar2 = SIMD2<UInt8>
public typealias simd_uchar3 = SIMD3<UInt8>
public typealias simd_uchar4 = SIMD4<UInt8>
public typealias simd_char2 = SIMD2<Int8>
public typealias simd_char3 = SIMD3<Int8>
public typealias simd_char4 = SIMD4<Int8>
@frozen public struct simd_float2x2: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD2<Float>, SIMD2<Float>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD2<Float>, SIMD2<Float>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD2<Float>, _ c1: SIMD2<Float>) { columns = (c0, c1) }
  @inlinable public init(_ c: [SIMD2<Float>]) { precondition(c.count == 2); columns = (c[0], c[1]) }
  @inlinable public init(rows r: [SIMD2<Float>]) { precondition(r.count == 2); columns = (SIMD2<Float>(r[0].x, r[1].x), SIMD2<Float>(r[0].y, r[1].y)) }
  @inlinable @inline(__always) public init(_ s: Float) { self.init(diagonal: SIMD2<Float>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD2<Float>) { columns = (SIMD2<Float>(d.x, 0), SIMD2<Float>(0, d.y)) }
  @inlinable public subscript(column: Int) -> SIMD2<Float> {
    @inline(__always) get { switch column { case 0: return columns.0; default: return columns.1 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; default: columns.1 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Float { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_float2x2 { simd_float2x2(SIMD2<Float>(columns.0.x, columns.1.x), SIMD2<Float>(columns.0.y, columns.1.y)) }
  @inlinable public static func == (a: simd_float2x2, b: simd_float2x2) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 }
  @inlinable @inline(__always) public static func + (a: simd_float2x2, b: simd_float2x2) -> simd_float2x2 { simd_float2x2(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1) }
  @inlinable @inline(__always) public static func - (a: simd_float2x2, b: simd_float2x2) -> simd_float2x2 { simd_float2x2(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1) }
  @inlinable @inline(__always) public static prefix func - (a: simd_float2x2) -> simd_float2x2 { simd_float2x2(-a.columns.0, -a.columns.1) }
  @inlinable @inline(__always) public static func * (a: simd_float2x2, b: Float) -> simd_float2x2 { simd_float2x2(a.columns.0 * b, a.columns.1 * b) }
  @inlinable @inline(__always) public static func * (a: Float, b: simd_float2x2) -> simd_float2x2 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_float2x2, v: SIMD2<Float>) -> SIMD2<Float> { a.columns.0 * v.x + a.columns.1 * v.y }
  @inlinable @inline(__always) public static func * (v: SIMD2<Float>, a: simd_float2x2) -> SIMD2<Float> { SIMD2<Float>(dot(v, a.columns.0), dot(v, a.columns.1)) }
  @inlinable @inline(__always) public static func * (a: simd_float2x2, b: simd_float2x2) -> simd_float2x2 { simd_float2x2(a * b.columns.0, a * b.columns.1) }
  @inlinable @inline(__always) public static func *= (a: inout simd_float2x2, b: simd_float2x2) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_float2x2, b: Float) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_float2x2, b: simd_float2x2) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_float2x2, b: simd_float2x2) { a = a - b }
  public var debugDescription: String { "simd_float2x2(\(columns.0), \(columns.1))" }
  @inlinable public var determinant: Float { columns.0.x * columns.1.y - columns.0.y * columns.1.x }
  @inlinable public var inverse: simd_float2x2 { let k = 1 / determinant; return simd_float2x2(SIMD2<Float>(columns.1.y, -columns.0.y) * k, SIMD2<Float>(-columns.1.x, columns.0.x) * k) }
}
public typealias float2x2 = simd_float2x2
public typealias matrix_float2x2 = simd_float2x2
public let matrix_identity_float2x2 = simd_float2x2(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_float2x2, _ b: simd_float2x2) -> simd_float2x2 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_float2x2, _ b: SIMD2<Float>) -> SIMD2<Float> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_float2x2) -> simd_float2x2 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_float2x2) -> simd_float2x2 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_float2x2) -> Float { a.determinant }
@frozen public struct simd_float3x3: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD3<Float>, _ c1: SIMD3<Float>, _ c2: SIMD3<Float>) { columns = (c0, c1, c2) }
  @inlinable public init(_ c: [SIMD3<Float>]) { precondition(c.count == 3); columns = (c[0], c[1], c[2]) }
  @inlinable public init(rows r: [SIMD3<Float>]) { precondition(r.count == 3); columns = (SIMD3<Float>(r[0].x, r[1].x, r[2].x), SIMD3<Float>(r[0].y, r[1].y, r[2].y), SIMD3<Float>(r[0].z, r[1].z, r[2].z)) }
  @inlinable @inline(__always) public init(_ s: Float) { self.init(diagonal: SIMD3<Float>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD3<Float>) { columns = (SIMD3<Float>(d.x, 0, 0), SIMD3<Float>(0, d.y, 0), SIMD3<Float>(0, 0, d.z)) }
  @inlinable public subscript(column: Int) -> SIMD3<Float> {
    @inline(__always) get { switch column { case 0: return columns.0; case 1: return columns.1; default: return columns.2 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; case 1: columns.1 = newValue; default: columns.2 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Float { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_float3x3 { simd_float3x3(SIMD3<Float>(columns.0.x, columns.1.x, columns.2.x), SIMD3<Float>(columns.0.y, columns.1.y, columns.2.y), SIMD3<Float>(columns.0.z, columns.1.z, columns.2.z)) }
  @inlinable public static func == (a: simd_float3x3, b: simd_float3x3) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 && a.columns.2 == b.columns.2 }
  @inlinable @inline(__always) public static func + (a: simd_float3x3, b: simd_float3x3) -> simd_float3x3 { simd_float3x3(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1, a.columns.2 + b.columns.2) }
  @inlinable @inline(__always) public static func - (a: simd_float3x3, b: simd_float3x3) -> simd_float3x3 { simd_float3x3(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1, a.columns.2 - b.columns.2) }
  @inlinable @inline(__always) public static prefix func - (a: simd_float3x3) -> simd_float3x3 { simd_float3x3(-a.columns.0, -a.columns.1, -a.columns.2) }
  @inlinable @inline(__always) public static func * (a: simd_float3x3, b: Float) -> simd_float3x3 { simd_float3x3(a.columns.0 * b, a.columns.1 * b, a.columns.2 * b) }
  @inlinable @inline(__always) public static func * (a: Float, b: simd_float3x3) -> simd_float3x3 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_float3x3, v: SIMD3<Float>) -> SIMD3<Float> { a.columns.0 * v.x + a.columns.1 * v.y + a.columns.2 * v.z }
  @inlinable @inline(__always) public static func * (v: SIMD3<Float>, a: simd_float3x3) -> SIMD3<Float> { SIMD3<Float>(dot(v, a.columns.0), dot(v, a.columns.1), dot(v, a.columns.2)) }
  @inlinable @inline(__always) public static func * (a: simd_float3x3, b: simd_float3x3) -> simd_float3x3 { simd_float3x3(a * b.columns.0, a * b.columns.1, a * b.columns.2) }
  @inlinable @inline(__always) public static func *= (a: inout simd_float3x3, b: simd_float3x3) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_float3x3, b: Float) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_float3x3, b: simd_float3x3) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_float3x3, b: simd_float3x3) { a = a - b }
  public var debugDescription: String { "simd_float3x3(\(columns.0), \(columns.1), \(columns.2))" }
  @inlinable public var determinant: Float { dot(columns.0, cross(columns.1, columns.2)) }
  @inlinable public var inverse: simd_float3x3 {
    let a = cross(columns.1, columns.2), b = cross(columns.2, columns.0), c = cross(columns.0, columns.1), k = 1 / dot(columns.0, a)
    return simd_float3x3(a * k, b * k, c * k).transpose
  }
}
public typealias float3x3 = simd_float3x3
public typealias matrix_float3x3 = simd_float3x3
public let matrix_identity_float3x3 = simd_float3x3(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_float3x3, _ b: simd_float3x3) -> simd_float3x3 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_float3x3, _ b: SIMD3<Float>) -> SIMD3<Float> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_float3x3) -> simd_float3x3 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_float3x3) -> simd_float3x3 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_float3x3) -> Float { a.determinant }
@frozen public struct simd_float4x4: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero, .zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD4<Float>, SIMD4<Float>, SIMD4<Float>, SIMD4<Float>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD4<Float>, _ c1: SIMD4<Float>, _ c2: SIMD4<Float>, _ c3: SIMD4<Float>) { columns = (c0, c1, c2, c3) }
  @inlinable public init(_ c: [SIMD4<Float>]) { precondition(c.count == 4); columns = (c[0], c[1], c[2], c[3]) }
  @inlinable public init(rows r: [SIMD4<Float>]) { precondition(r.count == 4); columns = (SIMD4<Float>(r[0].x, r[1].x, r[2].x, r[3].x), SIMD4<Float>(r[0].y, r[1].y, r[2].y, r[3].y), SIMD4<Float>(r[0].z, r[1].z, r[2].z, r[3].z), SIMD4<Float>(r[0].w, r[1].w, r[2].w, r[3].w)) }
  @inlinable @inline(__always) public init(_ s: Float) { self.init(diagonal: SIMD4<Float>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD4<Float>) { columns = (SIMD4<Float>(d.x, 0, 0, 0), SIMD4<Float>(0, d.y, 0, 0), SIMD4<Float>(0, 0, d.z, 0), SIMD4<Float>(0, 0, 0, d.w)) }
  @inlinable public subscript(column: Int) -> SIMD4<Float> {
    @inline(__always) get { switch column { case 0: return columns.0; case 1: return columns.1; case 2: return columns.2; default: return columns.3 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; case 1: columns.1 = newValue; case 2: columns.2 = newValue; default: columns.3 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Float { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_float4x4 { simd_float4x4(SIMD4<Float>(columns.0.x, columns.1.x, columns.2.x, columns.3.x), SIMD4<Float>(columns.0.y, columns.1.y, columns.2.y, columns.3.y), SIMD4<Float>(columns.0.z, columns.1.z, columns.2.z, columns.3.z), SIMD4<Float>(columns.0.w, columns.1.w, columns.2.w, columns.3.w)) }
  @inlinable public static func == (a: simd_float4x4, b: simd_float4x4) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 && a.columns.2 == b.columns.2 && a.columns.3 == b.columns.3 }
  @inlinable @inline(__always) public static func + (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 { simd_float4x4(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1, a.columns.2 + b.columns.2, a.columns.3 + b.columns.3) }
  @inlinable @inline(__always) public static func - (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 { simd_float4x4(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1, a.columns.2 - b.columns.2, a.columns.3 - b.columns.3) }
  @inlinable @inline(__always) public static prefix func - (a: simd_float4x4) -> simd_float4x4 { simd_float4x4(-a.columns.0, -a.columns.1, -a.columns.2, -a.columns.3) }
  @inlinable @inline(__always) public static func * (a: simd_float4x4, b: Float) -> simd_float4x4 { simd_float4x4(a.columns.0 * b, a.columns.1 * b, a.columns.2 * b, a.columns.3 * b) }
  @inlinable @inline(__always) public static func * (a: Float, b: simd_float4x4) -> simd_float4x4 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_float4x4, v: SIMD4<Float>) -> SIMD4<Float> { a.columns.0 * v.x + a.columns.1 * v.y + a.columns.2 * v.z + a.columns.3 * v.w }
  @inlinable @inline(__always) public static func * (v: SIMD4<Float>, a: simd_float4x4) -> SIMD4<Float> { SIMD4<Float>(dot(v, a.columns.0), dot(v, a.columns.1), dot(v, a.columns.2), dot(v, a.columns.3)) }
  @inlinable @inline(__always) public static func * (a: simd_float4x4, b: simd_float4x4) -> simd_float4x4 { simd_float4x4(a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3) }
  @inlinable @inline(__always) public static func *= (a: inout simd_float4x4, b: simd_float4x4) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_float4x4, b: Float) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_float4x4, b: simd_float4x4) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_float4x4, b: simd_float4x4) { a = a - b }
  public var debugDescription: String { "simd_float4x4(\(columns.0), \(columns.1), \(columns.2), \(columns.3))" }
  @inlinable public var determinant: Float { adjugate.1 }
  @inlinable public var inverse: simd_float4x4 { let (m, d) = adjugate; return m * (1 / d) }
  @usableFromInline var adjugate: (simd_float4x4, Float) {
    let (a, b, c, d) = columns
    let s0 = a.x * b.y - a.y * b.x, s1 = a.x * b.z - a.z * b.x, s2 = a.x * b.w - a.w * b.x, s3 = a.y * b.z - a.z * b.y, s4 = a.y * b.w - a.w * b.y, s5 = a.z * b.w - a.w * b.z
    let c5 = c.z * d.w - c.w * d.z, c4 = c.y * d.w - c.w * d.y, c3 = c.y * d.z - c.z * d.y, c2 = c.x * d.w - c.w * d.x, c1 = c.x * d.z - c.z * d.x, c0 = c.x * d.y - c.y * d.x
    let det: Float = s0 * c5 - s1 * c4 + s2 * c3 + s3 * c2 - s4 * c1 + s5 * c0
    let m0 = SIMD4<Float>(b.y * c5 - b.z * c4 + b.w * c3, -a.y * c5 + a.z * c4 - a.w * c3, d.y * s5 - d.z * s4 + d.w * s3, -c.y * s5 + c.z * s4 - c.w * s3)
    let m1 = SIMD4<Float>(-b.x * c5 + b.z * c2 - b.w * c1, a.x * c5 - a.z * c2 + a.w * c1, -d.x * s5 + d.z * s2 - d.w * s1, c.x * s5 - c.z * s2 + c.w * s1)
    let m2 = SIMD4<Float>(b.x * c4 - b.y * c2 + b.w * c0, -a.x * c4 + a.y * c2 - a.w * c0, d.x * s4 - d.y * s2 + d.w * s0, -c.x * s4 + c.y * s2 - c.w * s0)
    let m3 = SIMD4<Float>(-b.x * c3 + b.y * c1 - b.z * c0, a.x * c3 - a.y * c1 + a.z * c0, -d.x * s3 + d.y * s1 - d.z * s0, c.x * s3 - c.y * s1 + c.z * s0)
    return (simd_float4x4(m0, m1, m2, m3), det)
  }
}
public typealias float4x4 = simd_float4x4
public typealias matrix_float4x4 = simd_float4x4
public let matrix_identity_float4x4 = simd_float4x4(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_float4x4, _ b: simd_float4x4) -> simd_float4x4 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_float4x4, _ b: SIMD4<Float>) -> SIMD4<Float> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_float4x4) -> simd_float4x4 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_float4x4) -> simd_float4x4 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_float4x4) -> Float { a.determinant }
@frozen public struct simd_quatf: Equatable, Sendable {
  public var vector: SIMD4<Float>
  @inlinable @inline(__always) public init() { vector = .zero }
  @inlinable @inline(__always) public init(vector: SIMD4<Float>) { self.vector = vector }
  @inlinable @inline(__always) public init(ix: Float, iy: Float, iz: Float, r: Float) { vector = SIMD4<Float>(ix, iy, iz, r) }
  @inlinable @inline(__always) public init(real: Float, imag: SIMD3<Float>) { vector = SIMD4<Float>(imag.x, imag.y, imag.z, real) }
  @inlinable @inline(__always) public init(angle: Float, axis: SIMD3<Float>) { let h = angle * 0.5, s = sin(h); vector = SIMD4<Float>(axis.x * s, axis.y * s, axis.z * s, cos(h)) }
  /// The shortest turn between two unit vectors.
  @inlinable public init(from: SIMD3<Float>, to: SIMD3<Float>) {
    let d = dot(from, to)
    if d >= 0 { let h = normalize(from + to); self.init(real: dot(from, h), imag: cross(from, h)); return }
    // Two steps keep precision past a right angle. Opposite vectors need any perpendicular axis.
    let sum = from + to
    if dot(sum, sum) < 1e-12 {
      let a = abs(from), e: SIMD3<Float> = a.x <= a.y && a.x <= a.z ? SIMD3<Float>(1, 0, 0) : a.y <= a.z ? SIMD3<Float>(0, 1, 0) : SIMD3<Float>(0, 0, 1)
      self.init(real: 0, imag: normalize(cross(from, e))); return
    }
    let h = normalize(sum), m = normalize(from + h), n = normalize(h + to)
    self = simd_quatf(real: dot(h, n), imag: cross(h, n)) * simd_quatf(real: dot(from, m), imag: cross(from, m))
  }
  @inlinable public init(_ m: simd_float3x3) {
    let (a, b, c) = m.columns, trace = a.x + b.y + c.z
    if trace >= 0 { let r = 2 * (1 + trace).squareRoot(), k = 1 / r; self.init(ix: k * (b.z - c.y), iy: k * (c.x - a.z), iz: k * (a.y - b.x), r: r / 4) }
    else if a.x >= b.y && a.x >= c.z { let r = 2 * (1 - b.y - c.z + a.x).squareRoot(), k = 1 / r; self.init(ix: r / 4, iy: k * (b.x + a.y), iz: k * (c.x + a.z), r: k * (b.z - c.y)) }
    else if b.y >= c.z { let r = 2 * (1 - a.x - c.z + b.y).squareRoot(), k = 1 / r; self.init(ix: k * (b.x + a.y), iy: r / 4, iz: k * (c.y + b.z), r: k * (c.x - a.z)) }
    else { let r = 2 * (1 - a.x - b.y + c.z).squareRoot(), k = 1 / r; self.init(ix: k * (c.x + a.z), iy: k * (c.y + b.z), iz: r / 4, r: k * (a.y - b.x)) }
  }
  @inlinable public init(_ m: simd_float4x4) { self.init(simd_float3x3(SIMD3<Float>(m.columns.0.x, m.columns.0.y, m.columns.0.z), SIMD3<Float>(m.columns.1.x, m.columns.1.y, m.columns.1.z), SIMD3<Float>(m.columns.2.x, m.columns.2.y, m.columns.2.z))) }
  @inlinable @inline(__always) public var real: Float { get { vector.w } set { vector.w = newValue } }
  @inlinable @inline(__always) public var imag: SIMD3<Float> { get { SIMD3<Float>(vector.x, vector.y, vector.z) } set { vector = SIMD4<Float>(newValue.x, newValue.y, newValue.z, vector.w) } }
  @inlinable public var angle: Float { 2 * atan2(simd_length(imag), vector.w) }
  @inlinable public var axis: SIMD3<Float> { normalize(imag) }
  @inlinable @inline(__always) public var conjugate: simd_quatf { simd_quatf(vector: vector * SIMD4<Float>(-1, -1, -1, 1)) }
  @inlinable public var inverse: simd_quatf { simd_quatf(vector: conjugate.vector * (1 / dot(vector, vector))) }
  @inlinable public var length: Float { simd_length(vector) }
  @inlinable public var normalized: simd_quatf { let d = dot(vector, vector); return d == 0 ? simd_quatf(ix: 0, iy: 0, iz: 0, r: 1) : simd_quatf(vector: vector * (1 / d.squareRoot())) }
  @inlinable @inline(__always) public func act(_ v: SIMD3<Float>) -> SIMD3<Float> { let i = imag, t = 2 * cross(i, v); return v + vector.w * t + cross(i, t) }
  @inlinable @inline(__always) public static func * (p: simd_quatf, q: simd_quatf) -> simd_quatf {
    let a = p.vector, b = q.vector
    return simd_quatf(ix: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, iy: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, iz: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, r: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z)
  }
  @inlinable @inline(__always) public static func *= (p: inout simd_quatf, q: simd_quatf) { p = p * q }
  @inlinable @inline(__always) public static func * (p: simd_quatf, k: Float) -> simd_quatf { simd_quatf(vector: p.vector * k) }
  @inlinable @inline(__always) public static func * (k: Float, p: simd_quatf) -> simd_quatf { simd_quatf(vector: p.vector * k) }
  @inlinable @inline(__always) public static func / (p: simd_quatf, k: Float) -> simd_quatf { simd_quatf(vector: p.vector / k) }
  @inlinable @inline(__always) public static func / (p: simd_quatf, q: simd_quatf) -> simd_quatf { p * q.inverse }
  @inlinable @inline(__always) public static func + (p: simd_quatf, q: simd_quatf) -> simd_quatf { simd_quatf(vector: p.vector + q.vector) }
  @inlinable @inline(__always) public static func - (p: simd_quatf, q: simd_quatf) -> simd_quatf { simd_quatf(vector: p.vector - q.vector) }
  @inlinable @inline(__always) public static prefix func - (p: simd_quatf) -> simd_quatf { simd_quatf(vector: -p.vector) }
}
@inlinable @inline(__always) public func simd_act(_ q: simd_quatf, _ v: SIMD3<Float>) -> SIMD3<Float> { q.act(v) }
@inlinable @inline(__always) public func simd_mul(_ p: simd_quatf, _ q: simd_quatf) -> simd_quatf { p * q }
@inlinable @inline(__always) public func simd_dot(_ p: simd_quatf, _ q: simd_quatf) -> Float { dot(p.vector, q.vector) }
@inlinable @inline(__always) public func dot(_ p: simd_quatf, _ q: simd_quatf) -> Float { dot(p.vector, q.vector) }
@inlinable @inline(__always) public func simd_normalize(_ q: simd_quatf) -> simd_quatf { q.normalized }
@inlinable @inline(__always) public func simd_negate(_ q: simd_quatf) -> simd_quatf { -q }
@inlinable @inline(__always) public func simd_inverse(_ q: simd_quatf) -> simd_quatf { q.inverse }
@inlinable @inline(__always) public func simd_conjugate(_ q: simd_quatf) -> simd_quatf { q.conjugate }
@inlinable @inline(__always) public func simd_length(_ q: simd_quatf) -> Float { q.length }
@inlinable func sinc(_ x: Float) -> Float { x == 0 ? 1 : sin(x) / x }
/// Along the shorter arc, normalized, like Apple's.
@inlinable public func simd_slerp(_ a: simd_quatf, _ b: simd_quatf, _ t: Float) -> simd_quatf { dot(a, b) >= 0 ? slerpInternal(a, b, t) : slerpInternal(a, -b, t) }
@inlinable public func simd_slerp_longest(_ a: simd_quatf, _ b: simd_quatf, _ t: Float) -> simd_quatf { dot(a, b) >= 0 ? slerpInternal(a, -b, t) : slerpInternal(a, b, t) }
@inlinable func slerpInternal(_ a: simd_quatf, _ b: simd_quatf, _ t: Float) -> simd_quatf {
  let s = 1 - t, angle = 2 * atan2(simd_length(a.vector - b.vector), simd_length(a.vector + b.vector)), r = 1 / sinc(angle)
  return simd_quatf(vector: sinc(s * angle) * r * s * a.vector + sinc(t * angle) * r * t * b.vector).normalized
}
extension simd_float3x3 {
  @inlinable public init(_ q: simd_quatf) {
    let v = q.vector
    self.init(SIMD3<Float>(1 - 2 * (v.y * v.y + v.z * v.z), 2 * (v.x * v.y + v.z * v.w), 2 * (v.x * v.z - v.y * v.w)),
              SIMD3<Float>(2 * (v.x * v.y - v.z * v.w), 1 - 2 * (v.z * v.z + v.x * v.x), 2 * (v.y * v.z + v.x * v.w)),
              SIMD3<Float>(2 * (v.z * v.x + v.y * v.w), 2 * (v.y * v.z - v.x * v.w), 1 - 2 * (v.y * v.y + v.x * v.x)))
  }
}
extension simd_float4x4 {
  @inlinable public init(_ q: simd_quatf) { let m = simd_float3x3(q); self.init(SIMD4<Float>(m.columns.0, 0), SIMD4<Float>(m.columns.1, 0), SIMD4<Float>(m.columns.2, 0), SIMD4<Float>(0, 0, 0, 1)) }
}
@frozen public struct simd_double2x2: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD2<Double>, SIMD2<Double>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD2<Double>, SIMD2<Double>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD2<Double>, _ c1: SIMD2<Double>) { columns = (c0, c1) }
  @inlinable public init(_ c: [SIMD2<Double>]) { precondition(c.count == 2); columns = (c[0], c[1]) }
  @inlinable public init(rows r: [SIMD2<Double>]) { precondition(r.count == 2); columns = (SIMD2<Double>(r[0].x, r[1].x), SIMD2<Double>(r[0].y, r[1].y)) }
  @inlinable @inline(__always) public init(_ s: Double) { self.init(diagonal: SIMD2<Double>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD2<Double>) { columns = (SIMD2<Double>(d.x, 0), SIMD2<Double>(0, d.y)) }
  @inlinable public subscript(column: Int) -> SIMD2<Double> {
    @inline(__always) get { switch column { case 0: return columns.0; default: return columns.1 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; default: columns.1 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Double { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_double2x2 { simd_double2x2(SIMD2<Double>(columns.0.x, columns.1.x), SIMD2<Double>(columns.0.y, columns.1.y)) }
  @inlinable public static func == (a: simd_double2x2, b: simd_double2x2) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 }
  @inlinable @inline(__always) public static func + (a: simd_double2x2, b: simd_double2x2) -> simd_double2x2 { simd_double2x2(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1) }
  @inlinable @inline(__always) public static func - (a: simd_double2x2, b: simd_double2x2) -> simd_double2x2 { simd_double2x2(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1) }
  @inlinable @inline(__always) public static prefix func - (a: simd_double2x2) -> simd_double2x2 { simd_double2x2(-a.columns.0, -a.columns.1) }
  @inlinable @inline(__always) public static func * (a: simd_double2x2, b: Double) -> simd_double2x2 { simd_double2x2(a.columns.0 * b, a.columns.1 * b) }
  @inlinable @inline(__always) public static func * (a: Double, b: simd_double2x2) -> simd_double2x2 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_double2x2, v: SIMD2<Double>) -> SIMD2<Double> { a.columns.0 * v.x + a.columns.1 * v.y }
  @inlinable @inline(__always) public static func * (v: SIMD2<Double>, a: simd_double2x2) -> SIMD2<Double> { SIMD2<Double>(dot(v, a.columns.0), dot(v, a.columns.1)) }
  @inlinable @inline(__always) public static func * (a: simd_double2x2, b: simd_double2x2) -> simd_double2x2 { simd_double2x2(a * b.columns.0, a * b.columns.1) }
  @inlinable @inline(__always) public static func *= (a: inout simd_double2x2, b: simd_double2x2) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_double2x2, b: Double) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_double2x2, b: simd_double2x2) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_double2x2, b: simd_double2x2) { a = a - b }
  public var debugDescription: String { "simd_double2x2(\(columns.0), \(columns.1))" }
  @inlinable public var determinant: Double { columns.0.x * columns.1.y - columns.0.y * columns.1.x }
  @inlinable public var inverse: simd_double2x2 { let k = 1 / determinant; return simd_double2x2(SIMD2<Double>(columns.1.y, -columns.0.y) * k, SIMD2<Double>(-columns.1.x, columns.0.x) * k) }
}
public typealias double2x2 = simd_double2x2
public typealias matrix_double2x2 = simd_double2x2
public let matrix_identity_double2x2 = simd_double2x2(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_double2x2, _ b: simd_double2x2) -> simd_double2x2 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_double2x2, _ b: SIMD2<Double>) -> SIMD2<Double> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_double2x2) -> simd_double2x2 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_double2x2) -> simd_double2x2 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_double2x2) -> Double { a.determinant }
@frozen public struct simd_double3x3: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD3<Double>, _ c1: SIMD3<Double>, _ c2: SIMD3<Double>) { columns = (c0, c1, c2) }
  @inlinable public init(_ c: [SIMD3<Double>]) { precondition(c.count == 3); columns = (c[0], c[1], c[2]) }
  @inlinable public init(rows r: [SIMD3<Double>]) { precondition(r.count == 3); columns = (SIMD3<Double>(r[0].x, r[1].x, r[2].x), SIMD3<Double>(r[0].y, r[1].y, r[2].y), SIMD3<Double>(r[0].z, r[1].z, r[2].z)) }
  @inlinable @inline(__always) public init(_ s: Double) { self.init(diagonal: SIMD3<Double>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD3<Double>) { columns = (SIMD3<Double>(d.x, 0, 0), SIMD3<Double>(0, d.y, 0), SIMD3<Double>(0, 0, d.z)) }
  @inlinable public subscript(column: Int) -> SIMD3<Double> {
    @inline(__always) get { switch column { case 0: return columns.0; case 1: return columns.1; default: return columns.2 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; case 1: columns.1 = newValue; default: columns.2 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Double { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_double3x3 { simd_double3x3(SIMD3<Double>(columns.0.x, columns.1.x, columns.2.x), SIMD3<Double>(columns.0.y, columns.1.y, columns.2.y), SIMD3<Double>(columns.0.z, columns.1.z, columns.2.z)) }
  @inlinable public static func == (a: simd_double3x3, b: simd_double3x3) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 && a.columns.2 == b.columns.2 }
  @inlinable @inline(__always) public static func + (a: simd_double3x3, b: simd_double3x3) -> simd_double3x3 { simd_double3x3(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1, a.columns.2 + b.columns.2) }
  @inlinable @inline(__always) public static func - (a: simd_double3x3, b: simd_double3x3) -> simd_double3x3 { simd_double3x3(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1, a.columns.2 - b.columns.2) }
  @inlinable @inline(__always) public static prefix func - (a: simd_double3x3) -> simd_double3x3 { simd_double3x3(-a.columns.0, -a.columns.1, -a.columns.2) }
  @inlinable @inline(__always) public static func * (a: simd_double3x3, b: Double) -> simd_double3x3 { simd_double3x3(a.columns.0 * b, a.columns.1 * b, a.columns.2 * b) }
  @inlinable @inline(__always) public static func * (a: Double, b: simd_double3x3) -> simd_double3x3 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_double3x3, v: SIMD3<Double>) -> SIMD3<Double> { a.columns.0 * v.x + a.columns.1 * v.y + a.columns.2 * v.z }
  @inlinable @inline(__always) public static func * (v: SIMD3<Double>, a: simd_double3x3) -> SIMD3<Double> { SIMD3<Double>(dot(v, a.columns.0), dot(v, a.columns.1), dot(v, a.columns.2)) }
  @inlinable @inline(__always) public static func * (a: simd_double3x3, b: simd_double3x3) -> simd_double3x3 { simd_double3x3(a * b.columns.0, a * b.columns.1, a * b.columns.2) }
  @inlinable @inline(__always) public static func *= (a: inout simd_double3x3, b: simd_double3x3) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_double3x3, b: Double) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_double3x3, b: simd_double3x3) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_double3x3, b: simd_double3x3) { a = a - b }
  public var debugDescription: String { "simd_double3x3(\(columns.0), \(columns.1), \(columns.2))" }
  @inlinable public var determinant: Double { dot(columns.0, cross(columns.1, columns.2)) }
  @inlinable public var inverse: simd_double3x3 {
    let a = cross(columns.1, columns.2), b = cross(columns.2, columns.0), c = cross(columns.0, columns.1), k = 1 / dot(columns.0, a)
    return simd_double3x3(a * k, b * k, c * k).transpose
  }
}
public typealias double3x3 = simd_double3x3
public typealias matrix_double3x3 = simd_double3x3
public let matrix_identity_double3x3 = simd_double3x3(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_double3x3, _ b: simd_double3x3) -> simd_double3x3 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_double3x3, _ b: SIMD3<Double>) -> SIMD3<Double> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_double3x3) -> simd_double3x3 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_double3x3) -> simd_double3x3 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_double3x3) -> Double { a.determinant }
@frozen public struct simd_double4x4: Equatable, Sendable, CustomDebugStringConvertible {
  public var columns: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>, SIMD4<Double>)
  @inlinable @inline(__always) public init() { columns = (.zero, .zero, .zero, .zero) }
  @inlinable @inline(__always) public init(columns: (SIMD4<Double>, SIMD4<Double>, SIMD4<Double>, SIMD4<Double>)) { self.columns = columns }
  @inlinable @inline(__always) public init(_ c0: SIMD4<Double>, _ c1: SIMD4<Double>, _ c2: SIMD4<Double>, _ c3: SIMD4<Double>) { columns = (c0, c1, c2, c3) }
  @inlinable public init(_ c: [SIMD4<Double>]) { precondition(c.count == 4); columns = (c[0], c[1], c[2], c[3]) }
  @inlinable public init(rows r: [SIMD4<Double>]) { precondition(r.count == 4); columns = (SIMD4<Double>(r[0].x, r[1].x, r[2].x, r[3].x), SIMD4<Double>(r[0].y, r[1].y, r[2].y, r[3].y), SIMD4<Double>(r[0].z, r[1].z, r[2].z, r[3].z), SIMD4<Double>(r[0].w, r[1].w, r[2].w, r[3].w)) }
  @inlinable @inline(__always) public init(_ s: Double) { self.init(diagonal: SIMD4<Double>(repeating: s)) }
  @inlinable @inline(__always) public init(diagonal d: SIMD4<Double>) { columns = (SIMD4<Double>(d.x, 0, 0, 0), SIMD4<Double>(0, d.y, 0, 0), SIMD4<Double>(0, 0, d.z, 0), SIMD4<Double>(0, 0, 0, d.w)) }
  @inlinable public subscript(column: Int) -> SIMD4<Double> {
    @inline(__always) get { switch column { case 0: return columns.0; case 1: return columns.1; case 2: return columns.2; default: return columns.3 } }
    @inline(__always) set { switch column { case 0: columns.0 = newValue; case 1: columns.1 = newValue; case 2: columns.2 = newValue; default: columns.3 = newValue } }
  }
  @inlinable public subscript(column: Int, row: Int) -> Double { get { self[column][row] } set { self[column][row] = newValue } }
  @inlinable @inline(__always) public var transpose: simd_double4x4 { simd_double4x4(SIMD4<Double>(columns.0.x, columns.1.x, columns.2.x, columns.3.x), SIMD4<Double>(columns.0.y, columns.1.y, columns.2.y, columns.3.y), SIMD4<Double>(columns.0.z, columns.1.z, columns.2.z, columns.3.z), SIMD4<Double>(columns.0.w, columns.1.w, columns.2.w, columns.3.w)) }
  @inlinable public static func == (a: simd_double4x4, b: simd_double4x4) -> Bool { a.columns.0 == b.columns.0 && a.columns.1 == b.columns.1 && a.columns.2 == b.columns.2 && a.columns.3 == b.columns.3 }
  @inlinable @inline(__always) public static func + (a: simd_double4x4, b: simd_double4x4) -> simd_double4x4 { simd_double4x4(a.columns.0 + b.columns.0, a.columns.1 + b.columns.1, a.columns.2 + b.columns.2, a.columns.3 + b.columns.3) }
  @inlinable @inline(__always) public static func - (a: simd_double4x4, b: simd_double4x4) -> simd_double4x4 { simd_double4x4(a.columns.0 - b.columns.0, a.columns.1 - b.columns.1, a.columns.2 - b.columns.2, a.columns.3 - b.columns.3) }
  @inlinable @inline(__always) public static prefix func - (a: simd_double4x4) -> simd_double4x4 { simd_double4x4(-a.columns.0, -a.columns.1, -a.columns.2, -a.columns.3) }
  @inlinable @inline(__always) public static func * (a: simd_double4x4, b: Double) -> simd_double4x4 { simd_double4x4(a.columns.0 * b, a.columns.1 * b, a.columns.2 * b, a.columns.3 * b) }
  @inlinable @inline(__always) public static func * (a: Double, b: simd_double4x4) -> simd_double4x4 { b * a }
  @inlinable @inline(__always) public static func * (a: simd_double4x4, v: SIMD4<Double>) -> SIMD4<Double> { a.columns.0 * v.x + a.columns.1 * v.y + a.columns.2 * v.z + a.columns.3 * v.w }
  @inlinable @inline(__always) public static func * (v: SIMD4<Double>, a: simd_double4x4) -> SIMD4<Double> { SIMD4<Double>(dot(v, a.columns.0), dot(v, a.columns.1), dot(v, a.columns.2), dot(v, a.columns.3)) }
  @inlinable @inline(__always) public static func * (a: simd_double4x4, b: simd_double4x4) -> simd_double4x4 { simd_double4x4(a * b.columns.0, a * b.columns.1, a * b.columns.2, a * b.columns.3) }
  @inlinable @inline(__always) public static func *= (a: inout simd_double4x4, b: simd_double4x4) { a = a * b }
  @inlinable @inline(__always) public static func *= (a: inout simd_double4x4, b: Double) { a = a * b }
  @inlinable @inline(__always) public static func += (a: inout simd_double4x4, b: simd_double4x4) { a = a + b }
  @inlinable @inline(__always) public static func -= (a: inout simd_double4x4, b: simd_double4x4) { a = a - b }
  public var debugDescription: String { "simd_double4x4(\(columns.0), \(columns.1), \(columns.2), \(columns.3))" }
  @inlinable public var determinant: Double { adjugate.1 }
  @inlinable public var inverse: simd_double4x4 { let (m, d) = adjugate; return m * (1 / d) }
  @usableFromInline var adjugate: (simd_double4x4, Double) {
    let (a, b, c, d) = columns
    let s0 = a.x * b.y - a.y * b.x, s1 = a.x * b.z - a.z * b.x, s2 = a.x * b.w - a.w * b.x, s3 = a.y * b.z - a.z * b.y, s4 = a.y * b.w - a.w * b.y, s5 = a.z * b.w - a.w * b.z
    let c5 = c.z * d.w - c.w * d.z, c4 = c.y * d.w - c.w * d.y, c3 = c.y * d.z - c.z * d.y, c2 = c.x * d.w - c.w * d.x, c1 = c.x * d.z - c.z * d.x, c0 = c.x * d.y - c.y * d.x
    let det: Double = s0 * c5 - s1 * c4 + s2 * c3 + s3 * c2 - s4 * c1 + s5 * c0
    let m0 = SIMD4<Double>(b.y * c5 - b.z * c4 + b.w * c3, -a.y * c5 + a.z * c4 - a.w * c3, d.y * s5 - d.z * s4 + d.w * s3, -c.y * s5 + c.z * s4 - c.w * s3)
    let m1 = SIMD4<Double>(-b.x * c5 + b.z * c2 - b.w * c1, a.x * c5 - a.z * c2 + a.w * c1, -d.x * s5 + d.z * s2 - d.w * s1, c.x * s5 - c.z * s2 + c.w * s1)
    let m2 = SIMD4<Double>(b.x * c4 - b.y * c2 + b.w * c0, -a.x * c4 + a.y * c2 - a.w * c0, d.x * s4 - d.y * s2 + d.w * s0, -c.x * s4 + c.y * s2 - c.w * s0)
    let m3 = SIMD4<Double>(-b.x * c3 + b.y * c1 - b.z * c0, a.x * c3 - a.y * c1 + a.z * c0, -d.x * s3 + d.y * s1 - d.z * s0, c.x * s3 - c.y * s1 + c.z * s0)
    return (simd_double4x4(m0, m1, m2, m3), det)
  }
}
public typealias double4x4 = simd_double4x4
public typealias matrix_double4x4 = simd_double4x4
public let matrix_identity_double4x4 = simd_double4x4(1)
@inlinable @inline(__always) public func simd_mul(_ a: simd_double4x4, _ b: simd_double4x4) -> simd_double4x4 { a * b }
@inlinable @inline(__always) public func simd_mul(_ a: simd_double4x4, _ b: SIMD4<Double>) -> SIMD4<Double> { a * b }
@inlinable @inline(__always) public func simd_inverse(_ a: simd_double4x4) -> simd_double4x4 { a.inverse }
@inlinable @inline(__always) public func simd_transpose(_ a: simd_double4x4) -> simd_double4x4 { a.transpose }
@inlinable @inline(__always) public func simd_determinant(_ a: simd_double4x4) -> Double { a.determinant }
@frozen public struct simd_quatd: Equatable, Sendable {
  public var vector: SIMD4<Double>
  @inlinable @inline(__always) public init() { vector = .zero }
  @inlinable @inline(__always) public init(vector: SIMD4<Double>) { self.vector = vector }
  @inlinable @inline(__always) public init(ix: Double, iy: Double, iz: Double, r: Double) { vector = SIMD4<Double>(ix, iy, iz, r) }
  @inlinable @inline(__always) public init(real: Double, imag: SIMD3<Double>) { vector = SIMD4<Double>(imag.x, imag.y, imag.z, real) }
  @inlinable @inline(__always) public init(angle: Double, axis: SIMD3<Double>) { let h = angle * 0.5, s = sin(h); vector = SIMD4<Double>(axis.x * s, axis.y * s, axis.z * s, cos(h)) }
  /// The shortest turn between two unit vectors.
  @inlinable public init(from: SIMD3<Double>, to: SIMD3<Double>) {
    let d = dot(from, to)
    if d >= 0 { let h = normalize(from + to); self.init(real: dot(from, h), imag: cross(from, h)); return }
    // Two steps keep precision past a right angle. Opposite vectors need any perpendicular axis.
    let sum = from + to
    if dot(sum, sum) < 1e-12 {
      let a = abs(from), e: SIMD3<Double> = a.x <= a.y && a.x <= a.z ? SIMD3<Double>(1, 0, 0) : a.y <= a.z ? SIMD3<Double>(0, 1, 0) : SIMD3<Double>(0, 0, 1)
      self.init(real: 0, imag: normalize(cross(from, e))); return
    }
    let h = normalize(sum), m = normalize(from + h), n = normalize(h + to)
    self = simd_quatd(real: dot(h, n), imag: cross(h, n)) * simd_quatd(real: dot(from, m), imag: cross(from, m))
  }
  @inlinable public init(_ m: simd_double3x3) {
    let (a, b, c) = m.columns, trace = a.x + b.y + c.z
    if trace >= 0 { let r = 2 * (1 + trace).squareRoot(), k = 1 / r; self.init(ix: k * (b.z - c.y), iy: k * (c.x - a.z), iz: k * (a.y - b.x), r: r / 4) }
    else if a.x >= b.y && a.x >= c.z { let r = 2 * (1 - b.y - c.z + a.x).squareRoot(), k = 1 / r; self.init(ix: r / 4, iy: k * (b.x + a.y), iz: k * (c.x + a.z), r: k * (b.z - c.y)) }
    else if b.y >= c.z { let r = 2 * (1 - a.x - c.z + b.y).squareRoot(), k = 1 / r; self.init(ix: k * (b.x + a.y), iy: r / 4, iz: k * (c.y + b.z), r: k * (c.x - a.z)) }
    else { let r = 2 * (1 - a.x - b.y + c.z).squareRoot(), k = 1 / r; self.init(ix: k * (c.x + a.z), iy: k * (c.y + b.z), iz: r / 4, r: k * (a.y - b.x)) }
  }
  @inlinable public init(_ m: simd_double4x4) { self.init(simd_double3x3(SIMD3<Double>(m.columns.0.x, m.columns.0.y, m.columns.0.z), SIMD3<Double>(m.columns.1.x, m.columns.1.y, m.columns.1.z), SIMD3<Double>(m.columns.2.x, m.columns.2.y, m.columns.2.z))) }
  @inlinable @inline(__always) public var real: Double { get { vector.w } set { vector.w = newValue } }
  @inlinable @inline(__always) public var imag: SIMD3<Double> { get { SIMD3<Double>(vector.x, vector.y, vector.z) } set { vector = SIMD4<Double>(newValue.x, newValue.y, newValue.z, vector.w) } }
  @inlinable public var angle: Double { 2 * atan2(simd_length(imag), vector.w) }
  @inlinable public var axis: SIMD3<Double> { normalize(imag) }
  @inlinable @inline(__always) public var conjugate: simd_quatd { simd_quatd(vector: vector * SIMD4<Double>(-1, -1, -1, 1)) }
  @inlinable public var inverse: simd_quatd { simd_quatd(vector: conjugate.vector * (1 / dot(vector, vector))) }
  @inlinable public var length: Double { simd_length(vector) }
  @inlinable public var normalized: simd_quatd { let d = dot(vector, vector); return d == 0 ? simd_quatd(ix: 0, iy: 0, iz: 0, r: 1) : simd_quatd(vector: vector * (1 / d.squareRoot())) }
  @inlinable @inline(__always) public func act(_ v: SIMD3<Double>) -> SIMD3<Double> { let i = imag, t = 2 * cross(i, v); return v + vector.w * t + cross(i, t) }
  @inlinable @inline(__always) public static func * (p: simd_quatd, q: simd_quatd) -> simd_quatd {
    let a = p.vector, b = q.vector
    return simd_quatd(ix: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y, iy: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, iz: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w, r: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z)
  }
  @inlinable @inline(__always) public static func *= (p: inout simd_quatd, q: simd_quatd) { p = p * q }
  @inlinable @inline(__always) public static func * (p: simd_quatd, k: Double) -> simd_quatd { simd_quatd(vector: p.vector * k) }
  @inlinable @inline(__always) public static func * (k: Double, p: simd_quatd) -> simd_quatd { simd_quatd(vector: p.vector * k) }
  @inlinable @inline(__always) public static func / (p: simd_quatd, k: Double) -> simd_quatd { simd_quatd(vector: p.vector / k) }
  @inlinable @inline(__always) public static func / (p: simd_quatd, q: simd_quatd) -> simd_quatd { p * q.inverse }
  @inlinable @inline(__always) public static func + (p: simd_quatd, q: simd_quatd) -> simd_quatd { simd_quatd(vector: p.vector + q.vector) }
  @inlinable @inline(__always) public static func - (p: simd_quatd, q: simd_quatd) -> simd_quatd { simd_quatd(vector: p.vector - q.vector) }
  @inlinable @inline(__always) public static prefix func - (p: simd_quatd) -> simd_quatd { simd_quatd(vector: -p.vector) }
}
@inlinable @inline(__always) public func simd_act(_ q: simd_quatd, _ v: SIMD3<Double>) -> SIMD3<Double> { q.act(v) }
@inlinable @inline(__always) public func simd_mul(_ p: simd_quatd, _ q: simd_quatd) -> simd_quatd { p * q }
@inlinable @inline(__always) public func simd_dot(_ p: simd_quatd, _ q: simd_quatd) -> Double { dot(p.vector, q.vector) }
@inlinable @inline(__always) public func dot(_ p: simd_quatd, _ q: simd_quatd) -> Double { dot(p.vector, q.vector) }
@inlinable @inline(__always) public func simd_normalize(_ q: simd_quatd) -> simd_quatd { q.normalized }
@inlinable @inline(__always) public func simd_negate(_ q: simd_quatd) -> simd_quatd { -q }
@inlinable @inline(__always) public func simd_inverse(_ q: simd_quatd) -> simd_quatd { q.inverse }
@inlinable @inline(__always) public func simd_conjugate(_ q: simd_quatd) -> simd_quatd { q.conjugate }
@inlinable @inline(__always) public func simd_length(_ q: simd_quatd) -> Double { q.length }
@inlinable func sinc(_ x: Double) -> Double { x == 0 ? 1 : sin(x) / x }
/// Along the shorter arc, normalized, like Apple's.
@inlinable public func simd_slerp(_ a: simd_quatd, _ b: simd_quatd, _ t: Double) -> simd_quatd { dot(a, b) >= 0 ? slerpInternal(a, b, t) : slerpInternal(a, -b, t) }
@inlinable public func simd_slerp_longest(_ a: simd_quatd, _ b: simd_quatd, _ t: Double) -> simd_quatd { dot(a, b) >= 0 ? slerpInternal(a, -b, t) : slerpInternal(a, b, t) }
@inlinable func slerpInternal(_ a: simd_quatd, _ b: simd_quatd, _ t: Double) -> simd_quatd {
  let s = 1 - t, angle = 2 * atan2(simd_length(a.vector - b.vector), simd_length(a.vector + b.vector)), r = 1 / sinc(angle)
  return simd_quatd(vector: sinc(s * angle) * r * s * a.vector + sinc(t * angle) * r * t * b.vector).normalized
}
extension simd_double3x3 {
  @inlinable public init(_ q: simd_quatd) {
    let v = q.vector
    self.init(SIMD3<Double>(1 - 2 * (v.y * v.y + v.z * v.z), 2 * (v.x * v.y + v.z * v.w), 2 * (v.x * v.z - v.y * v.w)),
              SIMD3<Double>(2 * (v.x * v.y - v.z * v.w), 1 - 2 * (v.z * v.z + v.x * v.x), 2 * (v.y * v.z + v.x * v.w)),
              SIMD3<Double>(2 * (v.z * v.x + v.y * v.w), 2 * (v.y * v.z - v.x * v.w), 1 - 2 * (v.y * v.y + v.x * v.x)))
  }
}
extension simd_double4x4 {
  @inlinable public init(_ q: simd_quatd) { let m = simd_double3x3(q); self.init(SIMD4<Double>(m.columns.0, 0), SIMD4<Double>(m.columns.1, 0), SIMD4<Double>(m.columns.2, 0), SIMD4<Double>(0, 0, 0, 1)) }
}
@inlinable @inline(__always) public func all(_ x: SIMD2<Int32>) -> Bool { x.x < 0 && x.y < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD2<Int32>) -> Bool { x.x < 0 || x.y < 0 }
@inlinable @inline(__always) public func all(_ x: SIMD2<Int64>) -> Bool { x.x < 0 && x.y < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD2<Int64>) -> Bool { x.x < 0 || x.y < 0 }
@inlinable @inline(__always) public func all(_ x: SIMD3<Int32>) -> Bool { x.x < 0 && x.y < 0 && x.z < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD3<Int32>) -> Bool { x.x < 0 || x.y < 0 || x.z < 0 }
@inlinable @inline(__always) public func all(_ x: SIMD3<Int64>) -> Bool { x.x < 0 && x.y < 0 && x.z < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD3<Int64>) -> Bool { x.x < 0 || x.y < 0 || x.z < 0 }
@inlinable @inline(__always) public func all(_ x: SIMD4<Int32>) -> Bool { x.x < 0 && x.y < 0 && x.z < 0 && x.w < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD4<Int32>) -> Bool { x.x < 0 || x.y < 0 || x.z < 0 || x.w < 0 }
@inlinable @inline(__always) public func all(_ x: SIMD4<Int64>) -> Bool { x.x < 0 && x.y < 0 && x.z < 0 && x.w < 0 }
@inlinable @inline(__always) public func any(_ x: SIMD4<Int64>) -> Bool { x.x < 0 || x.y < 0 || x.z < 0 || x.w < 0 }

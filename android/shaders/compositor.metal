// Puts the interface's layers on the window. Colors stay in the screen's own encoding, as Core Animation blends them.
#include <metal_stdlib>
using namespace metal;

struct LayerQuad { float4 corners[4]; float4 color; };   // xy on screen, zw in the picture
struct LayerPoint { float4 position [[position]]; float2 uv; };

vertex LayerPoint layerCorner(uint id [[vertex_id]], constant LayerQuad &q [[buffer(0)]]) {
    LayerPoint out;
    out.position = float4(q.corners[id].xy, 0, 1);
    out.uv = q.corners[id].zw;
    return out;
}
// A picture with its colors already multiplied by its alpha.
fragment float4 layerPicture(LayerPoint in [[stage_in]], texture2d<float> t [[texture(0)]], constant LayerQuad &q [[buffer(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    return t.sample(smooth, in.uv) * q.color;
}
fragment float4 layerPixels(LayerPoint in [[stage_in]], texture2d<float> t [[texture(0)]], constant LayerQuad &q [[buffer(0)]]) {
    constexpr sampler sharp(filter::nearest, address::clamp_to_edge);
    return t.sample(sharp, in.uv) * q.color;
}
fragment float4 layerColor(LayerPoint in [[stage_in]], constant LayerQuad &q [[buffer(0)]]) {
    return q.color;
}
// The 3D scene arrives as linear light.
fragment float4 layerScene(LayerPoint in [[stage_in]], texture2d<float> t [[texture(0)]], constant LayerQuad &q [[buffer(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float3 c = saturate(t.sample(smooth, in.uv).rgb);
    c = select(1.055 * pow(c, 1.0 / 2.4) - 0.055, c * 12.92, c <= 0.0031308);
    return float4(c, 1) * q.color;
}
// The same with holes in it, such as a control stick drawn over the game.
fragment float4 layerGlass(LayerPoint in [[stage_in]], texture2d<float> t [[texture(0)]], constant LayerQuad &q [[buffer(0)]]) {
    constexpr sampler smooth(filter::linear, address::clamp_to_edge);
    float4 s = saturate(t.sample(smooth, in.uv));
    float3 c = select(1.055 * pow(s.rgb, 1.0 / 2.4) - 0.055, s.rgb * 12.92, s.rgb <= 0.0031308);
    return float4(c, s.a) * q.color;
}

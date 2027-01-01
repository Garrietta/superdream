// Draws one of the game's battle arenas with its own geometry, textures and shaders, straight through the
// Vulkan layer. Usage: arena shaders.bin folder name dojoCode out.ppm [eye xyz] [focus xyz] [lens] [time]
#include "gpu.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>
struct V3 { float x, y, z; };
static V3 operator-(V3 a, V3 b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
static V3 operator+(V3 a, V3 b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
static float dot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static V3 cross(V3 a, V3 b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static V3 norm(V3 a) { float l = std::sqrt(dot(a, a)); return {a.x / l, a.y / l, a.z / l}; }
struct M { float m[4][4]; };   // Rows here, columns when sent
static M mul(const M &a, const M &b) { M r{}; for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) for (int k = 0; k < 4; k++) r.m[i][j] += a.m[i][k] * b.m[k][j]; return r; }
static M look(V3 eye, V3 at) { V3 z = norm(eye - at), x = norm(cross({0, 1, 0}, z)), y = cross(z, x); return {{{x.x, x.y, x.z, -dot(x, eye)}, {y.x, y.y, y.z, -dot(y, eye)}, {z.x, z.y, z.z, -dot(z, eye)}, {0, 0, 0, 1}}}; }
static void put(float *to, const M &a) { for (int c = 0; c < 4; c++) for (int r = 0; r < 4; r++) to[c * 4 + r] = a.m[r][c]; }
static std::vector<char> file(const std::string &p) { std::ifstream f(p, std::ios::binary); return {std::istreambuf_iterator<char>(f), {}}; }
struct Chunk { uint32_t vertex, stride, start, count, material, tex, actor, poses; };
struct Draw { float pose[4]; uint32_t flags[4]; float motion[4], action[4], expression[4]; };
int main(int argc, char **argv) {
  std::string dir = argv[2], name = argv[3]; auto blob = file(argv[1]); auto num = [&](int i, float d) { return argc > i ? float(atof(argv[i])) : d; };
  RvDevice *d = rvDeviceCreate(blob.data(), blob.size(), nullptr, getenv("CHECK") != nullptr); if (!d) { fprintf(stderr, "FAILED %s\n", rvDeviceError()); return 1; }
  std::ifstream in(dir + "/" + name + ".scene"); uint32_t n, texs; in >> n >> texs; std::vector<Chunk> chunks(n); for (auto &c : chunks) in >> c.vertex >> c.stride >> c.start >> c.count >> c.material >> c.tex >> c.actor >> c.poses;
  auto mesh = file(dir + "/x/" + name + "_scene.bin"); RvBuffer *vb = rvBufferCreate(d, mesh.data(), mesh.size());
  std::vector<RvTexture *> maps{nullptr}; for (uint32_t i = 1; i < texs; i++) { auto t = file(dir + "/" + name + ".t" + std::to_string(i)); uint32_t h[3]; memcpy(h, t.data(), 12); RvTextureDesc q{RvTex2D, RvRGBA8UnormSrgb, h[0], h[1], 1, h[2], 1, 1, RvUsageRead, false}; auto *x = rvTextureCreate(d, &q); rvTextureReplace(x, 0, 0, 0, h[0], h[1], 1, 0, 0, t.data() + 12, h[0] * 4, 0); maps.push_back(x); }
  const uint32_t W = 1280, H = 800, S = 2048;
  auto tex = [&](uint32_t type, uint32_t f, uint32_t w, uint32_t h, uint32_t s, uint32_t u, bool lazy) { RvTextureDesc q{type, f, w, h, 1, 1, 1, s, u, lazy}; return rvTextureCreate(d, &q); };
  RvTexture *out = tex(RvTex2D, RvBGRA8UnormSrgb, W, H, 1, RvUsageRead | RvUsageTarget, false), *ms = tex(RvTex2DMultisample, RvBGRA8UnormSrgb, W, H, 4, RvUsageTarget, true);
  const uint32_t sun = getenv("D16") ? RvDepth16 : RvDepth32Float;
  RvTexture *depth = tex(RvTex2DMultisample, RvDepth32Float, W, H, 4, RvUsageTarget, true), *shadow = tex(RvTex2D, sun, S, S, 1, RvUsageRead | RvUsageTarget, false);
  RvConstant cut[] = {{0, 0, 1}, {1, 1, ~0u}}; RvPipelineDesc pd{}; pd.vertex = "fieldVertex"; pd.fragment = "shade"; pd.fragmentConstants = cut; pd.fragmentConstantCount = 2; pd.colorCount = 1; pd.samples = 4; pd.depthFormat = RvDepth32Float; pd.colors[0] = {RvBGRA8UnormSrgb, 15, false, 0, 0, 1, 0, 1, 0};
  RvPipeline *shade = rvPipelineCreate(d, &pd); pd.fragment = "castShadow"; pd.colorCount = 0; pd.samples = 1; pd.depthFormat = sun; RvPipeline *cast = rvPipelineCreate(d, &pd); if (!shade || !cast) { fprintf(stderr, "FAILED %s\n", rvDeviceError()); return 1; }
  V3 eye{num(6, 4.2f), num(7, 2.6f), num(8, 21.5f)}, at{num(9, 10.8f), num(10, 1.1f), num(11, 14.2f)}; float lens = num(12, 1.7f), aspect = float(W) / H, near = .1f, far = 200, time = num(13, 3);
  M proj{{{lens / aspect, 0, 0, 0}, {0, lens, 0, 0}, {0, 0, far / (near - far), near * far / (near - far)}, {0, 0, -1, 0}}};
  V3 o{10, 0, 15}; M ortho{{{2 / 17.f, 0, 0, 0}, {0, 2 / 14.f, 0, 0}, {0, 0, -1 / 40.f, 0}, {0, 0, 0, 1}}};
  struct { float clip[16], light[16], player[4], eye[4], contacts[16], source[4], impulse[4], tint[4], tracks[32], fronts[12], direction[4], dojo[4], falls[12], tide[4], bather[4], sea[4]; } f{}; static_assert(sizeof f == 576);
  put(f.clip, mul(proj, look(eye, at))); put(f.light, mul(ortho, look(o + V3{9, 19, -10}, o))); float e[4] = {eye.x, eye.y, eye.z, 2}; memcpy(f.eye, e, 16); f.player[0] = 10; f.player[1] = 15; f.player[2] = time; f.player[3] = aspect; f.dojo[0] = time; f.dojo[3] = num(4, 0); f.sea[0] = 1;
  RvCommands *c = rvCommandsCreate(d); for (size_t i = 1; i < maps.size(); i++) rvBlitMipmaps(c, maps[i]);
  for (int pass = 0; pass < 2; pass++) {
    bool casting = pass == 0; RvPass q{}; q.depth.texture = casting ? shadow : depth; q.depth.load = RvLoadClear; q.depth.store = casting ? RvStoreStore : RvStoreDontCare; q.depth.clear[0] = 1;
    if (!casting) { q.colorCount = 1; auto &a = q.colors[0]; a.texture = ms; a.resolve = out; a.load = RvLoadClear; a.store = RvStoreResolve; a.clear[0] = .55f; a.clear[1] = .75f; a.clear[2] = .89f; }
    rvRenderBegin(c, &q); rvRenderPipeline(c, casting ? cast : shade); rvRenderDepth(c, 1, true); if (casting) rvRenderDepthBias(c, .001f, 1.5f, .01f);
    auto g = f; if (casting) memcpy(g.clip, f.light, 64); rvSetBytes(c, 0, &g, sizeof g, 2); rvSetBytes(c, 1, &g, sizeof g, 2); if (!casting) rvSetTexture(c, 1, shadow, 2);
    for (auto &k : chunks) { if (k.actor) continue; Draw w{}; w.flags[0] = k.material; w.flags[1] = k.tex > 0; w.flags[3] = casting; w.motion[1] = 1; rvSetBytes(c, 0, &w, sizeof w, 3); rvSetBytes(c, 1, &w, sizeof w, 3); rvSetBuffer(c, 0, vb, k.vertex, 0); rvSetBuffer(c, 0, vb, k.vertex, 1); rvSetTexture(c, 1, maps[k.tex], 0); rvDrawIndexed(c, 3, k.count, true, vb, k.start, 1, 0, 0); }
    rvRenderEnd(c);
  }
  rvCommandsOnDone(c, [](void *, double a, double b, bool bad) { fprintf(stderr, "drawn in %.0f ms on the CPU, failed %d\n", (b - a) * 1000, bad); }, nullptr); rvCommandsCommit(c); rvCommandsWait(c);
  std::vector<uint8_t> px(W * H * 4); rvTextureGetBytes(out, px.data(), W * 4, 0, 0, W, H, 0); FILE *w = fopen(argv[5], "wb"); fprintf(w, "P6 %u %u 255\n", W, H); for (size_t i = 0; i < W * H; i++) { uint8_t r[3] = {px[i * 4 + 2], px[i * 4 + 1], px[i * 4]}; fwrite(r, 1, 3, w); } fclose(w); _Exit(0);
}

// Every shader must become a working pipeline, not only valid code.
#include "gpu.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <map>
#include <string>
#include <vector>
int main(int argc, char **argv) {
  std::ifstream f(argv[1], std::ios::binary); std::vector<char> blob{std::istreambuf_iterator<char>(f), {}};
  RvDevice *d = rvDeviceCreate(blob.data(), blob.size(), nullptr, true); if (!d) { fprintf(stderr, "FAILED %s\n", rvDeviceError()); return 1; }
  struct S { int stage; std::map<std::string, int> link; }; std::map<std::string, S> all; const uint8_t *p = (const uint8_t *)blob.data() + 4;
  auto u8 = [&] { return *p++; }; auto u32 = [&] { uint32_t v; memcpy(&v, p, 4); p += 4; return v; }; auto text = [&] { int n = u8(); std::string s((const char *)p, n); p += n; return s; };
  uint32_t version = u32(), ns = u32(), ne = u32(); p += ns * 6;
  while (ne--) { auto n = text(); S s; s.stage = u8(); p += 3; for (int k = 0; k < 2; k++) { int c = u8(); p += c * 2; } if (version > 1) { int c = u8(); p += c * 4; } { int c = u8(); p += c * 2; } for (int c = u8(); c--;) { auto k = text(); s.link[k] = u8(); } uint32_t z = u32(); p += z; all[n] = s; }
  int good = 0, bad = 0, alone = 0;
  for (auto &[n, s] : all) {
    RvPipeline *q = nullptr;
    if (s.stage == 2) q = rvComputePipelineCreate(d, n.c_str(), nullptr, 0);
    else {
      RvPipelineDesc pd{}; pd.samples = 1; pd.depthFormat = RvDepth32Float; std::string v = n;
      if (s.stage == 1) { v.clear(); for (auto &[m, t] : all) if (t.stage == 0) { bool ok = true; for (auto &l : s.link) ok &= t.link.count(l.first) != 0; if (ok && (v.empty() || t.link.size() < all[v].link.size())) v = m; } if (v.empty()) { fprintf(stderr, "no vertex stage feeds %s\n", n.c_str()); alone++; continue; } pd.fragment = n.c_str(); pd.colorCount = 1; pd.colors[0] = {RvRGBA16Float, 15}; }
      pd.vertex = v.c_str(); q = rvPipelineCreate(d, &pd);
    }
    if (getenv("RV_NAMES")) fprintf(stderr, "^ %s\n", n.c_str());
    q ? good++ : bad++; if (q) rvRelease(q);
  }
  fprintf(stderr, "%d pipelines built, %d failed, %d fragments without a partner\n", good, bad, alone); _Exit(bad != 0);
}

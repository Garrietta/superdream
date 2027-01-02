// A small Vulkan 1.3 backend shaped like the Metal calls the renderer makes.
//
// Resources rest in one known layout between passes, so command buffers can be recorded in any
// order. Buffers are passed to shaders by address. Small constants come from a per-frame arena.
#include "gpu.h"
#define VMA_IMPLEMENTATION
#define VMA_STATIC_VULKAN_FUNCTIONS 1
#define VMA_DYNAMIC_VULKAN_FUNCTIONS 0
#if defined(__ANDROID__)
#define VK_USE_PLATFORM_ANDROID_KHR
#include <android/log.h>
#include <android/native_window.h>
#define LOG(...) (__android_log_print(ANDROID_LOG_INFO, "Reverie", __VA_ARGS__), fprintf(stderr, __VA_ARGS__), fputc('\n', stderr))
#else
#define LOG(...) (fprintf(stderr, __VA_ARGS__), fputc('\n', stderr))
#endif
#include <vulkan/vulkan.h>
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Weverything"
#include "vk_mem_alloc.h"
#pragma clang diagnostic pop
#include <algorithm>
#include <array>
#include <atomic>
#include <condition_variable>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

namespace {
thread_local std::string lastError;
bool check(VkResult r, const char *what) {
  if (r == VK_SUCCESS) return true;
  lastError = std::string(what) + " failed (" + std::to_string(r) + ")";
  LOG("%s", lastError.c_str());
  return false;
}
struct Object {
  std::atomic<int> refs{1};
  virtual ~Object() = default;
};
template <class T> T *retain(T *o) { if (o) o->refs.fetch_add(1, std::memory_order_relaxed); return o; }
void release(Object *o) { if (o && o->refs.fetch_sub(1, std::memory_order_acq_rel) == 1) delete o; }
}  // namespace

enum Kind : uint8_t { Tex2, Tex2A, Tex3, Dep2, RwTex2, RwTex2A, RwTex3, RoTex2A, RoTex2, RoDep2, Fetch };
struct Shader {
  int stage;
  uint8_t group[3];
  std::vector<std::pair<uint8_t, uint8_t>> buffers;   // Metal slot, place among the push constants
  std::vector<std::pair<uint8_t, Kind>> textures;     // Bound alone
  struct Pair { uint8_t binding, slot; Kind kind; uint8_t sampler; };
  std::vector<Pair> pairs;                            // Bound together with a sampler
  std::vector<std::pair<uint8_t, uint8_t>> constants; // id, type
  std::unordered_map<std::string, uint32_t> link;     // Stage interface
  const uint32_t *code; size_t words;
};

struct Chunk { RvBuffer *buffer; size_t at; };
struct Recording {   // What a finished command buffer hands to the next
  VkCommandPool pool = VK_NULL_HANDLE; VkCommandBuffer cmd = VK_NULL_HANDLE; VkQueryPool queries = VK_NULL_HANDLE; std::vector<Chunk> arena;
};

struct RvDevice {
  struct Time { double seconds = 0; uint32_t passes = 0, draws = 0; }; std::unordered_map<std::string, Time> times; std::mutex timesLock;
  VkInstance instance = VK_NULL_HANDLE;
  VkPhysicalDevice physical = VK_NULL_HANDLE;
  VkDevice device = VK_NULL_HANDLE;
  VkQueue queue = VK_NULL_HANDLE;
  uint32_t family = 0;
  VmaAllocator memory = VK_NULL_HANDLE;
  VkPhysicalDeviceProperties props{};
  VkPipelineCache cache = VK_NULL_HANDLE;
  std::string cachePath;
  std::vector<uint8_t> blob;
  std::unordered_map<std::string, Shader> shaders;
  std::vector<VkSampler> made;
  VkDescriptorSetLayout samplerLayout = VK_NULL_HANDLE;   // Only for packages of version 1, which keep samplers apart
  VkDescriptorSet samplers = VK_NULL_HANDLE;
  PFN_vkCmdPushDescriptorSetKHR push = nullptr;
  bool lazy = false, astc = false, depthMin = false;
  // Submission
  std::mutex lock;                     // queue, uploads and pools
  VkSemaphore timeline = VK_NULL_HANDLE;
  uint64_t submitted = 0;
  std::deque<RvCommands *> flying;
  std::condition_variable work, finished;
  std::thread waiter;
  bool quit = false;
  std::vector<Recording> idle;
  // Uploads are recorded at once and submitted before the next command buffer.
  RvCommands *upload = nullptr;
  size_t uploadBytes = 0;
  // Stand-ins for anything a shader declares but the caller leaves unbound
  RvBuffer *zeros = nullptr;
  RvTexture *blanks[11] = {};
};

struct RvBuffer : Object {
  RvDevice *d; VkBuffer buffer; VmaAllocation allocation; void *map; size_t length; VkDeviceAddress address;
  ~RvBuffer() override { vmaDestroyBuffer(d->memory, buffer, allocation); }
};
struct RvTexture : Object {
  RvDevice *d; RvTextureDesc desc; VkFormat format; VkImageAspectFlags aspect;
  VkImage image = VK_NULL_HANDLE; VmaAllocation allocation = VK_NULL_HANDLE;
  VkImageView view = VK_NULL_HANDLE, storage = VK_NULL_HANDLE;
  std::mutex lock; std::unordered_map<uint64_t, VkImageView> targets;
  VkImageLayout rest; bool owned = true, fresh = false;
  ~RvTexture() override {
    for (auto &t : targets) vkDestroyImageView(d->device, t.second, nullptr);
    if (view) vkDestroyImageView(d->device, view, nullptr);
    if (storage) vkDestroyImageView(d->device, storage, nullptr);
    if (owned && image) vmaDestroyImage(d->memory, image, allocation);
  }
};
struct RvPipeline : Object {
  RvDevice *d; VkPipeline pipeline = VK_NULL_HANDLE; VkPipelineLayout layout = VK_NULL_HANDLE; VkDescriptorSetLayout set = VK_NULL_HANDLE;
  const Shader *vertex = nullptr, *fragment = nullptr;   // Compute uses vertex
  std::string name;   // For the timings
  bool compute = false;
  ~RvPipeline() override {
    vkDestroyPipeline(d->device, pipeline, nullptr);
    vkDestroyPipelineLayout(d->device, layout, nullptr);
    vkDestroyDescriptorSetLayout(d->device, set, nullptr);
  }
};
struct Slots {
  VkDeviceAddress buffers[32]; RvBuffer *owners[32]; RvTexture *textures[32];
};
struct RvCommands : Object {
  RvDevice *d; VkCommandPool pool; VkCommandBuffer cmd; VkQueryPool queries;
  uint64_t value = 0;
  std::vector<Object *> used;
  std::vector<Chunk> arena;
  size_t chunk = 0;
  std::vector<std::pair<RvDone, void *>> done;
  bool open = false, complete = false, failed = false;
  // Encoder state
  Slots slots[2];
  RvPipeline *pipeline = nullptr;
  bool dirtyBuffers = true, dirtyTextures = true;
  std::vector<std::pair<RvTexture *, VkImageLayout>> targets;
  RvTexture *color0 = nullptr;
  RvSurface *present = nullptr; uint32_t image = 0;
  // Two time stamps for each pass, after the two for the whole
  struct Mark { std::string name; uint32_t at, draws; }; std::vector<Mark> marks; uint32_t stamps = 2; VkExtent2D size{}; bool timing = false;
  ~RvCommands() override {
    for (auto *o : used) release(o);
    vkResetCommandPool(d->device, pool, 0);
    for (auto &c : arena) c.at = 0;
    while (arena.size() > 8) { release(arena.back().buffer); arena.pop_back(); }
    std::lock_guard<std::mutex> g(d->lock);
    d->idle.push_back({pool, cmd, queries, std::move(arena)});
  }
  template <class T> void keep(T *o) { if (o) used.push_back(retain(o)); }
};
struct RvSurface : Object {
  RvDevice *d; VkSurfaceKHR surface = VK_NULL_HANDLE; VkSwapchainKHR chain = VK_NULL_HANDLE;
  VkFormat format; uint32_t rvFormat; VkExtent2D size{};
  std::vector<RvTexture *> images; std::vector<VkSemaphore> drawn;
  std::array<VkSemaphore, 4> ready{}; uint32_t turn = 0, current = 0; VkSemaphore acquired = VK_NULL_HANDLE;
  bool stale = true;
  void drop() {
    vkDeviceWaitIdle(d->device);
    for (auto *t : images) release(t);
    for (auto s : drawn) vkDestroySemaphore(d->device, s, nullptr);
    images.clear(); drawn.clear();
  }
  ~RvSurface() override {
    drop();
    for (auto s : ready) if (s) vkDestroySemaphore(d->device, s, nullptr);
    if (chain) vkDestroySwapchainKHR(d->device, chain, nullptr);
    if (surface) vkDestroySurfaceKHR(d->instance, surface, nullptr);
  }
};

// ---------------------------------------------------------------- formats
struct Format { VkFormat vk; uint8_t bytes, block; bool swap; };
static Format formatOf(uint32_t f) {
  switch (f) {
    case RvR8Unorm: return {VK_FORMAT_R8_UNORM, 1, 1, false};
    case RvRG8Sint: return {VK_FORMAT_R8G8_SINT, 2, 1, false};
    case RvRG8Unorm: return {VK_FORMAT_R8G8_UNORM, 2, 1, false};
    case RvR16Float: return {VK_FORMAT_R16_SFLOAT, 2, 1, false};
    case RvR32Float: return {VK_FORMAT_R32_SFLOAT, 4, 1, false};
    case RvRG16Float: return {VK_FORMAT_R16G16_SFLOAT, 4, 1, false};
    case RvRGBA8Unorm: return {VK_FORMAT_R8G8B8A8_UNORM, 4, 1, false};
    case RvRGBA8UnormSrgb: return {VK_FORMAT_R8G8B8A8_SRGB, 4, 1, false};
    // Android windows are RGBA. Shaders never see the order, so only CPU copies swap.
    case RvBGRA8Unorm: return {VK_FORMAT_R8G8B8A8_UNORM, 4, 1, true};
    case RvBGRA8UnormSrgb: return {VK_FORMAT_R8G8B8A8_SRGB, 4, 1, true};
    case RvRGBA16Float: return {VK_FORMAT_R16G16B16A16_SFLOAT, 8, 1, false};
    case RvRGBA32Float: return {VK_FORMAT_R32G32B32A32_SFLOAT, 16, 1, false};
    case RvASTC6x6: return {VK_FORMAT_ASTC_6x6_UNORM_BLOCK, 16, 6, false};
    case RvASTC6x6Srgb: return {VK_FORMAT_ASTC_6x6_SRGB_BLOCK, 16, 6, false};
    case RvDepth16: return {VK_FORMAT_D16_UNORM, 2, 1, false};
    case RvDepth32Float: return {VK_FORMAT_D32_SFLOAT, 4, 1, false};
    default: return {VK_FORMAT_UNDEFINED, 0, 1, false};
  }
}
static VkCompareOp compareOf(uint32_t c) { return VkCompareOp(c); }   // Same order in both APIs
static VkBlendFactor blendOf(uint32_t f) {
  static const VkBlendFactor t[] = {VK_BLEND_FACTOR_ZERO, VK_BLEND_FACTOR_ONE, VK_BLEND_FACTOR_SRC_COLOR, VK_BLEND_FACTOR_ONE_MINUS_SRC_COLOR,
    VK_BLEND_FACTOR_SRC_ALPHA, VK_BLEND_FACTOR_ONE_MINUS_SRC_ALPHA, VK_BLEND_FACTOR_DST_COLOR, VK_BLEND_FACTOR_ONE_MINUS_DST_COLOR,
    VK_BLEND_FACTOR_DST_ALPHA, VK_BLEND_FACTOR_ONE_MINUS_DST_ALPHA, VK_BLEND_FACTOR_SRC_ALPHA_SATURATE, VK_BLEND_FACTOR_CONSTANT_COLOR,
    VK_BLEND_FACTOR_ONE_MINUS_CONSTANT_COLOR, VK_BLEND_FACTOR_CONSTANT_ALPHA, VK_BLEND_FACTOR_ONE_MINUS_CONSTANT_ALPHA,
    VK_BLEND_FACTOR_SRC1_COLOR, VK_BLEND_FACTOR_ONE_MINUS_SRC1_COLOR, VK_BLEND_FACTOR_SRC1_ALPHA, VK_BLEND_FACTOR_ONE_MINUS_SRC1_ALPHA};
  return f < 19 ? t[f] : VK_BLEND_FACTOR_ONE;
}
static VkBlendOp opOf(uint32_t o) {
  static const VkBlendOp t[] = {VK_BLEND_OP_ADD, VK_BLEND_OP_SUBTRACT, VK_BLEND_OP_REVERSE_SUBTRACT, VK_BLEND_OP_MIN, VK_BLEND_OP_MAX};
  return o < 5 ? t[o] : VK_BLEND_OP_ADD;
}

// ---------------------------------------------------------------- barriers
struct Access { VkPipelineStageFlags2 stage; VkAccessFlags2 access; };
static const Access anyRead{VK_PIPELINE_STAGE_2_VERTEX_SHADER_BIT | VK_PIPELINE_STAGE_2_FRAGMENT_SHADER_BIT | VK_PIPELINE_STAGE_2_COMPUTE_SHADER_BIT, VK_ACCESS_2_SHADER_READ_BIT};
static const Access colorWrite{VK_PIPELINE_STAGE_2_COLOR_ATTACHMENT_OUTPUT_BIT, VK_ACCESS_2_COLOR_ATTACHMENT_WRITE_BIT | VK_ACCESS_2_COLOR_ATTACHMENT_READ_BIT};
static const Access depthWrite{VK_PIPELINE_STAGE_2_EARLY_FRAGMENT_TESTS_BIT | VK_PIPELINE_STAGE_2_LATE_FRAGMENT_TESTS_BIT, VK_ACCESS_2_DEPTH_STENCIL_ATTACHMENT_WRITE_BIT | VK_ACCESS_2_DEPTH_STENCIL_ATTACHMENT_READ_BIT};
static const Access computeAll{VK_PIPELINE_STAGE_2_COMPUTE_SHADER_BIT, VK_ACCESS_2_SHADER_READ_BIT | VK_ACCESS_2_SHADER_WRITE_BIT};
static const Access transfer{VK_PIPELINE_STAGE_2_TRANSFER_BIT, VK_ACCESS_2_TRANSFER_READ_BIT | VK_ACCESS_2_TRANSFER_WRITE_BIT};
static const Access everything{VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT, VK_ACCESS_2_MEMORY_READ_BIT | VK_ACCESS_2_MEMORY_WRITE_BIT};
static void imageBarrier(VkCommandBuffer c, RvTexture *t, VkImageLayout from, VkImageLayout to, Access a, Access b, uint32_t level = 0, uint32_t levels = VK_REMAINING_MIP_LEVELS) {
  VkImageMemoryBarrier2 m{VK_STRUCTURE_TYPE_IMAGE_MEMORY_BARRIER_2};
  m.srcStageMask = a.stage; m.srcAccessMask = a.access; m.dstStageMask = b.stage; m.dstAccessMask = b.access;
  m.oldLayout = from; m.newLayout = to; m.srcQueueFamilyIndex = m.dstQueueFamilyIndex = VK_QUEUE_FAMILY_IGNORED;
  m.image = t->image; m.subresourceRange = {t->aspect, level, levels, 0, VK_REMAINING_ARRAY_LAYERS};
  VkDependencyInfo i{VK_STRUCTURE_TYPE_DEPENDENCY_INFO}; i.imageMemoryBarrierCount = 1; i.pImageMemoryBarriers = &m;
  vkCmdPipelineBarrier2(c, &i);
}
static void memoryBarrier(VkCommandBuffer c, Access a, Access b) {
  VkMemoryBarrier2 m{VK_STRUCTURE_TYPE_MEMORY_BARRIER_2};
  m.srcStageMask = a.stage; m.srcAccessMask = a.access; m.dstStageMask = b.stage; m.dstAccessMask = b.access;
  VkDependencyInfo i{VK_STRUCTURE_TYPE_DEPENDENCY_INFO}; i.memoryBarrierCount = 1; i.pMemoryBarriers = &m;
  vkCmdPipelineBarrier2(c, &i);
}

// ---------------------------------------------------------------- shaders
static bool loadShaders(RvDevice *d) {
  const uint8_t *p = d->blob.data(), *end = p + d->blob.size();
  auto u8 = [&] { return *p++; };
  auto u32 = [&] { uint32_t v; memcpy(&v, p, 4); p += 4; return v; };
  auto text = [&] { size_t n = u8(); std::string s((const char *)p, n); p += n; return s; };
  if (d->blob.size() < 16 || memcmp(p, "RVSH", 4)) { lastError = "Shader package is damaged"; return false; }
  p += 4;
  uint32_t version = u32(); if (version != 1 && version != 2) { lastError = "Shader package version"; return false; }
  uint32_t samplers = u32(), count = u32();
  auto &made = d->made; std::vector<VkDescriptorSetLayoutBinding> binds;
  for (uint32_t i = 0; i < samplers; i++) {
    uint8_t mag = u8(), min = u8(), mip = u8(), edge = u8(), cmp = u8(), aniso = u8();
    static const VkSamplerAddressMode modes[] = {VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_EDGE, VK_SAMPLER_ADDRESS_MODE_REPEAT, VK_SAMPLER_ADDRESS_MODE_CLAMP_TO_BORDER, VK_SAMPLER_ADDRESS_MODE_MIRRORED_REPEAT};
    static const VkCompareOp compares[] = {VK_COMPARE_OP_NEVER, VK_COMPARE_OP_LESS_OR_EQUAL, VK_COMPARE_OP_LESS, VK_COMPARE_OP_GREATER, VK_COMPARE_OP_GREATER_OR_EQUAL};
    VkSamplerCreateInfo s{VK_STRUCTURE_TYPE_SAMPLER_CREATE_INFO};
    s.magFilter = mag ? VK_FILTER_LINEAR : VK_FILTER_NEAREST; s.minFilter = min ? VK_FILTER_LINEAR : VK_FILTER_NEAREST;
    s.mipmapMode = mip == 2 ? VK_SAMPLER_MIPMAP_MODE_LINEAR : VK_SAMPLER_MIPMAP_MODE_NEAREST;
    s.addressModeU = s.addressModeV = s.addressModeW = modes[edge];
    s.maxLod = mip ? VK_LOD_CLAMP_NONE : 0.f;
    s.compareEnable = cmp != 0; s.compareOp = compares[cmp];
    s.anisotropyEnable = aniso > 1; s.maxAnisotropy = std::min<float>(aniso, d->props.limits.maxSamplerAnisotropy);
    s.borderColor = VK_BORDER_COLOR_FLOAT_TRANSPARENT_BLACK;
    VkSampler v; if (!check(vkCreateSampler(d->device, &s, nullptr, &v), "Sampler")) return false;
    made.push_back(v);
  }
  if (version == 1) {
  for (uint32_t i = 0; i < samplers; i++) binds.push_back({i, VK_DESCRIPTOR_TYPE_SAMPLER, 1, VK_SHADER_STAGE_ALL, &made[i]});
  VkDescriptorSetLayoutCreateInfo l{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO}; l.bindingCount = samplers; l.pBindings = binds.data();
  if (!check(vkCreateDescriptorSetLayout(d->device, &l, nullptr, &d->samplerLayout), "Sampler layout")) return false;
  VkDescriptorPoolSize size{VK_DESCRIPTOR_TYPE_SAMPLER, samplers};
  VkDescriptorPoolCreateInfo pool{VK_STRUCTURE_TYPE_DESCRIPTOR_POOL_CREATE_INFO}; pool.maxSets = 1; pool.poolSizeCount = 1; pool.pPoolSizes = &size;
  VkDescriptorPool dp; if (!check(vkCreateDescriptorPool(d->device, &pool, nullptr, &dp), "Sampler pool")) return false;
  VkDescriptorSetAllocateInfo a{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_ALLOCATE_INFO}; a.descriptorPool = dp; a.descriptorSetCount = 1; a.pSetLayouts = &d->samplerLayout;
  if (!check(vkAllocateDescriptorSets(d->device, &a, &d->samplers), "Sampler set")) return false;
  }
  for (uint32_t i = 0; i < count && p < end; i++) {
    std::string name = text(); Shader s;
    s.stage = u8(); for (auto &g : s.group) g = u8();
    for (int n = u8(); n--;) { uint8_t x = u8(); s.buffers.push_back({x, u8()}); }
    for (int n = u8(); n--;) { uint8_t x = u8(); s.textures.push_back({x, Kind(u8())}); }
    if (version > 1) for (int n = u8(); n--;) { Shader::Pair q; q.binding = u8(); q.slot = u8(); q.kind = Kind(u8()); q.sampler = u8(); s.pairs.push_back(q); }
    for (int n = u8(); n--;) { uint8_t x = u8(); s.constants.push_back({x, u8()}); }
    for (int n = u8(); n--;) { std::string k = text(); s.link[k] = u8(); }
    size_t bytes = u32();
    if (p + bytes > end) { lastError = "Shader package is cut short"; return false; }
    // Words need alignment that the file does not promise.
    auto *words = new uint32_t[bytes / 4]; memcpy(words, p, bytes); s.code = words; s.words = bytes / 4; p += bytes;
    d->shaders.emplace(name, std::move(s));
  }
  return d->shaders.size() == count;
}

// ---------------------------------------------------------------- device
static VKAPI_ATTR VkBool32 VKAPI_CALL complain(VkDebugUtilsMessageSeverityFlagBitsEXT, VkDebugUtilsMessageTypeFlagsEXT, const VkDebugUtilsMessengerCallbackDataEXT *m, void *) {
  LOG("VALIDATION %s", m->pMessage); return VK_FALSE;
}
static void watch(RvDevice *d);
static RvTexture *blank(RvDevice *d, Kind k);

extern "C" void rvRetain(void *o) { retain((Object *)o); }
extern "C" void rvRelease(void *o) { release((Object *)o); }
extern "C" const char *rvDeviceError(void) { return lastError.c_str(); }
extern "C" const char *rvDeviceName(RvDevice *d) { return d->props.deviceName; }

extern "C" RvDevice *rvDeviceCreate(const void *shaders, size_t size, const char *cachePath, bool validate) {
  auto *d = new RvDevice;
  VkApplicationInfo app{VK_STRUCTURE_TYPE_APPLICATION_INFO}; app.pApplicationName = "Reverie"; app.apiVersion = VK_API_VERSION_1_3;
  std::vector<const char *> layers, ext;
  if (validate) { layers.push_back("VK_LAYER_KHRONOS_validation"); ext.push_back(VK_EXT_DEBUG_UTILS_EXTENSION_NAME); }
#if defined(__ANDROID__)
  ext.push_back(VK_KHR_SURFACE_EXTENSION_NAME); ext.push_back(VK_KHR_ANDROID_SURFACE_EXTENSION_NAME);
#endif
  VkInstanceCreateInfo ic{VK_STRUCTURE_TYPE_INSTANCE_CREATE_INFO}; ic.pApplicationInfo = &app;
  ic.enabledLayerCount = uint32_t(layers.size()); ic.ppEnabledLayerNames = layers.data();
  ic.enabledExtensionCount = uint32_t(ext.size()); ic.ppEnabledExtensionNames = ext.data();
  VkDebugUtilsMessengerCreateInfoEXT dm{VK_STRUCTURE_TYPE_DEBUG_UTILS_MESSENGER_CREATE_INFO_EXT};
  dm.messageSeverity = VK_DEBUG_UTILS_MESSAGE_SEVERITY_ERROR_BIT_EXT | VK_DEBUG_UTILS_MESSAGE_SEVERITY_WARNING_BIT_EXT;
  dm.messageType = VK_DEBUG_UTILS_MESSAGE_TYPE_VALIDATION_BIT_EXT; dm.pfnUserCallback = complain;
  if (validate) ic.pNext = &dm;
  if (!check(vkCreateInstance(&ic, nullptr, &d->instance), "Vulkan")) { delete d; return nullptr; }
  if (validate) {
    auto make = (PFN_vkCreateDebugUtilsMessengerEXT)vkGetInstanceProcAddr(d->instance, "vkCreateDebugUtilsMessengerEXT");
    VkDebugUtilsMessengerEXT m; if (make) make(d->instance, &dm, nullptr, &m);
  }
  uint32_t n = 1; vkEnumeratePhysicalDevices(d->instance, &n, &d->physical);
  if (!d->physical) { lastError = "No Vulkan device"; delete d; return nullptr; }
  vkGetPhysicalDeviceProperties(d->physical, &d->props);
  if (d->props.apiVersion < VK_API_VERSION_1_3 || d->props.limits.maxPushConstantsSize < 256) {
    lastError = std::string("This phone's graphics driver is too old: ") + d->props.deviceName; delete d; return nullptr;
  }
  vkGetPhysicalDeviceQueueFamilyProperties(d->physical, &n, nullptr); std::vector<VkQueueFamilyProperties> q(n);
  vkGetPhysicalDeviceQueueFamilyProperties(d->physical, &n, q.data());
  for (uint32_t i = 0; i < n; i++) if ((q[i].queueFlags & (VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT)) == (VK_QUEUE_GRAPHICS_BIT | VK_QUEUE_COMPUTE_BIT)) { d->family = i; break; }
  VkPhysicalDeviceVulkan13Features have13{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES};
  VkPhysicalDeviceVulkan12Features have12{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES}; have12.pNext = &have13;
  VkPhysicalDeviceVulkan11Features have11{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES}; have11.pNext = &have12;
  VkPhysicalDeviceFeatures2 have{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2}; have.pNext = &have11;
  vkGetPhysicalDeviceFeatures2(d->physical, &have);
  VkPhysicalDeviceVulkan13Features f13{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_3_FEATURES};
  f13.dynamicRendering = f13.synchronization2 = VK_TRUE;
  f13.shaderDemoteToHelperInvocation = have13.shaderDemoteToHelperInvocation; f13.maintenance4 = have13.maintenance4;
  VkPhysicalDeviceVulkan12Features f12{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_2_FEATURES}; f12.pNext = &f13;
  f12.bufferDeviceAddress = f12.timelineSemaphore = f12.scalarBlockLayout = VK_TRUE;
  f12.shaderFloat16 = VK_TRUE; f12.shaderInt8 = f12.storageBuffer8BitAccess = VK_TRUE;
  VkPhysicalDeviceVulkan11Features f11{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_VULKAN_1_1_FEATURES}; f11.pNext = &f12;
  f11.storageBuffer16BitAccess = VK_TRUE;
  VkPhysicalDeviceFeatures2 f{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_FEATURES_2}; f.pNext = &f11;
  auto &w = f.features; auto &h = have.features;
  w.shaderInt64 = w.shaderInt16 = w.fragmentStoresAndAtomics = VK_TRUE;
  w.samplerAnisotropy = h.samplerAnisotropy; w.dualSrcBlend = h.dualSrcBlend; w.independentBlend = h.independentBlend; w.depthBiasClamp = h.depthBiasClamp;
  w.shaderStorageImageReadWithoutFormat = h.shaderStorageImageReadWithoutFormat; w.shaderStorageImageWriteWithoutFormat = h.shaderStorageImageWriteWithoutFormat;
  w.textureCompressionASTC_LDR = h.textureCompressionASTC_LDR; d->astc = h.textureCompressionASTC_LDR;
  const char *missing = !have13.dynamicRendering ? "dynamic rendering" : !have12.bufferDeviceAddress ? "buffer addresses" : !have12.shaderFloat16 ? "16-bit floats" :
    !have12.shaderInt8 || !have12.storageBuffer8BitAccess ? "8-bit storage" : !h.shaderInt64 || !h.shaderInt16 || !have11.storageBuffer16BitAccess ? "16 and 64-bit integers" :
    !h.fragmentStoresAndAtomics ? "fragment writes" : nullptr;
  if (missing) { lastError = std::string("This phone's graphics driver lacks ") + missing; delete d; return nullptr; }
  std::vector<const char *> want{VK_KHR_PUSH_DESCRIPTOR_EXTENSION_NAME};
#if defined(__ANDROID__)
  want.push_back(VK_KHR_SWAPCHAIN_EXTENSION_NAME);
#endif
  uint32_t offered = 0; vkEnumerateDeviceExtensionProperties(d->physical, nullptr, &offered, nullptr); std::vector<VkExtensionProperties> known(offered); vkEnumerateDeviceExtensionProperties(d->physical, nullptr, &offered, known.data());
  for (auto *name : want) if (std::none_of(known.begin(), known.end(), [&](auto &e) { return !strcmp(e.extensionName, name); })) { lastError = std::string("This phone's graphics driver lacks ") + name; LOG("%s", lastError.c_str()); delete d; return nullptr; }
  float one = 1; VkDeviceQueueCreateInfo qc{VK_STRUCTURE_TYPE_DEVICE_QUEUE_CREATE_INFO}; qc.queueFamilyIndex = d->family; qc.queueCount = 1; qc.pQueuePriorities = &one;
  VkDeviceCreateInfo dc{VK_STRUCTURE_TYPE_DEVICE_CREATE_INFO}; dc.pNext = &f; dc.queueCreateInfoCount = 1; dc.pQueueCreateInfos = &qc;
  dc.enabledExtensionCount = uint32_t(want.size()); dc.ppEnabledExtensionNames = want.data();
  if (!check(vkCreateDevice(d->physical, &dc, nullptr, &d->device), "Graphics device")) { delete d; return nullptr; }
  vkGetDeviceQueue(d->device, d->family, 0, &d->queue);
  d->push = (PFN_vkCmdPushDescriptorSetKHR)vkGetDeviceProcAddr(d->device, "vkCmdPushDescriptorSetKHR");
  VkPhysicalDeviceDepthStencilResolveProperties rs{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DEPTH_STENCIL_RESOLVE_PROPERTIES};
  VkPhysicalDeviceProperties2 p2{VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2}; p2.pNext = &rs; vkGetPhysicalDeviceProperties2(d->physical, &p2);
  d->depthMin = rs.supportedDepthResolveModes & VK_RESOLVE_MODE_MIN_BIT;
  VmaAllocatorCreateInfo mc{}; mc.instance = d->instance; mc.physicalDevice = d->physical; mc.device = d->device;
  mc.vulkanApiVersion = VK_API_VERSION_1_3; mc.flags = VMA_ALLOCATOR_CREATE_BUFFER_DEVICE_ADDRESS_BIT;
  if (!check(vmaCreateAllocator(&mc, &d->memory), "Graphics memory")) { delete d; return nullptr; }
  const VkPhysicalDeviceMemoryProperties *mp; vmaGetMemoryProperties(d->memory, &mp);
  for (uint32_t i = 0; i < mp->memoryTypeCount; i++) d->lazy |= (mp->memoryTypes[i].propertyFlags & VK_MEMORY_PROPERTY_LAZILY_ALLOCATED_BIT) != 0;
  std::vector<uint8_t> saved;
  if (cachePath) {
    d->cachePath = cachePath;
    if (FILE *file = fopen(cachePath, "rb")) { fseek(file, 0, SEEK_END); saved.resize(size_t(std::max(0L, ftell(file)))); rewind(file); if (fread(saved.data(), 1, saved.size(), file) != saved.size()) saved.clear(); fclose(file); }
  }
  VkPipelineCacheCreateInfo pc{VK_STRUCTURE_TYPE_PIPELINE_CACHE_CREATE_INFO}; pc.initialDataSize = saved.size(); pc.pInitialData = saved.data();
  vkCreatePipelineCache(d->device, &pc, nullptr, &d->cache);
  VkSemaphoreTypeCreateInfo st{VK_STRUCTURE_TYPE_SEMAPHORE_TYPE_CREATE_INFO}; st.semaphoreType = VK_SEMAPHORE_TYPE_TIMELINE;
  VkSemaphoreCreateInfo sc{VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO}; sc.pNext = &st;
  if (!check(vkCreateSemaphore(d->device, &sc, nullptr, &d->timeline), "Timeline")) { delete d; return nullptr; }
  d->blob.assign((const uint8_t *)shaders, (const uint8_t *)shaders + size);
  if (!loadShaders(d)) { LOG("%s", lastError.c_str()); delete d; return nullptr; }
  d->blob.clear(); d->blob.shrink_to_fit();
  d->waiter = std::thread(watch, d);
  std::vector<uint8_t> zero(65536); d->zeros = rvBufferCreate(d, zero.data(), zero.size());
  for (int k = 0; k < 11; k++) d->blanks[k] = blank(d, Kind(k));
  LOG("%s, %zu shaders, lazy memory %d, ASTC %d", d->props.deviceName, d->shaders.size(), d->lazy, d->astc);
  return d;
}
extern "C" bool rvDeviceSamples(RvDevice *d, int count) {
  return (d->props.limits.framebufferColorSampleCounts & d->props.limits.framebufferDepthSampleCounts & uint32_t(count)) != 0;
}
extern "C" void rvDeviceSaveCache(RvDevice *d) {
  if (d->cachePath.empty()) return;
  size_t n = 0; vkGetPipelineCacheData(d->device, d->cache, &n, nullptr); std::vector<uint8_t> b(n);
  if (vkGetPipelineCacheData(d->device, d->cache, &n, b.data()) != VK_SUCCESS) return;
  std::string temp = d->cachePath + ".new";
  if (FILE *f = fopen(temp.c_str(), "wb")) { bool ok = fwrite(b.data(), 1, n, f) == n; fclose(f); if (ok) rename(temp.c_str(), d->cachePath.c_str()); }
}

// ---------------------------------------------------------------- buffers
extern "C" RvBuffer *rvBufferCreate(RvDevice *d, const void *bytes, size_t length) {
  VkBufferCreateInfo b{VK_STRUCTURE_TYPE_BUFFER_CREATE_INFO}; b.size = std::max<size_t>(length, 16);
  b.usage = VK_BUFFER_USAGE_STORAGE_BUFFER_BIT | VK_BUFFER_USAGE_INDEX_BUFFER_BIT | VK_BUFFER_USAGE_TRANSFER_SRC_BIT | VK_BUFFER_USAGE_TRANSFER_DST_BIT | VK_BUFFER_USAGE_SHADER_DEVICE_ADDRESS_BIT;
  VmaAllocationCreateInfo a{}; a.usage = VMA_MEMORY_USAGE_AUTO;
  a.flags = VMA_ALLOCATION_CREATE_HOST_ACCESS_RANDOM_BIT | VMA_ALLOCATION_CREATE_MAPPED_BIT;
  a.requiredFlags = VK_MEMORY_PROPERTY_HOST_VISIBLE_BIT | VK_MEMORY_PROPERTY_HOST_COHERENT_BIT; a.preferredFlags = VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT;
  auto *r = new RvBuffer; r->d = d; r->length = length; VmaAllocationInfo info;
  if (!check(vmaCreateBuffer(d->memory, &b, &a, &r->buffer, &r->allocation, &info), "Buffer")) { r->buffer = VK_NULL_HANDLE; r->allocation = VK_NULL_HANDLE; delete r; return nullptr; }
  r->map = info.pMappedData;
  VkBufferDeviceAddressInfo ai{VK_STRUCTURE_TYPE_BUFFER_DEVICE_ADDRESS_INFO}; ai.buffer = r->buffer; r->address = vkGetBufferDeviceAddress(d->device, &ai);
  if (bytes) memcpy(r->map, bytes, length);
  return r;
}
extern "C" void *rvBufferContents(RvBuffer *b) { return b->map; }
extern "C" size_t rvBufferLength(RvBuffer *b) { return b->length; }

// ---------------------------------------------------------------- command buffers
static constexpr uint32_t stampCount = 128;
static RvCommands *takeCommands(RvDevice *d) {   // Under the lock
  auto *c = new RvCommands; c->d = d; memset(c->slots, 0, sizeof c->slots);
  if (!d->idle.empty()) { auto &r = d->idle.back(); c->pool = r.pool; c->cmd = r.cmd; c->queries = r.queries; c->arena = std::move(r.arena); d->idle.pop_back(); return c; }
  VkCommandPoolCreateInfo p{VK_STRUCTURE_TYPE_COMMAND_POOL_CREATE_INFO}; p.flags = VK_COMMAND_POOL_CREATE_TRANSIENT_BIT; p.queueFamilyIndex = d->family;
  vkCreateCommandPool(d->device, &p, nullptr, &c->pool);
  VkCommandBufferAllocateInfo a{VK_STRUCTURE_TYPE_COMMAND_BUFFER_ALLOCATE_INFO}; a.commandPool = c->pool; a.level = VK_COMMAND_BUFFER_LEVEL_PRIMARY; a.commandBufferCount = 1;
  vkAllocateCommandBuffers(d->device, &a, &c->cmd);
  VkQueryPoolCreateInfo q{VK_STRUCTURE_TYPE_QUERY_POOL_CREATE_INFO}; q.queryType = VK_QUERY_TYPE_TIMESTAMP; q.queryCount = stampCount;
  vkCreateQueryPool(d->device, &q, nullptr, &c->queries);
  return c;
}
static void openCommands(RvCommands *c) {
  VkCommandBufferBeginInfo b{VK_STRUCTURE_TYPE_COMMAND_BUFFER_BEGIN_INFO}; b.flags = VK_COMMAND_BUFFER_USAGE_ONE_TIME_SUBMIT_BIT;
  vkBeginCommandBuffer(c->cmd, &b);
  vkCmdResetQueryPool(c->cmd, c->queries, 0, stampCount);
  vkCmdWriteTimestamp2(c->cmd, VK_PIPELINE_STAGE_2_TOP_OF_PIPE_BIT, c->queries, 0);
  c->open = true; c->complete = c->failed = false; c->present = nullptr;
}
static void submitLocked(RvDevice *d, RvCommands *c) {
  vkCmdWriteTimestamp2(c->cmd, VK_PIPELINE_STAGE_2_BOTTOM_OF_PIPE_BIT, c->queries, 1);
  vkEndCommandBuffer(c->cmd);
  c->open = false; c->value = ++d->submitted;
  VkCommandBufferSubmitInfo b{VK_STRUCTURE_TYPE_COMMAND_BUFFER_SUBMIT_INFO}; b.commandBuffer = c->cmd;
  VkSemaphoreSubmitInfo signal[2]{{VK_STRUCTURE_TYPE_SEMAPHORE_SUBMIT_INFO}, {VK_STRUCTURE_TYPE_SEMAPHORE_SUBMIT_INFO}}, wait{VK_STRUCTURE_TYPE_SEMAPHORE_SUBMIT_INFO};
  signal[0].semaphore = d->timeline; signal[0].value = c->value; signal[0].stageMask = VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT;
  VkSubmitInfo2 s{VK_STRUCTURE_TYPE_SUBMIT_INFO_2}; s.commandBufferInfoCount = 1; s.pCommandBufferInfos = &b; s.signalSemaphoreInfoCount = 1; s.pSignalSemaphoreInfos = signal;
  if (c->present) {
    wait.semaphore = c->present->acquired; wait.stageMask = VK_PIPELINE_STAGE_2_COLOR_ATTACHMENT_OUTPUT_BIT;
    signal[1].semaphore = c->present->drawn[c->image]; signal[1].stageMask = VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT;
    s.waitSemaphoreInfoCount = 1; s.pWaitSemaphoreInfos = &wait; s.signalSemaphoreInfoCount = 2;
  }
  c->failed = !check(vkQueueSubmit2(d->queue, 1, &s, VK_NULL_HANDLE), "Submit");
  if (c->present && !c->failed) {
    VkPresentInfoKHR p{VK_STRUCTURE_TYPE_PRESENT_INFO_KHR}; p.waitSemaphoreCount = 1; p.pWaitSemaphores = &signal[1].semaphore;
    p.swapchainCount = 1; p.pSwapchains = &c->present->chain; p.pImageIndices = &c->image;
    VkResult r = vkQueuePresentKHR(d->queue, &p);
    if (r == VK_ERROR_OUT_OF_DATE_KHR || r == VK_ERROR_SURFACE_LOST_KHR) c->present->stale = true;
  }
  if (c->failed) { VkSemaphoreSignalInfo si{VK_STRUCTURE_TYPE_SEMAPHORE_SIGNAL_INFO}; si.semaphore = d->timeline; si.value = c->value; vkSignalSemaphore(d->device, &si); }
  d->flying.push_back(c); d->work.notify_all();
}
static RvCommands *uploads(RvDevice *d) {   // Under the lock
  if (!d->upload) { d->upload = takeCommands(d); openCommands(d->upload); }
  return d->upload;
}
static void flushUploads(RvDevice *d) {     // Under the lock
  if (!d->upload) return;
  auto *u = d->upload; d->upload = nullptr; d->uploadBytes = 0;
  submitLocked(d, u);
}
static void watch(RvDevice *d) {
  std::unique_lock<std::mutex> g(d->lock);
  while (true) {
    d->work.wait(g, [&] { return d->quit || !d->flying.empty(); });
    if (d->flying.empty()) return;
    auto *c = d->flying.front(); g.unlock();
    VkSemaphoreWaitInfo w{VK_STRUCTURE_TYPE_SEMAPHORE_WAIT_INFO}; w.semaphoreCount = 1; w.pSemaphores = &d->timeline; w.pValues = &c->value;
    VkResult r = vkWaitSemaphores(d->device, &w, UINT64_MAX);
    uint64_t t[2] = {}; bool timed = vkGetQueryPoolResults(d->device, c->queries, 0, 2, sizeof t, t, 8, VK_QUERY_RESULT_64_BIT) == VK_SUCCESS;
    double tick = d->props.limits.timestampPeriod * 1e-9, a = timed ? double(t[0]) * tick : 0, b = timed ? double(t[1]) * tick : 0;
    bool bad = r != VK_SUCCESS || c->failed; c->failed = bad;
    if (timed && !bad && c->marks.size()) {
      uint64_t all[stampCount] = {}; if (vkGetQueryPoolResults(d->device, c->queries, 0, c->stamps, c->stamps * 8, all, 8, VK_QUERY_RESULT_64_BIT) == VK_SUCCESS) {
        std::lock_guard<std::mutex> k(d->timesLock); for (auto &m : c->marks) if (all[m.at + 1] > all[m.at]) { auto &x = d->times[m.name]; x.seconds += double(all[m.at + 1] - all[m.at]) * tick; x.passes++; x.draws += m.draws; }
      }
    }
    for (auto &h : c->done) h.first(h.second, a, b, bad);
    g.lock();
    d->flying.pop_front(); c->complete = true; d->finished.notify_all(); g.unlock();
    release(c);
    g.lock();
  }
}
static void stampBegin(RvCommands *c) {
  if (c->stamps + 2 > stampCount) return;
  c->timing = true; c->marks.push_back({"", c->stamps, 0}); vkCmdWriteTimestamp2(c->cmd, VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT, c->queries, c->stamps); c->stamps += 2;
}
static void stampEnd(RvCommands *c) { if (c->timing) { vkCmdWriteTimestamp2(c->cmd, VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT, c->queries, c->marks.back().at + 1); c->timing = false; } }
extern "C" size_t rvDeviceTimes(RvDevice *d, double frames, char *out, size_t room) {
  std::unordered_map<std::string, RvDevice::Time> t; { std::lock_guard<std::mutex> g(d->timesLock); t.swap(d->times); }
  std::vector<std::pair<std::string, RvDevice::Time>> v(t.begin(), t.end()); std::sort(v.begin(), v.end(), [](auto &a, auto &b) { return a.second.seconds > b.second.seconds; });
  std::string s; char b[200]; if (frames < 1) frames = 1;
  for (size_t i = 0; i < v.size() && i < 9; i++) { auto &x = v[i].second; snprintf(b, sizeof b, "%s%s %.2f ms (%.1f passes, %.0f draws)", i ? ", " : "", v[i].first.c_str(), x.seconds * 1000 / frames, x.passes / frames, x.draws / frames); s += b; }
  if (!room) return s.size(); size_t n = std::min(s.size(), room - 1); memcpy(out, s.data(), n); out[n] = 0; return n;
}
extern "C" RvCommands *rvCommandsCreate(RvDevice *d) {
  std::lock_guard<std::mutex> g(d->lock);
  auto *c = takeCommands(d); openCommands(c); return c;
}
extern "C" void rvCommandsOnDone(RvCommands *c, RvDone done, void *context) { c->done.push_back({done, context}); }
extern "C" void rvCommandsCommit(RvCommands *c) {
  auto *d = c->d;
  if (!c->open) return;
  memoryBarrier(c->cmd, everything, {VK_PIPELINE_STAGE_2_HOST_BIT, VK_ACCESS_2_HOST_READ_BIT});
  retain(c);
  std::lock_guard<std::mutex> g(d->lock);
  flushUploads(d);
  submitLocked(d, c);
}
extern "C" void rvCommandsWait(RvCommands *c) {
  std::unique_lock<std::mutex> g(c->d->lock);
  c->d->finished.wait(g, [&] { return c->complete; });
}
extern "C" void rvDeviceWaitIdle(RvDevice *d) {
  std::unique_lock<std::mutex> g(d->lock);
  flushUploads(d);
  d->finished.wait(g, [&] { return d->flying.empty(); });
}
static VkDeviceAddress arena(RvCommands *c, const void *bytes, size_t n, VkBuffer *buffer = nullptr, size_t *offset = nullptr) {
  constexpr size_t unit = 1 << 20;
  while (true) {
    if (c->chunk == c->arena.size()) { auto *b = rvBufferCreate(c->d, nullptr, std::max(unit, n)); if (!b) return c->d->zeros->address; c->arena.push_back({b, 0}); }
    auto &a = c->arena[c->chunk];
    if (a.at + n <= a.buffer->length) {
      memcpy((char *)a.buffer->map + a.at, bytes, n);
      VkDeviceAddress r = a.buffer->address + a.at;
      if (buffer) { *buffer = a.buffer->buffer; *offset = a.at; }
      a.at = (a.at + n + 63) & ~size_t(63); return r;
    }
    c->chunk++;
  }
}

// ---------------------------------------------------------------- textures
static VkImageView makeView(RvTexture *t, VkImageViewType type, uint32_t level, uint32_t levels, uint32_t layer, uint32_t layers) {
  VkImageViewCreateInfo v{VK_STRUCTURE_TYPE_IMAGE_VIEW_CREATE_INFO}; v.image = t->image; v.viewType = type; v.format = t->format;
  v.subresourceRange = {t->aspect, level, levels, layer, layers};
  VkImageView r = VK_NULL_HANDLE; check(vkCreateImageView(t->d->device, &v, nullptr, &r), "Texture view"); return r;
}
static VkImageViewType viewType(const RvTextureDesc &d) { return d.type == RvTex3D ? VK_IMAGE_VIEW_TYPE_3D : d.type == RvTex2DArray ? VK_IMAGE_VIEW_TYPE_2D_ARRAY : VK_IMAGE_VIEW_TYPE_2D; }
static bool isDepth(const RvTexture *t) { return t->aspect == VK_IMAGE_ASPECT_DEPTH_BIT; }
extern "C" RvTexture *rvTextureCreate(RvDevice *d, const RvTextureDesc *q) {
  Format f = formatOf(q->format);
  if (f.vk == VK_FORMAT_UNDEFINED) { lastError = "Texture format " + std::to_string(q->format); LOG("%s", lastError.c_str()); return nullptr; }
  auto *t = new RvTexture; t->d = d; t->desc = *q; t->format = f.vk; t->aspect = q->format == RvDepth32Float || q->format == RvDepth16 ? VK_IMAGE_ASPECT_DEPTH_BIT : VK_IMAGE_ASPECT_COLOR_BIT;
  VkImageCreateInfo i{VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO}; i.imageType = q->type == RvTex3D ? VK_IMAGE_TYPE_3D : VK_IMAGE_TYPE_2D; i.format = f.vk;
  i.extent = {q->width, q->height, q->type == RvTex3D ? q->depth : 1}; i.mipLevels = std::max(1u, q->mips); i.arrayLayers = std::max(1u, q->layers);
  i.samples = VkSampleCountFlagBits(std::max(1u, q->samples)); i.tiling = VK_IMAGE_TILING_OPTIMAL;
  bool target = q->usage & RvUsageTarget;
  VkImageUsageFlags attach = isDepth(t) ? VK_IMAGE_USAGE_DEPTH_STENCIL_ATTACHMENT_BIT : VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
  if (q->memoryless) i.usage = attach | VK_IMAGE_USAGE_TRANSIENT_ATTACHMENT_BIT;
  else {
    i.usage = VK_IMAGE_USAGE_SAMPLED_BIT | (target ? attach : 0) | (q->usage & RvUsageWrite ? VK_IMAGE_USAGE_STORAGE_BIT : 0);
    if (i.samples == 1) i.usage |= VK_IMAGE_USAGE_TRANSFER_SRC_BIT | VK_IMAGE_USAGE_TRANSFER_DST_BIT;
    if (target && !isDepth(t)) i.usage |= VK_IMAGE_USAGE_INPUT_ATTACHMENT_BIT;
  }
  VmaAllocationCreateInfo a{}; a.usage = q->memoryless && d->lazy ? VMA_MEMORY_USAGE_GPU_LAZILY_ALLOCATED : VMA_MEMORY_USAGE_AUTO_PREFER_DEVICE;
  if (target) a.flags = VMA_ALLOCATION_CREATE_DEDICATED_MEMORY_BIT;
  if (!check(vmaCreateImage(d->memory, &i, &a, &t->image, &t->allocation, nullptr), "Texture")) { t->image = VK_NULL_HANDLE; delete t; return nullptr; }
  t->rest = q->memoryless ? (isDepth(t) ? VK_IMAGE_LAYOUT_DEPTH_ATTACHMENT_OPTIMAL : VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL)
          : q->usage & RvUsageWrite ? VK_IMAGE_LAYOUT_GENERAL : VK_IMAGE_LAYOUT_SHADER_READ_ONLY_OPTIMAL;
  if (!q->memoryless) {
    t->view = makeView(t, viewType(t->desc), 0, VK_REMAINING_MIP_LEVELS, 0, VK_REMAINING_ARRAY_LAYERS);
    if (q->usage & RvUsageWrite) t->storage = makeView(t, viewType(t->desc), 0, 1, 0, VK_REMAINING_ARRAY_LAYERS);
    std::lock_guard<std::mutex> g(d->lock);
    auto *u = uploads(d); imageBarrier(u->cmd, t, VK_IMAGE_LAYOUT_UNDEFINED, t->rest, everything, everything); u->keep(t);
  }
  return t;
}
static VkImageView targetView(RvTexture *t, uint32_t level, uint32_t layer) {
  std::lock_guard<std::mutex> g(t->lock); auto &v = t->targets[uint64_t(level) << 32 | layer];
  if (!v) v = makeView(t, VK_IMAGE_VIEW_TYPE_2D, level, 1, layer, 1);
  return v;
}
extern "C" void rvTextureReplace(RvTexture *t, uint32_t x, uint32_t y, uint32_t z, uint32_t w, uint32_t h, uint32_t depth, uint32_t level, uint32_t slice, const void *bytes, size_t perRow, size_t perImage) {
  auto *d = t->d; Format f = formatOf(t->desc.format);
  size_t cols = (w + f.block - 1) / f.block, rows = (h + f.block - 1) / f.block, line = cols * f.bytes, total = line * rows * depth;
  if (!perRow) perRow = line;
  if (!perImage) perImage = perRow * rows;
  std::vector<uint8_t> packed(total);
  for (size_t k = 0; k < depth; k++) for (size_t r = 0; r < rows; r++) memcpy(&packed[(k * rows + r) * line], (const char *)bytes + k * perImage + r * perRow, line);
  if (f.swap) for (size_t i = 0; i + 3 < total; i += 4) std::swap(packed[i], packed[i + 2]);
  std::lock_guard<std::mutex> g(d->lock);
  auto *u = uploads(d); VkBuffer b; size_t at; arena(u, packed.data(), total, &b, &at);
  imageBarrier(u->cmd, t, t->rest, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, everything, transfer, level, 1);
  VkBufferImageCopy c{}; c.bufferOffset = at; c.imageSubresource = {t->aspect, level, slice, 1}; c.imageOffset = {int32_t(x), int32_t(y), int32_t(z)}; c.imageExtent = {w, h, depth};
  vkCmdCopyBufferToImage(u->cmd, b, t->image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, 1, &c);
  imageBarrier(u->cmd, t, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, t->rest, transfer, everything, level, 1);
  u->keep(t); d->uploadBytes += total;
  if (d->uploadBytes > (48u << 20)) flushUploads(d);
}
extern "C" void rvTextureGetBytes(RvTexture *t, void *bytes, size_t perRow, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint32_t level) {
  auto *d = t->d; Format f = formatOf(t->desc.format); size_t line = size_t(w) * f.bytes; auto *b = rvBufferCreate(d, nullptr, line * h);
  auto *c = rvCommandsCreate(d); uint32_t o[3] = {x, y, 0}, s[3] = {w, h, 1};
  rvBlitTextureToBuffer(c, t, 0, level, o, s, b, 0, line); rvCommandsCommit(c); rvCommandsWait(c); release(c);
  for (uint32_t r = 0; r < h; r++) {
    auto *to = (uint8_t *)bytes + r * perRow; memcpy(to, (uint8_t *)b->map + r * line, line);
    if (f.swap) for (size_t i = 0; i + 3 < line; i += 4) std::swap(to[i], to[i + 2]);
  }
  release(b);
}
static RvTexture *blank(RvDevice *d, Kind k) {
  RvTextureDesc q{}; q.width = q.height = q.depth = q.mips = q.layers = q.samples = 1; q.usage = RvUsageRead; q.format = RvRGBA8Unorm;
  if (k == Tex2A || k == RwTex2A || k == RoTex2A) q.type = RvTex2DArray;
  if (k == Tex3 || k == RwTex3) q.type = RvTex3D;
  if (k == Dep2 || k == RoDep2) { q.format = RvDepth32Float; q.usage = RvUsageRead | RvUsageTarget; }
  if (k == RwTex2 || k == RwTex2A || k == RwTex3) { q.usage |= RvUsageWrite; q.format = RvRGBA16Float; }
  if (k == Fetch) q.usage |= RvUsageTarget;
  auto *t = rvTextureCreate(d, &q);
  if (t && !(q.usage & RvUsageWrite)) {   // Unbound depth reads as far away, colour as nothing
    std::lock_guard<std::mutex> g(d->lock); auto *u = uploads(d); VkImageSubresourceRange all{t->aspect, 0, 1, 0, 1};
    imageBarrier(u->cmd, t, t->rest, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, everything, transfer);
    if (isDepth(t)) { VkClearDepthStencilValue v{1, 0}; vkCmdClearDepthStencilImage(u->cmd, t->image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, &v, 1, &all); }
    else { VkClearColorValue v{}; vkCmdClearColorImage(u->cmd, t->image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, &v, 1, &all); }
    imageBarrier(u->cmd, t, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, t->rest, transfer, everything);
  }
  return t;
}

// ---------------------------------------------------------------- pipelines
extern "C" bool rvFunctionExists(RvDevice *d, const char *name) { return d->shaders.count(name) != 0; }
struct Special { VkSpecializationInfo info{}; std::vector<VkSpecializationMapEntry> map; std::vector<uint32_t> data; };
static void specialize(Special &s, const Shader &sh, const RvConstant *c, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) for (auto [id, type] : sh.constants) {
    if (id == c[i].index) { s.map.push_back({id, uint32_t(s.data.size() * 4), 4}); s.data.push_back(c[i].bits); }
    if (id == c[i].index + 64) { s.map.push_back({id, uint32_t(s.data.size() * 4), 4}); s.data.push_back(1); }
  }
  s.info = {uint32_t(s.map.size()), s.map.data(), s.data.size() * 4, s.data.data()};
}
static VkShaderModule module(RvDevice *d, const Shader &s, const Shader *from) {
  std::vector<uint32_t> code(s.code, s.code + s.words);
  if (from) {   // Metal joins the stages by name, Vulkan by number. Renumber where the structures differ.
    std::unordered_map<uint32_t, uint32_t> move;
    for (auto &[name, at] : s.link) { auto i = from->link.find(name); if (i == from->link.end()) LOG("Stage input %s has no source", name.c_str()); else if (i->second != at) move[at] = i->second; }
    if (!move.empty()) {
      std::unordered_map<uint32_t, bool> input;
      for (size_t i = 5; i < code.size(); i += code[i] >> 16) if ((code[i] & 0xffff) == 59 && code[i + 3] == 1) input[code[i + 2]] = true;   // OpVariable Input
      for (size_t i = 5; i < code.size(); i += code[i] >> 16) if ((code[i] & 0xffff) == 71 && code[i + 2] == 30 && input.count(code[i + 1])) { auto m = move.find(code[i + 3]); if (m != move.end()) code[i + 3] = m->second; }
    }
  }
  VkShaderModuleCreateInfo m{VK_STRUCTURE_TYPE_SHADER_MODULE_CREATE_INFO}; m.codeSize = code.size() * 4; m.pCode = code.data();
  VkShaderModule r = VK_NULL_HANDLE; check(vkCreateShaderModule(d->device, &m, nullptr, &r), "Shader"); return r;
}
static VkDescriptorType typeOf(Kind k) { return k >= RwTex2 && k <= RwTex3 ? VK_DESCRIPTOR_TYPE_STORAGE_IMAGE : k == Fetch ? VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT : VK_DESCRIPTOR_TYPE_SAMPLED_IMAGE; }
static bool layouts(RvPipeline *p) {
  auto *d = p->d; std::vector<VkDescriptorSetLayoutBinding> b;
  auto add = [&](const Shader *s, uint32_t base, VkShaderStageFlags stage) {
    if (s) for (auto [slot, kind] : s->textures) b.push_back({slot + (kind == Fetch ? 0 : base), typeOf(kind), 1, stage, nullptr});
    if (s) for (auto &q : s->pairs) b.push_back({q.binding, VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER, 1, stage, nullptr});
  };
  add(p->vertex, 0, p->compute ? VK_SHADER_STAGE_COMPUTE_BIT : VK_SHADER_STAGE_VERTEX_BIT); add(p->fragment, 32, VK_SHADER_STAGE_FRAGMENT_BIT);
  VkDescriptorSetLayoutCreateInfo l{VK_STRUCTURE_TYPE_DESCRIPTOR_SET_LAYOUT_CREATE_INFO}; l.flags = VK_DESCRIPTOR_SET_LAYOUT_CREATE_PUSH_DESCRIPTOR_BIT_KHR; l.bindingCount = uint32_t(b.size()); l.pBindings = b.data();
  if (!check(vkCreateDescriptorSetLayout(d->device, &l, nullptr, &p->set), "Binding layout")) return false;
  VkDescriptorSetLayout sets[] = {p->set, d->samplerLayout}; VkPushConstantRange r{VK_SHADER_STAGE_ALL, 0, 256};
  VkPipelineLayoutCreateInfo c{VK_STRUCTURE_TYPE_PIPELINE_LAYOUT_CREATE_INFO}; c.setLayoutCount = d->samplerLayout ? 2 : 1; c.pSetLayouts = sets; c.pushConstantRangeCount = 1; c.pPushConstantRanges = &r;
  return check(vkCreatePipelineLayout(d->device, &c, nullptr, &p->layout), "Pipeline layout");
}
extern "C" RvPipeline *rvPipelineCreate(RvDevice *d, const RvPipelineDesc *q) {
  auto v = d->shaders.find(q->vertex ? q->vertex : ""), f = d->shaders.find(q->fragment ? q->fragment : "");
  if (v == d->shaders.end() || (q->fragment && f == d->shaders.end())) { lastError = std::string("No shader named ") + (q->vertex ? q->vertex : "?") + " or " + (q->fragment ? q->fragment : "-"); LOG("%s", lastError.c_str()); return nullptr; }
  auto *p = new RvPipeline; p->d = d; p->vertex = &v->second; p->fragment = q->fragment ? &f->second : nullptr; p->name = q->fragment ? q->fragment : q->vertex;
  if (!layouts(p)) { delete p; return nullptr; }
  Special sv, sf; specialize(sv, *p->vertex, q->vertexConstants, q->vertexConstantCount);
  VkPipelineShaderStageCreateInfo st[2]{{VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO}, {VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO}};
  std::string nv = std::string("e_") + q->vertex, nf = q->fragment ? std::string("e_") + q->fragment : "";
  st[0].stage = VK_SHADER_STAGE_VERTEX_BIT; st[0].module = module(d, *p->vertex, nullptr); st[0].pName = nv.c_str(); st[0].pSpecializationInfo = &sv.info;
  if (p->fragment) { specialize(sf, *p->fragment, q->fragmentConstants, q->fragmentConstantCount); st[1].stage = VK_SHADER_STAGE_FRAGMENT_BIT; st[1].module = module(d, *p->fragment, p->vertex); st[1].pName = nf.c_str(); st[1].pSpecializationInfo = &sf.info; }
  VkPipelineVertexInputStateCreateInfo vi{VK_STRUCTURE_TYPE_PIPELINE_VERTEX_INPUT_STATE_CREATE_INFO};
  VkPipelineInputAssemblyStateCreateInfo ia{VK_STRUCTURE_TYPE_PIPELINE_INPUT_ASSEMBLY_STATE_CREATE_INFO}; ia.topology = VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST;
  VkPipelineViewportStateCreateInfo vp{VK_STRUCTURE_TYPE_PIPELINE_VIEWPORT_STATE_CREATE_INFO}; vp.viewportCount = vp.scissorCount = 1;
  VkPipelineRasterizationStateCreateInfo rs{VK_STRUCTURE_TYPE_PIPELINE_RASTERIZATION_STATE_CREATE_INFO}; rs.lineWidth = 1;
  VkPipelineMultisampleStateCreateInfo ms{VK_STRUCTURE_TYPE_PIPELINE_MULTISAMPLE_STATE_CREATE_INFO}; ms.rasterizationSamples = VkSampleCountFlagBits(std::max(1u, q->samples)); ms.alphaToCoverageEnable = q->alphaToCoverage;
  VkPipelineDepthStencilStateCreateInfo ds{VK_STRUCTURE_TYPE_PIPELINE_DEPTH_STENCIL_STATE_CREATE_INFO};
  VkPipelineColorBlendAttachmentState ba[4]{}; VkFormat cf[4]{};
  for (uint32_t i = 0; i < q->colorCount; i++) {
    auto &s = q->colors[i]; cf[i] = formatOf(s.format).vk; uint32_t m = s.writeMask;   // Metal counts from alpha
    ba[i] = {s.blend, blendOf(s.srcRGB), blendOf(s.dstRGB), opOf(s.rgbOp), blendOf(s.srcAlpha), blendOf(s.dstAlpha), opOf(s.alphaOp),
             VkColorComponentFlags((m & 8 ? VK_COLOR_COMPONENT_R_BIT : 0) | (m & 4 ? VK_COLOR_COMPONENT_G_BIT : 0) | (m & 2 ? VK_COLOR_COMPONENT_B_BIT : 0) | (m & 1 ? VK_COLOR_COMPONENT_A_BIT : 0))};
  }
  VkPipelineColorBlendStateCreateInfo cb{VK_STRUCTURE_TYPE_PIPELINE_COLOR_BLEND_STATE_CREATE_INFO}; cb.attachmentCount = q->colorCount; cb.pAttachments = ba;
  VkDynamicState dy[] = {VK_DYNAMIC_STATE_VIEWPORT, VK_DYNAMIC_STATE_SCISSOR, VK_DYNAMIC_STATE_DEPTH_BIAS, VK_DYNAMIC_STATE_BLEND_CONSTANTS, VK_DYNAMIC_STATE_CULL_MODE, VK_DYNAMIC_STATE_FRONT_FACE,
    VK_DYNAMIC_STATE_PRIMITIVE_TOPOLOGY, VK_DYNAMIC_STATE_DEPTH_TEST_ENABLE, VK_DYNAMIC_STATE_DEPTH_WRITE_ENABLE, VK_DYNAMIC_STATE_DEPTH_COMPARE_OP, VK_DYNAMIC_STATE_DEPTH_BIAS_ENABLE};
  VkPipelineDynamicStateCreateInfo di{VK_STRUCTURE_TYPE_PIPELINE_DYNAMIC_STATE_CREATE_INFO}; di.dynamicStateCount = sizeof dy / sizeof *dy; di.pDynamicStates = dy;
  VkPipelineRenderingCreateInfo ri{VK_STRUCTURE_TYPE_PIPELINE_RENDERING_CREATE_INFO}; ri.colorAttachmentCount = q->colorCount; ri.pColorAttachmentFormats = cf; ri.depthAttachmentFormat = formatOf(q->depthFormat).vk;
  VkGraphicsPipelineCreateInfo g{VK_STRUCTURE_TYPE_GRAPHICS_PIPELINE_CREATE_INFO}; g.pNext = &ri; g.stageCount = p->fragment ? 2 : 1; g.pStages = st; g.pVertexInputState = &vi; g.pInputAssemblyState = &ia; g.pViewportState = &vp;
  g.pRasterizationState = &rs; g.pMultisampleState = &ms; g.pDepthStencilState = &ds; g.pColorBlendState = &cb; g.pDynamicState = &di; g.layout = p->layout;
  bool ok = check(vkCreateGraphicsPipelines(d->device, d->cache, 1, &g, nullptr, &p->pipeline), (std::string("Pipeline ") + q->vertex + "/" + nf).c_str());
  for (auto &s : st) if (s.module) vkDestroyShaderModule(d->device, s.module, nullptr);
  if (!ok) { delete p; return nullptr; }
  return p;
}
extern "C" RvPipeline *rvComputePipelineCreate(RvDevice *d, const char *name, const RvConstant *c, uint32_t n) {
  auto s = d->shaders.find(name); if (s == d->shaders.end()) { lastError = std::string("No shader named ") + name; return nullptr; }
  auto *p = new RvPipeline; p->d = d; p->compute = true; p->vertex = &s->second; p->name = name;
  if (!layouts(p)) { delete p; return nullptr; }
  Special sp; specialize(sp, s->second, c, n); std::string entry = std::string("e_") + name;
  VkComputePipelineCreateInfo i{VK_STRUCTURE_TYPE_COMPUTE_PIPELINE_CREATE_INFO}; i.layout = p->layout; i.stage = {VK_STRUCTURE_TYPE_PIPELINE_SHADER_STAGE_CREATE_INFO};
  i.stage.stage = VK_SHADER_STAGE_COMPUTE_BIT; i.stage.module = module(d, s->second, nullptr); i.stage.pName = entry.c_str(); i.stage.pSpecializationInfo = &sp.info;
  bool ok = check(vkCreateComputePipelines(d->device, d->cache, 1, &i, nullptr, &p->pipeline), name); vkDestroyShaderModule(d->device, i.stage.module, nullptr);
  if (!ok) { delete p; return nullptr; }
  return p;
}

// ---------------------------------------------------------------- render encoder
static void resetEncoder(RvCommands *c) { memset(c->slots, 0, sizeof c->slots); c->pipeline = nullptr; c->dirtyBuffers = c->dirtyTextures = true; }
extern "C" void rvRenderBegin(RvCommands *c, const RvPass *q) {
  resetEncoder(c); c->targets.clear(); c->color0 = nullptr; auto *d = c->d; VkExtent2D size{UINT32_MAX, UINT32_MAX};
  auto prepare = [&](const RvAttachment &a, bool resolve) {
    RvTexture *t = resolve ? a.resolve : a.texture; bool depth = isDepth(t);
    VkImageLayout to = depth ? VK_IMAGE_LAYOUT_DEPTH_ATTACHMENT_OPTIMAL : VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;
    bool whole = t->desc.mips <= 1 && t->desc.layers <= 1 && t->desc.depth <= 1, lose = (resolve || a.load != RvLoadLoad) && whole;
    Access write = depth ? depthWrite : colorWrite, before = depth ? depthWrite : colorWrite; before.stage |= anyRead.stage | VK_PIPELINE_STAGE_2_TRANSFER_BIT; before.access |= VK_ACCESS_2_TRANSFER_WRITE_BIT;
    if (resolve) { write.stage |= colorWrite.stage; write.access |= colorWrite.access; }
    imageBarrier(c->cmd, t, lose || t->fresh || t->desc.memoryless ? VK_IMAGE_LAYOUT_UNDEFINED : t->rest, to, before, write);
    t->fresh = false; c->targets.push_back({t, to}); c->keep(t);
    if (!resolve) { size.width = std::min(size.width, std::max(1u, t->desc.width >> a.level)); size.height = std::min(size.height, std::max(1u, t->desc.height >> a.level)); }
  };
  VkRenderingAttachmentInfo ca[4]{}, da{}; uint32_t n = q->colorCount;
  auto fill = [&](const RvAttachment &a) {
    VkRenderingAttachmentInfo r{VK_STRUCTURE_TYPE_RENDERING_ATTACHMENT_INFO}; if (!a.texture) return r;
    bool depth = isDepth(a.texture); prepare(a, false);
    r.imageView = targetView(a.texture, a.level, a.slice + a.plane); r.imageLayout = depth ? VK_IMAGE_LAYOUT_DEPTH_ATTACHMENT_OPTIMAL : VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;
    r.loadOp = a.load == RvLoadClear ? VK_ATTACHMENT_LOAD_OP_CLEAR : a.load == RvLoadLoad ? VK_ATTACHMENT_LOAD_OP_LOAD : VK_ATTACHMENT_LOAD_OP_DONT_CARE;
    r.storeOp = a.store == RvStoreStore || a.store == RvStoreBoth ? VK_ATTACHMENT_STORE_OP_STORE : VK_ATTACHMENT_STORE_OP_DONT_CARE;
    if (depth) r.clearValue.depthStencil = {a.clear[0], 0}; else memcpy(r.clearValue.color.float32, a.clear, 16);
    if (a.resolve && (a.store == RvStoreResolve || a.store == RvStoreBoth)) {
      prepare(a, true); r.resolveImageView = targetView(a.resolve, 0, 0); r.resolveImageLayout = r.imageLayout;
      r.resolveMode = !depth ? VK_RESOLVE_MODE_AVERAGE_BIT : a.resolveFilter == 1 && d->depthMin ? VK_RESOLVE_MODE_MIN_BIT : VK_RESOLVE_MODE_SAMPLE_ZERO_BIT;
    }
    return r;
  };
  for (uint32_t i = 0; i < n; i++) ca[i] = fill(q->colors[i]);
  if (q->depth.texture) da = fill(q->depth);
  c->color0 = n ? q->colors[0].texture : nullptr;
  VkRenderingInfo r{VK_STRUCTURE_TYPE_RENDERING_INFO}; r.renderArea.extent = size; r.layerCount = 1; r.colorAttachmentCount = n; r.pColorAttachments = ca; r.pDepthAttachment = q->depth.texture ? &da : nullptr;
  c->size = size; stampBegin(c); vkCmdBeginRendering(c->cmd, &r);
  rvRenderViewport(c, 0, 0, size.width, size.height, 0, 1); rvRenderScissor(c, 0, 0, size.width, size.height);
  rvRenderDepth(c, VK_COMPARE_OP_ALWAYS, false); rvRenderCull(c, 0); rvRenderFront(c, false); rvRenderDepthBias(c, 0, 0, 0); rvRenderBlendColor(c, 0, 0, 0, 0);
}
extern "C" void rvRenderEnd(RvCommands *c) {
  vkCmdEndRendering(c->cmd); stampEnd(c);
  for (auto &[t, layout] : c->targets) {
    if (t->desc.memoryless) continue;
    Access read = isDepth(t) ? anyRead : Access{VK_PIPELINE_STAGE_2_FRAGMENT_SHADER_BIT | VK_PIPELINE_STAGE_2_COMPUTE_SHADER_BIT, VK_ACCESS_2_SHADER_READ_BIT};
    read.stage |= VK_PIPELINE_STAGE_2_TRANSFER_BIT | (isDepth(t) ? depthWrite.stage : colorWrite.stage); read.access |= VK_ACCESS_2_TRANSFER_READ_BIT | (isDepth(t) ? depthWrite.access : colorWrite.access);
    Access wrote = isDepth(t) ? depthWrite : colorWrite; if (isDepth(t)) { wrote.stage |= colorWrite.stage; wrote.access |= colorWrite.access; }
    if (t->rest != layout) imageBarrier(c->cmd, t, layout, t->rest, wrote, read);
  }
  // Fragment shaders may leave notes in a buffer for the next pass.
  memoryBarrier(c->cmd, {VK_PIPELINE_STAGE_2_FRAGMENT_SHADER_BIT, VK_ACCESS_2_SHADER_WRITE_BIT}, {VK_PIPELINE_STAGE_2_FRAGMENT_SHADER_BIT | VK_PIPELINE_STAGE_2_COMPUTE_SHADER_BIT | VK_PIPELINE_STAGE_2_TRANSFER_BIT, VK_ACCESS_2_SHADER_READ_BIT | VK_ACCESS_2_TRANSFER_READ_BIT});
  resetEncoder(c);
}
extern "C" void rvRenderPipeline(RvCommands *c, RvPipeline *p) {
  if (!p || c->pipeline == p) return;
  if (c->timing && c->marks.back().name.empty()) c->marks.back().name = p->name + " " + std::to_string(c->size.width) + "x" + std::to_string(c->size.height);
  c->pipeline = p; c->keep(p); c->dirtyBuffers = c->dirtyTextures = true;
  vkCmdBindPipeline(c->cmd, VK_PIPELINE_BIND_POINT_GRAPHICS, p->pipeline);
  if (c->d->samplers) vkCmdBindDescriptorSets(c->cmd, VK_PIPELINE_BIND_POINT_GRAPHICS, p->layout, 1, 1, &c->d->samplers, 0, nullptr);
}
extern "C" void rvRenderDepth(RvCommands *c, uint32_t compare, bool write) {
  vkCmdSetDepthTestEnable(c->cmd, compare != 7 || write); vkCmdSetDepthWriteEnable(c->cmd, write); vkCmdSetDepthCompareOp(c->cmd, compareOf(compare));
}
extern "C" void rvRenderDepthBias(RvCommands *c, float bias, float slope, float clamp) {
  vkCmdSetDepthBiasEnable(c->cmd, bias != 0 || slope != 0); vkCmdSetDepthBias(c->cmd, bias, clamp, slope);
}
extern "C" void rvRenderCull(RvCommands *c, uint32_t m) { vkCmdSetCullMode(c->cmd, m == 1 ? VK_CULL_MODE_FRONT_BIT : m == 2 ? VK_CULL_MODE_BACK_BIT : VK_CULL_MODE_NONE); }
extern "C" void rvRenderFront(RvCommands *c, bool ccw) { vkCmdSetFrontFace(c->cmd, ccw ? VK_FRONT_FACE_COUNTER_CLOCKWISE : VK_FRONT_FACE_CLOCKWISE); }
extern "C" void rvRenderViewport(RvCommands *c, double x, double y, double w, double h, double n, double f) {
  VkViewport v{float(x), float(y + h), float(w), float(-h), float(n), float(f)};   // Metal's clip space points up
  vkCmdSetViewport(c->cmd, 0, 1, &v);
}
extern "C" void rvRenderScissor(RvCommands *c, uint32_t x, uint32_t y, uint32_t w, uint32_t h) { VkRect2D r{{int32_t(x), int32_t(y)}, {w, h}}; vkCmdSetScissor(c->cmd, 0, 1, &r); }
extern "C" void rvRenderBlendColor(RvCommands *c, float r, float g, float b, float a) { float v[4] = {r, g, b, a}; vkCmdSetBlendConstants(c->cmd, v); }
extern "C" void rvSetBuffer(RvCommands *c, int stage, RvBuffer *b, size_t offset, uint32_t index) {
  auto &s = c->slots[stage == 1]; if (index >= 32) return;
  if (b && s.owners[index] != b) c->keep(b);
  s.owners[index] = b; s.buffers[index] = b ? b->address + offset : 0; c->dirtyBuffers = true;
}
extern "C" void rvSetBufferOffset(RvCommands *c, int stage, size_t offset, uint32_t index) {
  auto &s = c->slots[stage == 1]; if (index < 32 && s.owners[index]) { s.buffers[index] = s.owners[index]->address + offset; c->dirtyBuffers = true; }
}
extern "C" void rvSetBytes(RvCommands *c, int stage, const void *bytes, size_t n, uint32_t index) {
  auto &s = c->slots[stage == 1]; if (index >= 32) return;
  s.owners[index] = nullptr; s.buffers[index] = arena(c, bytes, n); c->dirtyBuffers = true;
}
extern "C" void rvSetTexture(RvCommands *c, int stage, RvTexture *t, uint32_t index) {
  auto &s = c->slots[stage == 1]; if (index >= 32 || s.textures[index] == t) return;
  c->keep(t); s.textures[index] = t; c->dirtyTextures = true;
}
static bool suits(const RvTexture *t, Kind k) {
  if (!t) return false;
  bool array = k == Tex2A || k == RwTex2A || k == RoTex2A, deep = k == Tex3 || k == RwTex3, depth = k == Dep2 || k == RoDep2;
  return (t->desc.type == RvTex2DArray) == array && (t->desc.type == RvTex3D) == deep && isDepth(t) == depth && (typeOf(k) != VK_DESCRIPTOR_TYPE_STORAGE_IMAGE || t->storage) && t->desc.type != RvTex2DMultisample;
}
static bool flush(RvCommands *c) {
  auto *p = c->pipeline; if (!p) return false;
  if (c->dirtyBuffers) {
    uint64_t pc[32]; uint32_t lo = 0, hi = 32;
    for (auto [slot, at] : p->vertex->buffers) { auto a = c->slots[0].buffers[slot]; pc[at] = a ? a : c->d->zeros->address; lo = std::max<uint32_t>(lo, at + 1); }
    if (p->fragment) for (auto [slot, at] : p->fragment->buffers) { auto a = c->slots[1].buffers[slot]; pc[at] = a ? a : c->d->zeros->address; hi = std::min<uint32_t>(hi, at); }
    if (lo) vkCmdPushConstants(c->cmd, p->layout, VK_SHADER_STAGE_ALL, 0, lo * 8, pc);
    if (hi < 32) vkCmdPushConstants(c->cmd, p->layout, VK_SHADER_STAGE_ALL, hi * 8, (32 - hi) * 8, pc + hi);
    c->dirtyBuffers = false;
  }
  if (c->dirtyTextures) {
    VkDescriptorImageInfo info[64]; VkWriteDescriptorSet w[64]; uint32_t n = 0;
    auto add = [&](const Shader *s, int stage, uint32_t base) {
      auto at = [&](uint8_t slot, Kind kind) {
        RvTexture *t = c->slots[stage].textures[slot]; if (suits(t, kind)) return t;
        if (t) LOG("Texture %d does not suit kind %d", slot, kind); return c->d->blanks[kind];
      };
      if (s) for (auto &q : s->pairs) {
        RvTexture *t = at(q.slot, q.kind); info[n] = {c->d->made[q.sampler], t->view, t->rest};
        w[n] = {VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET}; w[n].dstBinding = q.binding; w[n].descriptorCount = 1; w[n].descriptorType = VK_DESCRIPTOR_TYPE_COMBINED_IMAGE_SAMPLER; w[n].pImageInfo = &info[n]; n++;
      }
      if (s) for (auto [slot, kind] : s->textures) {
        RvTexture *t = kind == Fetch ? c->color0 : at(slot, kind);
        bool store = typeOf(kind) == VK_DESCRIPTOR_TYPE_STORAGE_IMAGE;
        info[n] = {VK_NULL_HANDLE, store ? t->storage : t->view, store ? VK_IMAGE_LAYOUT_GENERAL : t->rest};
        w[n] = {VK_STRUCTURE_TYPE_WRITE_DESCRIPTOR_SET}; w[n].dstBinding = slot + (kind == Fetch ? 0 : base); w[n].descriptorCount = 1; w[n].descriptorType = typeOf(kind); w[n].pImageInfo = &info[n]; n++;
      }
    };
    add(p->vertex, 0, 0); add(p->fragment, 1, 32);
    if (n) c->d->push(c->cmd, p->compute ? VK_PIPELINE_BIND_POINT_COMPUTE : VK_PIPELINE_BIND_POINT_GRAPHICS, p->layout, 0, n, w);
    c->dirtyTextures = false;
  }
  return true;
}
static VkPrimitiveTopology topology(uint32_t p) {   // Points and lines are not used
  return p == 4 ? VK_PRIMITIVE_TOPOLOGY_TRIANGLE_STRIP : VK_PRIMITIVE_TOPOLOGY_TRIANGLE_LIST;
}
extern "C" void rvDraw(RvCommands *c, uint32_t primitive, uint32_t start, uint32_t count, uint32_t instances, uint32_t base) {
  if (!count || !instances || !flush(c)) return;
  if (c->timing) c->marks.back().draws++;
  vkCmdSetPrimitiveTopology(c->cmd, topology(primitive)); vkCmdDraw(c->cmd, count, instances, start, base);
}
extern "C" void rvDrawIndexed(RvCommands *c, uint32_t primitive, uint32_t count, bool wide, RvBuffer *b, size_t offset, uint32_t instances, int32_t baseVertex, uint32_t base) {
  if (!count || !instances || !b || !flush(c)) return;
  if (c->timing) c->marks.back().draws++;
  c->keep(b); vkCmdSetPrimitiveTopology(c->cmd, topology(primitive));
  vkCmdBindIndexBuffer(c->cmd, b->buffer, offset, wide ? VK_INDEX_TYPE_UINT32 : VK_INDEX_TYPE_UINT16); vkCmdDrawIndexed(c->cmd, count, instances, 0, baseVertex, base);
}

// ---------------------------------------------------------------- compute and blits
extern "C" void rvComputeBegin(RvCommands *c) { resetEncoder(c); memoryBarrier(c->cmd, everything, computeAll); stampBegin(c); }
extern "C" void rvComputePipeline(RvCommands *c, RvPipeline *p) {
  if (c->timing && c->marks.back().name.empty()) c->marks.back().name = p->name;
  c->pipeline = p; c->keep(p); c->dirtyBuffers = c->dirtyTextures = true; vkCmdBindPipeline(c->cmd, VK_PIPELINE_BIND_POINT_COMPUTE, p->pipeline);
  if (c->d->samplers) vkCmdBindDescriptorSets(c->cmd, VK_PIPELINE_BIND_POINT_COMPUTE, p->layout, 1, 1, &c->d->samplers, 0, nullptr);
}
extern "C" void rvDispatch(RvCommands *c, uint32_t x, uint32_t y, uint32_t z) {
  if (!flush(c)) return;
  uint32_t grid[4] = {x, y, z, 0}; vkCmdPushConstants(c->cmd, c->pipeline->layout, VK_SHADER_STAGE_ALL, 240, 16, grid);
  auto *g = c->pipeline->vertex->group; vkCmdDispatch(c->cmd, (x + g[0] - 1) / g[0], (y + g[1] - 1) / g[1], (z + g[2] - 1) / g[2]);
  memoryBarrier(c->cmd, computeAll, computeAll);
}
extern "C" void rvComputeEnd(RvCommands *c) { memoryBarrier(c->cmd, computeAll, everything); stampEnd(c); resetEncoder(c); }
extern "C" void rvBlitMipmaps(RvCommands *c, RvTexture *t) {
  c->keep(t); int32_t w = int32_t(t->desc.width), h = int32_t(t->desc.height); uint32_t levels = t->desc.mips;
  if (levels < 2) return;
  Access from = everything; imageBarrier(c->cmd, t, t->rest, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, from, transfer);
  for (uint32_t i = 1; i < levels; i++) {
    imageBarrier(c->cmd, t, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, transfer, transfer, i - 1, 1);
    int32_t nw = std::max(1, w / 2), nh = std::max(1, h / 2);
    VkImageBlit b{}; b.srcSubresource = {t->aspect, i - 1, 0, t->desc.layers}; b.srcOffsets[1] = {w, h, 1}; b.dstSubresource = {t->aspect, i, 0, t->desc.layers}; b.dstOffsets[1] = {nw, nh, 1};
    vkCmdBlitImage(c->cmd, t->image, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, t->image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, 1, &b, VK_FILTER_LINEAR); w = nw; h = nh;
  }
  imageBarrier(c->cmd, t, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, t->rest, transfer, everything, 0, levels - 1);
  imageBarrier(c->cmd, t, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, t->rest, transfer, everything, levels - 1, 1);
}
extern "C" void rvBlitTexture(RvCommands *c, RvTexture *from, uint32_t fs, uint32_t fl, const uint32_t fo[3], const uint32_t size[3], RvTexture *to, uint32_t ts, uint32_t tl, const uint32_t o[3]) {
  c->keep(from); c->keep(to);
  imageBarrier(c->cmd, from, from->rest, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, everything, transfer); imageBarrier(c->cmd, to, to->rest, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, everything, transfer);
  VkImageCopy k{}; k.srcSubresource = {from->aspect, fl, fs, 1}; k.dstSubresource = {to->aspect, tl, ts, 1}; k.srcOffset = {int32_t(fo[0]), int32_t(fo[1]), int32_t(fo[2])}; k.dstOffset = {int32_t(o[0]), int32_t(o[1]), int32_t(o[2])}; k.extent = {size[0], size[1], std::max(1u, size[2])};
  vkCmdCopyImage(c->cmd, from->image, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, to->image, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, 1, &k);
  imageBarrier(c->cmd, from, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, from->rest, transfer, everything); imageBarrier(c->cmd, to, VK_IMAGE_LAYOUT_TRANSFER_DST_OPTIMAL, to->rest, transfer, everything);
}
extern "C" void rvBlitTextureToBuffer(RvCommands *c, RvTexture *from, uint32_t slice, uint32_t level, const uint32_t o[3], const uint32_t size[3], RvBuffer *to, size_t offset, size_t perRow) {
  c->keep(from); c->keep(to); imageBarrier(c->cmd, from, from->rest, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, everything, transfer);
  VkBufferImageCopy k{}; k.bufferOffset = offset; k.bufferRowLength = uint32_t(perRow / formatOf(from->desc.format).bytes); k.imageSubresource = {from->aspect, level, slice, 1}; k.imageOffset = {int32_t(o[0]), int32_t(o[1]), int32_t(o[2])}; k.imageExtent = {size[0], size[1], std::max(1u, size[2])};
  vkCmdCopyImageToBuffer(c->cmd, from->image, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, to->buffer, 1, &k); imageBarrier(c->cmd, from, VK_IMAGE_LAYOUT_TRANSFER_SRC_OPTIMAL, from->rest, transfer, everything);
}
extern "C" void rvBlitBuffer(RvCommands *c, RvBuffer *from, size_t fo, RvBuffer *to, size_t o, size_t size) {
  c->keep(from); c->keep(to); memoryBarrier(c->cmd, everything, transfer); VkBufferCopy k{fo, o, size}; vkCmdCopyBuffer(c->cmd, from->buffer, to->buffer, 1, &k); memoryBarrier(c->cmd, transfer, everything);
}
extern "C" void rvBlitFill(RvCommands *c, RvBuffer *b, size_t offset, size_t size, uint8_t v) {
  c->keep(b); memoryBarrier(c->cmd, everything, transfer); vkCmdFillBuffer(c->cmd, b->buffer, offset, size & ~size_t(3), v * 0x01010101u); memoryBarrier(c->cmd, transfer, everything);
}

// ---------------------------------------------------------------- the window
#if defined(__ANDROID__)
static bool build(RvSurface *s) {
  auto *d = s->d; std::lock_guard<std::mutex> g(d->lock); s->drop();
  VkSurfaceCapabilitiesKHR cap; if (vkGetPhysicalDeviceSurfaceCapabilitiesKHR(d->physical, s->surface, &cap) != VK_SUCCESS || !cap.currentExtent.width) return false;
  uint32_t n = 0; vkGetPhysicalDeviceSurfaceFormatsKHR(d->physical, s->surface, &n, nullptr); std::vector<VkSurfaceFormatKHR> fs(n); vkGetPhysicalDeviceSurfaceFormatsKHR(d->physical, s->surface, &n, fs.data());
  VkSurfaceFormatKHR pick = fs[0]; for (auto &f : fs) if (f.format == VK_FORMAT_R8G8B8A8_UNORM && f.colorSpace == VK_COLOR_SPACE_SRGB_NONLINEAR_KHR) { pick = f; break; }
  s->format = pick.format; s->rvFormat = RvBGRA8Unorm; s->size = cap.currentExtent;
  VkSwapchainCreateInfoKHR c{VK_STRUCTURE_TYPE_SWAPCHAIN_CREATE_INFO_KHR}; c.surface = s->surface; c.minImageCount = std::max(cap.minImageCount, 3u); if (cap.maxImageCount) c.minImageCount = std::min(c.minImageCount, cap.maxImageCount);
  c.imageFormat = pick.format; c.imageColorSpace = pick.colorSpace; c.imageExtent = cap.currentExtent; c.imageArrayLayers = 1; c.imageUsage = VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT | VK_IMAGE_USAGE_TRANSFER_DST_BIT;
  c.preTransform = cap.supportedTransforms & VK_SURFACE_TRANSFORM_IDENTITY_BIT_KHR ? VK_SURFACE_TRANSFORM_IDENTITY_BIT_KHR : cap.currentTransform; c.compositeAlpha = cap.supportedCompositeAlpha & VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR ? VK_COMPOSITE_ALPHA_OPAQUE_BIT_KHR : VK_COMPOSITE_ALPHA_INHERIT_BIT_KHR;
  c.presentMode = VK_PRESENT_MODE_FIFO_KHR; c.clipped = VK_TRUE; c.oldSwapchain = s->chain; VkSwapchainKHR made;
  if (!check(vkCreateSwapchainKHR(d->device, &c, nullptr, &made), "Window")) return false;
  if (s->chain) vkDestroySwapchainKHR(d->device, s->chain, nullptr);
  s->chain = made; vkGetSwapchainImagesKHR(d->device, made, &n, nullptr); std::vector<VkImage> im(n); vkGetSwapchainImagesKHR(d->device, made, &n, im.data());
  VkSemaphoreCreateInfo sc{VK_STRUCTURE_TYPE_SEMAPHORE_CREATE_INFO};
  for (auto i : im) {
    auto *t = new RvTexture; t->d = d; t->desc = {RvTex2D, s->rvFormat, s->size.width, s->size.height, 1, 1, 1, 1, RvUsageTarget, false}; t->format = s->format; t->aspect = VK_IMAGE_ASPECT_COLOR_BIT; t->image = i; t->owned = false; t->rest = VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL;
    s->images.push_back(t); VkSemaphore x; vkCreateSemaphore(d->device, &sc, nullptr, &x); s->drawn.push_back(x);
  }
  for (auto &x : s->ready) if (!x) vkCreateSemaphore(d->device, &sc, nullptr, &x);
  s->stale = false; LOG("Window %ux%u, %u images", s->size.width, s->size.height, n); return true;
}
extern "C" RvSurface *rvSurfaceCreate(RvDevice *d, void *window) {
  auto *s = new RvSurface; s->d = d; VkAndroidSurfaceCreateInfoKHR a{VK_STRUCTURE_TYPE_ANDROID_SURFACE_CREATE_INFO_KHR}; a.window = (ANativeWindow *)window;
  if (!check(vkCreateAndroidSurfaceKHR(d->instance, &a, nullptr, &s->surface), "Window surface")) { s->surface = VK_NULL_HANDLE; delete s; return nullptr; }
  VkBool32 ok = false; vkGetPhysicalDeviceSurfaceSupportKHR(d->physical, d->family, s->surface, &ok); if (!ok) { lastError = "Window not supported"; delete s; return nullptr; }
  return s;
}
extern "C" RvTexture *rvSurfaceNext(RvSurface *s) {
  for (int tries = 0; tries < 2; tries++) {
    if (s->stale && !build(s)) return nullptr;
    // A semaphore may be reused only after the submission that waited for it. Four cover three frames in flight.
    VkSemaphore x = s->ready[s->turn]; VkResult r = vkAcquireNextImageKHR(s->d->device, s->chain, 100000000, x, VK_NULL_HANDLE, &s->current);
    if (r == VK_ERROR_OUT_OF_DATE_KHR) { s->stale = true; continue; }
    if (r != VK_SUCCESS && r != VK_SUBOPTIMAL_KHR) return nullptr;
    s->turn = (s->turn + 1) % s->ready.size(); s->acquired = x; s->images[s->current]->fresh = true; return retain(s->images[s->current]);
  }
  return nullptr;
}
#else
extern "C" RvSurface *rvSurfaceCreate(RvDevice *, void *) { lastError = "No window on this platform"; return nullptr; }
extern "C" RvTexture *rvSurfaceNext(RvSurface *) { return nullptr; }
#endif
extern "C" uint32_t rvSurfaceFormat(RvSurface *s) { return s->rvFormat; }
extern "C" void rvCommandsPresent(RvCommands *c, RvSurface *s) {
  imageBarrier(c->cmd, s->images[s->current], VK_IMAGE_LAYOUT_COLOR_ATTACHMENT_OPTIMAL, VK_IMAGE_LAYOUT_PRESENT_SRC_KHR, colorWrite, {VK_PIPELINE_STAGE_2_ALL_COMMANDS_BIT, 0});
  c->present = s; c->image = s->current; c->keep(s);
}

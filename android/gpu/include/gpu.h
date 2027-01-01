// Vulkan behind the small part of Metal that the renderer uses. Plain C so Swift can import it.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct RvDevice RvDevice;
typedef struct RvBuffer RvBuffer;
typedef struct RvTexture RvTexture;
typedef struct RvPipeline RvPipeline;
typedef struct RvCommands RvCommands;
typedef struct RvSurface RvSurface;

// Every object except RvDevice starts with one reference. Command buffers keep what they use.
void rvRetain(void *object);
void rvRelease(void *object);

RvDevice *rvDeviceCreate(const void *shaders, size_t size, const char *cachePath, bool validate);
const char *rvDeviceName(RvDevice *d);
const char *rvDeviceError(void);            // Why the last call returned NULL
bool rvDeviceSamples(RvDevice *d, int count);
void rvDeviceSaveCache(RvDevice *d);
void rvDeviceWaitIdle(RvDevice *d);
/// What the graphics processor spent on each kind of pass since the last call, per frame, slowest first.
size_t rvDeviceTimes(RvDevice *d, double frames, char *out, size_t room);

RvBuffer *rvBufferCreate(RvDevice *d, const void *bytes, size_t length);
void *rvBufferContents(RvBuffer *b);
size_t rvBufferLength(RvBuffer *b);

enum { RvTex2D, RvTex2DArray, RvTex2DMultisample, RvTex3D };
enum { RvUsageRead = 1, RvUsageWrite = 2, RvUsageTarget = 4 };
enum { RvR8Unorm = 10, RvRG8Sint = 34, RvRG16Float = 65, RvRGBA8Unorm = 70, RvRGBA8UnormSrgb = 71, RvBGRA8Unorm = 80, RvBGRA8UnormSrgb = 81,
       RvRGBA16Float = 115, RvRGBA32Float = 125, RvR16Float = 25, RvR32Float = 55, RvRG8Unorm = 30, RvASTC6x6Srgb = 190 + 0, RvASTC6x6 = 210, RvDepth16 = 250, RvDepth32Float = 252 };
typedef struct { uint32_t type, format, width, height, depth, mips, layers, samples, usage; bool memoryless; } RvTextureDesc;
RvTexture *rvTextureCreate(RvDevice *d, const RvTextureDesc *desc);
void rvTextureReplace(RvTexture *t, uint32_t x, uint32_t y, uint32_t z, uint32_t w, uint32_t h, uint32_t depth, uint32_t level, uint32_t slice,
                      const void *bytes, size_t bytesPerRow, size_t bytesPerImage);
void rvTextureGetBytes(RvTexture *t, void *bytes, size_t bytesPerRow, uint32_t x, uint32_t y, uint32_t w, uint32_t h, uint32_t level);

typedef struct { uint32_t index, type, bits; } RvConstant;  // type: 0 bool, 1 uint, 2 float, 3 int
typedef struct { uint32_t format, writeMask; bool blend; uint32_t rgbOp, alphaOp, srcRGB, dstRGB, srcAlpha, dstAlpha; } RvColorState;
typedef struct {
  const char *vertex, *fragment;
  const RvConstant *vertexConstants, *fragmentConstants;
  uint32_t vertexConstantCount, fragmentConstantCount;
  RvColorState colors[4];
  uint32_t colorCount, depthFormat, samples;
  bool alphaToCoverage;
} RvPipelineDesc;
bool rvFunctionExists(RvDevice *d, const char *name);
RvPipeline *rvPipelineCreate(RvDevice *d, const RvPipelineDesc *desc);
RvPipeline *rvComputePipelineCreate(RvDevice *d, const char *name, const RvConstant *constants, uint32_t count);

typedef void (*RvDone)(void *context, double gpuStart, double gpuEnd, bool failed);
RvCommands *rvCommandsCreate(RvDevice *d);
void rvCommandsOnDone(RvCommands *c, RvDone done, void *context);
void rvCommandsCommit(RvCommands *c);
void rvCommandsWait(RvCommands *c);

enum { RvLoadDontCare, RvLoadLoad, RvLoadClear };
enum { RvStoreDontCare, RvStoreStore, RvStoreResolve, RvStoreBoth };
typedef struct { RvTexture *texture, *resolve; uint32_t level, slice, plane, load, store, resolveFilter; float clear[4]; } RvAttachment;
typedef struct { RvAttachment colors[4]; uint32_t colorCount; RvAttachment depth; } RvPass;
void rvRenderBegin(RvCommands *c, const RvPass *pass);
void rvRenderEnd(RvCommands *c);
void rvRenderPipeline(RvCommands *c, RvPipeline *p);
void rvRenderDepth(RvCommands *c, uint32_t compare, bool write);
void rvRenderDepthBias(RvCommands *c, float bias, float slope, float clamp);
void rvRenderCull(RvCommands *c, uint32_t mode);               // 0 none, 1 front, 2 back
void rvRenderFront(RvCommands *c, bool counterClockwise);
void rvRenderViewport(RvCommands *c, double x, double y, double w, double h, double n, double f);
void rvRenderScissor(RvCommands *c, uint32_t x, uint32_t y, uint32_t w, uint32_t h);
void rvRenderBlendColor(RvCommands *c, float r, float g, float b, float a);
// stage: 0 vertex, 1 fragment, 2 compute
void rvSetBuffer(RvCommands *c, int stage, RvBuffer *b, size_t offset, uint32_t index);
void rvSetBufferOffset(RvCommands *c, int stage, size_t offset, uint32_t index);
void rvSetBytes(RvCommands *c, int stage, const void *bytes, size_t length, uint32_t index);
void rvSetTexture(RvCommands *c, int stage, RvTexture *t, uint32_t index);
void rvDraw(RvCommands *c, uint32_t primitive, uint32_t start, uint32_t count, uint32_t instances, uint32_t baseInstance);
void rvDrawIndexed(RvCommands *c, uint32_t primitive, uint32_t count, bool wide, RvBuffer *indices, size_t offset, uint32_t instances, int32_t baseVertex, uint32_t baseInstance);

void rvComputeBegin(RvCommands *c);
void rvComputePipeline(RvCommands *c, RvPipeline *p);
void rvDispatch(RvCommands *c, uint32_t gridX, uint32_t gridY, uint32_t gridZ);   // In threads
void rvComputeEnd(RvCommands *c);

void rvBlitMipmaps(RvCommands *c, RvTexture *t);
void rvBlitTexture(RvCommands *c, RvTexture *from, uint32_t fromSlice, uint32_t fromLevel, const uint32_t fromOrigin[3], const uint32_t size[3],
                   RvTexture *to, uint32_t toSlice, uint32_t toLevel, const uint32_t toOrigin[3]);
void rvBlitBuffer(RvCommands *c, RvBuffer *from, size_t fromOffset, RvBuffer *to, size_t toOffset, size_t size);
void rvBlitFill(RvCommands *c, RvBuffer *b, size_t offset, size_t size, uint8_t value);
void rvBlitTextureToBuffer(RvCommands *c, RvTexture *from, uint32_t slice, uint32_t level, const uint32_t origin[3], const uint32_t size[3], RvBuffer *to, size_t offset, size_t bytesPerRow);

// The one real window. nativeWindow is an ANativeWindow.
RvSurface *rvSurfaceCreate(RvDevice *d, void *nativeWindow);
RvTexture *rvSurfaceNext(RvSurface *s);                         // NULL: try again next frame
uint32_t rvSurfaceFormat(RvSurface *s);
void rvCommandsPresent(RvCommands *c, RvSurface *s);

#ifdef __cplusplus
}
#endif

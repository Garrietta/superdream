# The C and C++ half of the Android app: emulator core, game readers and the Vulkan layer.
# Needs -DMGBA=path/to/mgba-0.10.5 and -DLIBS=the folder fetch.sh filled.
cmake_minimum_required(VERSION 3.22)
project(reverie_native C CXX)
set(ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../..)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_POLICY_VERSION_MINIMUM 3.5)

set(LIBMGBA_ONLY ON CACHE BOOL "" FORCE)
set(BUILD_STATIC ON CACHE BOOL "" FORCE)
set(BUILD_SHARED OFF CACHE BOOL "" FORCE)
add_subdirectory(${MGBA} mgba EXCLUDE_FROM_ALL)

# Compression, and the 2D drawing library behind menus and text.
file(GLOB LZFSE ${LIBS}/lzfse/src/lz*.c)
list(FILTER LZFSE EXCLUDE REGEX "lzfse_main\\.c$")
file(GLOB BROTLI ${LIBS}/brotli/c/common/*.c ${LIBS}/brotli/c/dec/*.c ${LIBS}/brotli/c/enc/*.c)
add_library(reverie_compression STATIC compression/compression.c ${LZFSE} ${BROTLI})
target_include_directories(reverie_compression PUBLIC compression PRIVATE ${LIBS}/lzfse/src ${LIBS}/brotli/c/include)
file(GLOB PLUTOVG ${LIBS}/plutovg/source/*.c)
# The reading half of WebP, for the textures of imported models.
file(GLOB WEBP ${LIBS}/webp/src/dec/*.c ${LIBS}/webp/src/dsp/*.c ${LIBS}/webp/src/utils/*.c)
list(FILTER WEBP EXCLUDE REGEX "/(enc|cost|lossless_enc|bit_writer|huffman_encode|quant_levels_utils)[a-z0-9_]*\\.c$")
add_library(reverie_vector STATIC vector_image.c ${PLUTOVG} ${WEBP})
target_compile_definitions(reverie_vector PUBLIC PLUTOVG_BUILD_STATIC PRIVATE PLUTOVG_BUILD)
target_include_directories(reverie_vector PUBLIC ${LIBS}/plutovg/include ${CMAKE_CURRENT_SOURCE_DIR} PRIVATE ${LIBS}/plutovg/source ${LIBS}/webp ${LIBS}/webp/src)
set_target_properties(reverie_compression reverie_vector PROPERTIES C_STANDARD 11)

# Reads compressed meshes in the models a player imports.
file(GLOB_RECURSE DRACO ${LIBS}/draco/draco/*.cc)
add_library(reverie_models STATIC ${ROOT}/ios/Import/GLB/DracoBridge.cpp ${DRACO})
target_include_directories(reverie_models PRIVATE ${ROOT}/ios/Import/GLB SYSTEM PRIVATE ${LIBS}/draco)
set_target_properties(reverie_models PROPERTIES CXX_STANDARD 17)
# Everything the Swift code links.
add_custom_target(reverie_all DEPENDS reverie_core reverie_gpu reverie_vector reverie_compression reverie_models)
if(ANDROID)
  add_library(reverie_bridge STATIC ${ROOT}/android/host/bridge.cpp)
  target_include_directories(reverie_bridge PRIVATE ${ROOT}/android/host)
  set_target_properties(reverie_bridge PROPERTIES CXX_STANDARD 20)
  add_dependencies(reverie_all reverie_bridge)
endif()

file(GLOB READERS CONFIGURE_DEPENDS ${ROOT}/ios/Packages/Emerald/Sources/*.c)
if(NOT CMAKE_SYSTEM_PROCESSOR MATCHES "aarch64|arm64")
  list(FILTER READERS EXCLUDE REGEX "/Packs\\.c$")   # Written for ARM only
endif()
add_library(reverie_core STATIC ${ROOT}/ios/Console/Core.c ${READERS})
target_include_directories(reverie_core PUBLIC ${ROOT}/ios/Platform/Core ${ROOT}/ios/Packages/Emerald/Sources
  PRIVATE ${MGBA}/include ${CMAKE_CURRENT_BINARY_DIR}/mgba/include)
# The core's headers change shape with its build options, so both sides must agree.
target_compile_definitions(reverie_core PRIVATE $<TARGET_PROPERTY:mgba,COMPILE_DEFINITIONS>)
set_target_properties(reverie_core PROPERTIES C_STANDARD 17)
target_link_libraries(reverie_core PUBLIC mgba reverie_compression)

add_library(reverie_gpu STATIC ${ROOT}/android/gpu/gpu.cpp)
target_include_directories(reverie_gpu PUBLIC ${ROOT}/android/gpu/include PRIVATE ${LIBS}/vma/include)
set_target_properties(reverie_gpu PROPERTIES CXX_STANDARD 20 CXX_STANDARD_REQUIRED ON)
if(ANDROID)
  target_link_libraries(reverie_gpu PUBLIC vulkan android log)
else()
  find_package(Vulkan REQUIRED)
  target_link_libraries(reverie_gpu PUBLIC Vulkan::Vulkan pthread)
  foreach(t pipelines arena)
    add_executable(${t} ${ROOT}/android/gpu/test/${t}.cpp)
    set_target_properties(${t} PROPERTIES CXX_STANDARD 20)
    target_link_libraries(${t} reverie_gpu)
  endforeach()
  add_executable(core_check ${ROOT}/android/native/core_check.c)
  target_link_libraries(core_check reverie_core)
  add_executable(compression_check compression/check.c)
  target_link_libraries(compression_check reverie_compression m)
endif()

# The C and C++ half of the Android app: emulator core, game readers and the Vulkan layer.
# Needs -DMGBA=path/to/mgba-0.10.5 and -DVMA=path/to/VulkanMemoryAllocator.
cmake_minimum_required(VERSION 3.22)
project(reverie_native C CXX)
set(ROOT ${CMAKE_CURRENT_SOURCE_DIR}/../..)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_POLICY_VERSION_MINIMUM 3.5)

set(LIBMGBA_ONLY ON CACHE BOOL "" FORCE)
set(BUILD_STATIC ON CACHE BOOL "" FORCE)
set(BUILD_SHARED OFF CACHE BOOL "" FORCE)
add_subdirectory(${MGBA} mgba EXCLUDE_FROM_ALL)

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
target_link_libraries(reverie_core PUBLIC mgba)

add_library(reverie_gpu STATIC ${ROOT}/android/gpu/gpu.cpp)
target_include_directories(reverie_gpu PUBLIC ${ROOT}/android/gpu/include PRIVATE ${VMA}/include)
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
endif()

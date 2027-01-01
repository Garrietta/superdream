# Reverie for Android

Reverie is an unofficial Android port of [superdream](https://github.com/achimala/superdream) by Anshu Chimala. It is not made, endorsed or supported by the original project. It uses its own name, icon and app ID, as the [branding guide](../TRADEMARKS.md) asks. The original [licenses](../LICENSING.md) still apply, including the noncommercial terms of the Emerald enhancement.

The plan is to compile the original Swift game code for Android rather than rewrite it, and to put stand-ins under it where iOS frameworks are missing. Files under `ios/` stay unmodified so that updates from the original merge cleanly.

| Part | State |
| --- | --- |
| `shaders` converts the Metal shaders to Vulkan | Done. All 214 entry points compile, validate and build pipelines. |
| `gpu` stands in for Metal | Works on a software driver. Not yet run on a phone. |
| `native` builds the emulator core and the C game readers | Works on Linux. Packs.c needs an ARM build. |
| Swift stand-ins for Metal, simd, UIKit, CoreGraphics, CoreText and ImageIO | Not started |
| The app itself, with import, pack download, controls, sound and saves | Not started |

Known gaps: one Outrage effect (`furyNight`) reads the picture it draws on, which needs an extra Vulkan feature.

## Build and test on Linux

Install clang, CMake, Ninja, spirv-tools, the Vulkan loader and Python 3.13 with `slangpy==0.43.1`, and clone VulkanMemoryAllocator v3.3.0. `.github/workflows/android.yml` has the exact commands.

    python3 -B android/shaders/build.py ios OUT          # Converts, compiles, validates and packs shaders.bin
    python3 -B android/shaders/verify_layout.py ios OUT  # Compares buffer layouts with Metal's rules
    HOST/pipelines OUT/shaders.bin                       # Builds a pipeline from every shader
    HOST/core_check GAME.gba SAVE.sav                    # Plays, saves, restores and compares

`android/shaders/patches.json` lists the few places where Vulkan needs different code. Each must match the original exactly once, so a changed shader stops the build instead of drawing wrongly.

# Reverie for Android

Reverie is an unofficial Android port of [superdream](https://github.com/achimala/superdream) by Anshu Chimala. It is not made, endorsed or supported by the original project. It uses its own name, icon and app ID, as the [branding guide](../TRADEMARKS.md) asks. The original [licenses](../LICENSING.md) still apply, including the noncommercial terms of the Emerald enhancement. [NOTICES.md](NOTICES.md) lists what the Android build adds.

The app runs the original Swift game code, compiled for Android. It is not a rewrite. Files under `ios/` stay unmodified so that updates from the original merge cleanly, and stand-ins take the place of the iPhone frameworks the code calls.

It needs an arm64 phone with Android 13 and Vulkan 1.3, your own Pokémon Emerald cartridge file, and the original project's public graphics download. Nothing from either is in this repository.

| Folder | What it does |
| --- | --- |
| `shaders` | Converts the Metal shaders to Vulkan. All of them compile and validate. |
| `gpu` | Stands in for Metal on Vulkan 1.3. |
| `swift/Shims` | Stands in for UIKit, Core Animation, Core Graphics, Core Text, simd and the rest. |
| `swift/prepare.py` | Lays the iPhone sources out as a Swift package, with the few edits a compiler without Objective-C needs. |
| `swift/Host` and `host` | Run the game in an Android window: frames, touch, sound and requests from the app. |
| `native` | Builds the emulator core, the C game readers and the small C libraries. |
| `app` | The Android app: adding the cartridge, getting the graphics, playing. |

## What has been checked

GitHub's ARM machines run the same game code on a software Vulkan driver after every change. There it installs the real graphics pack, draws the interface, and boots the project's homebrew sample, presses a key on the screen, leaves and comes back. Sound and vibration are not checked there. An emulator then installs the app and opens its first screen. It stops there, because the emulator's driver lacks a Vulkan feature the game needs. No cartridge is available there, so the 3D world itself has to be checked on a phone by someone who owns the game.

Known gaps:

- One Outrage effect (`furyNight`) reads the picture it draws on and needs an extra Vulkan feature.
- Overlapping outlines on the Fly map are not merged, so some shorelines may show inner lines.
- Importing your own 3D models and exporting saves have no Android screen yet.
- TalkBack cannot read the game's own menus yet.

## Build

`.github/workflows/android.yml` has the exact commands and versions. In short:

    sh android/native/fetch.sh LIBS && sh ios/Tools/mgba.sh
    python3 -B android/shaders/build.py ios SHADERS
    python3 -B android/assets.py ios SHADERS/shaders.bin ASSETS LIBS
    cmake -S android/native -B NATIVE ... && cmake --build NATIVE --target reverie_all
    python3 -B android/swift/prepare.py ios PACKAGE LIBS NATIVE
    cd PACKAGE && REVERIE_ANDROID=1 swift build -c release --swift-sdk ... --static-swift-stdlib --product Reverie
    cd android && gradle assembleRelease -Pnative=JNI -Passets=ASSETS

`app/dev.keystore` is a development key that anyone can read. It only lets one test build install over another. Use your own key for anything you hand out.

`shaders/patches.json` and the `EDITS` table in `swift/prepare.py` list the places where Android needs different code. Each must match the original exactly, so a changed original stops the build instead of going wrong quietly.

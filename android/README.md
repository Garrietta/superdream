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

GitHub's ARM machines run the same game code on a software Vulkan driver after every change. There it installs the real graphics pack, draws the interface, and boots the project's homebrew sample, presses a key on the screen, leaves and comes back. Sound and vibration are not checked there. An emulator then installs the app and opens its first screen. It stops there, because the emulator's driver lacks a Vulkan feature the game needs. It also draws four places of the 3D world and one wide view from scenes set by hand, and takes a few invented models through the whole import. No cartridge is available there, so battles and everything that depends on the story have to be checked on a phone by someone who owns the game.

Known gaps:

- One Outrage effect (`furyNight`) reads the picture it draws on and needs an extra Vulkan feature.
- Overlapping outlines on the Fly map are not merged, so some shorelines may show inner lines.
- Exporting saves has no Android screen yet.
- Your own characters don’t blink or show expressions, and the opening film and the trainer card keep the original ones.
- TalkBack cannot read the game's own menus yet.

## Your own Pokémon models

Home → **Use your own Pokémon models** takes `.glb` files, a `.zip`, a folder or the link to a public GitHub repository. Files are matched by National Pokédex number or name, such as `258.glb`, `mudkip.glb` or `258-shiny.glb`. They are downloaded and converted on the phone and never leave it. This repository contains none, and use only models you may use.

The original animates imported models of eight species. Here the others move as well:

- `swift/Game/Roles.swift` finds out from their names what the bones are (head, arm, tail and so on), and plays the general motion of the stand-in creatures on them. Arms held out to the sides come down first. Models without bones get a few from their shape.
- `swift/Game/Tailor.swift` lets a few more species use the hand-made animation that was written for the same skeleton, if the model survives a trial run of it.

## Speed

The log that the app can share has a line for every ten seconds of play: frames, the time for the game, the interface and each pass on the graphics chip. The picture is drawn with fewer pixels when the chip cannot keep up, down to 55 percent each way.

## Your own characters and items

Home → **Use your own character and item models** takes `.pmx` (MikuMikuDance), `.smd`, `.obj`, `.glb` and `.gltf` files with their pictures, as a `.zip` or a folder. They stay on the phone, and this repository contains none. Use only models you may use. The code is in `swift/Cast`:

- `Formats.swift` reads the formats, and `Tidy.swift` removes see-through layers and unfolds mirrored pictures.
- `Limbs.swift` recognises bones by name: Mixamo, VRM, Biped, Blender, MikuMikuDance and handheld games. A model without bones gets joints estimated from its shape.
- `Body.swift` turns the figure to the front, lets its arms down, and works out standing, walking, throwing and cycling poses with the hands and feet where the game expects them.
- `Roster.swift` says who can be replaced and matches files by name, such as `Steven.pmx` or `Hiker/model.smd`. Trainers of several classes share a figure in Emerald.
- `Thing.swift` and `Things.swift` do the same for items: the twelve kinds of Poké Ball, items on the ground, berries, boulders and more. A ball is stood upright by its colours and cut in two, so that it opens.
- `Wardrobe.swift` is the screen's state and writes finished figures in the format of the graphics pack.

`swift/Check/people.py` makes the invented figures and items that the automatic test uses.

**People outdoors** on the home screen sets how large people are in the field. The original draws them at 0.84 of their height. What they bump into keeps its size. In battles the other trainer now stands at their mark while they speak (`swift/Game/Rival.swift`), where the original camera looks at an empty place.

The original also leaves out the trees that its maps hold above and below their edges, which a tall screen shows as a wide strip of bare hills. `swift/Game/Outside.swift` draws them wherever no other map lies, and fills gaps with more of the nearest kind. Sea, sand and rock stay as they are.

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

On an Adreno 840 rooms and battles had no sunlight, roofs were blotchy and some eyes were black, while a software driver drew all of it right. `shaders/build.py` therefore changes three things in every shader. Since then, recordings from that phone show sunlight, smooth roofs and coloured eyes. Which of the three cured what is unknown:

- Shadow tests are worked out in the shader (`shadowTest` in `prelude.slang`) instead of with the built-in comparison. Chrome does the same on Qualcomm chips.
- Each picture is bound together with its sampler. The black eyes repeat their picture, and have exactly the colors they would get if the driver used the clamping sampler of the same shader instead.
- Clamp, min and max on vectors are done one component at a time, also like Chrome.

`RV_PLAIN=1` builds the shaders without these. The app carries that set too and uses it if the driver crashes on the other. Compiling the shaders with their functions kept apart (`-O0`) made the driver's own compiler crash, so don't.

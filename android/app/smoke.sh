#!/bin/bash
# smoke.sh APK OUT: install on a running emulator, start, and see whether the app is alive and what it shows.
id=io.github.garrietta.reverie; out=$2; mkdir -p "$out"
adb root >/dev/null; adb wait-for-device; echo "processor types: $(adb shell getprop ro.product.cpu.abilist)"
adb shell wm size 1968x2184; adb shell wm density 420   # An unfolded phone
adb install -r "$1" || exit 1
adb logcat -c; adb shell am start -W -n $id/.MainActivity
for i in 1 2 3 4 5 6; do sleep 10; adb exec-out screencap -p > "$out/home.png"; adb shell pidof $id >/dev/null || break; done
echo "--- graphics"; adb shell cmd gpu vkjson 2>/dev/null | grep -E '"(deviceName|apiVersion|driverInfo)"' | head -5
echo "--- the app's log"; adb shell cat /data/data/$id/files/log.txt | tail -60
echo "--- system log"; adb logcat -d -s Reverie:V AndroidRuntime:E DEBUG:V libc:F linker:E | tail -80
adb shell pidof $id || { echo "The app is not running"; exit 1; }

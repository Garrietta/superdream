#!/bin/sh
# Gets the open source libraries the Android build uses, each at one checked commit. Usage: fetch.sh FOLDER
set -eu
get() {  # name, url, tag or branch to fetch, commit
  [ -d "$1" ] && return
  git init -q "$1"; git -C "$1" fetch -q --depth 1 "$2" "$3"; git -C "$1" checkout -q FETCH_HEAD
  test "$(git -C "$1" rev-parse HEAD)" = "$3"
}
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$1"; cd "$1"
get vma https://github.com/GPUOpen-LibrariesAndSDKs/VulkanMemoryAllocator 1d8f600fd424278486eade7ed3e877c99f0846b1
get plutovg https://github.com/sammycage/plutovg e37550c3e921957a62b369d9315897c5695ab050
get lzfse https://github.com/lzfse/lzfse e634ca58b4821d9f3d560cdc6df5dec02ffc93fd
get brotli https://github.com/google/brotli ed738e842d2fbdf2d6459e39267a633c4a9b2f5d
get webp https://github.com/webmproject/libwebp 4fa21912338357f89e4fd51cf2368325b59e9bd9
python3 -B "$here/draco_sources.py" .

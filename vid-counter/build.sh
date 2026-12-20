#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -sm) == 'Darwin arm64' ]] || { echo "Requires Apple Silicon macOS"; exit 1; }
mkdir -p .build/vid-counter
cd .build
source ../graphics-deps.sh
dependency zig https://ziglang.org/download/0.14.1/zig-aarch64-macos-0.14.1.tar.xz \
    39f3dc5e79c22088ce878edc821dedb4ca5a1cd9f5ef915e9b3cc3053e8faefa 1
clang -O2 -Iraylib/include -Iclay -c ../zig-counter/clay.c -o vid-counter/clay.o
zig/zig build-obj ../vid-counter/main.zig -target aarch64-macos.14.0 -O ReleaseSmall -lc -Iraylib/include -Iclay -femit-bin=vid-counter/main.o
clang -Wl,-dead_strip vid-counter/main.o \
    vid-counter/clay.o raylib/lib/libraylib.a -framework QuartzCore -framework Cocoa \
    -framework IOKit -framework CoreVideo -framework OpenGL -framework CoreFoundation \
    -framework CoreGraphics -o vid-counter/counter
counts=$(VID_COUNTER_TEST=1 vid-counter/counter)
echo "VID counter: $counts"
[[ "$counts" == $'Count: 0\nCount: 1\nCount: 2\nCount: 0' ]]

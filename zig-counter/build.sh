#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -sm) == 'Darwin arm64' ]] || { echo "Requires Apple Silicon macOS"; exit 1; }
mkdir -p .build/zig-counter
cd .build
source ../graphics-deps.sh
dependency zig https://ziglang.org/download/0.14.1/zig-aarch64-macos-0.14.1.tar.xz \
    39f3dc5e79c22088ce878edc821dedb4ca5a1cd9f5ef915e9b3cc3053e8faefa 1
clang -O2 -Iraylib/include -Iclay -c ../zig-counter/clay.c -o zig-counter/clay.o
zig/zig build-obj ../zig-counter/main.zig -target aarch64-macos.14.0 -O ReleaseSmall -lc -Iraylib/include -Iclay -femit-bin=zig-counter/main.o
clang -Wl,-dead_strip zig-counter/main.o \
    zig-counter/clay.o raylib/lib/libraylib.a -framework QuartzCore -framework Cocoa \
    -framework IOKit -framework CoreVideo -framework OpenGL -framework CoreFoundation \
    -framework CoreGraphics -o zig-counter/counter
counts=$(VID_COUNTER_TEST=1 zig-counter/counter)
echo "Zig counter: $counts"
[[ "$counts" == $'0\n1\n2\n0' ]]

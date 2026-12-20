#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
cd .build
mkdir -p vid-grid
cp ../vid-grid/*.zig ../vid-components/vid.zig ../reactive/signals.zig vid-grid/
zig/zig test vid-grid/signals.zig -target aarch64-macos.14.0 -lc -fno-lld
zig/zig build-obj vid-grid/main.zig -target aarch64-macos.14.0 -fcompiler-rt -O ReleaseSmall -lc \
    -Ilvgl -I../lvgl-counter -I"$(sdl2-config --prefix)/include/SDL2" -femit-bin=vid-grid/main.o
clang -Wl,-dead_strip vid-grid/main.o lvgl-counter/liblvgl.a $(sdl2-config --static-libs) -o vid-grid/grid
vid-grid/grid --bench

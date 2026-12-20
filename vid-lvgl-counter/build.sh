#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
cd .build
mkdir -p vid-lvgl-counter
# Compile exactly the same application and entry point with the alternate vid.zig.
cp ../vid-counter/{main,app}.zig ../vid-lvgl-counter/vid.zig vid-lvgl-counter/
zig/zig build-obj vid-lvgl-counter/main.zig -target aarch64-macos.14.0 -O ReleaseSmall -lc \
    -Iraylib/include -Ilvgl -I../lvgl-counter -femit-bin=vid-lvgl-counter/main.o
clang -Wl,-dead_strip vid-lvgl-counter/main.o lvgl-counter/liblvgl.a raylib/lib/libraylib.a \
    -framework QuartzCore -framework Cocoa -framework IOKit -framework CoreVideo \
    -framework OpenGL -framework CoreFoundation -framework CoreGraphics -o vid-lvgl-counter/counter
counts=$(VID_COUNTER_TEST=1 vid-lvgl-counter/counter)
echo "$counts"
[[ "$counts" == $'Count: 0\nCount: 1\nCount: 2\nCount: 0' ]]

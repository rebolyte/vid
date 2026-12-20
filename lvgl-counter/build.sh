#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -sm) == 'Darwin arm64' ]] || { echo "Requires Apple Silicon macOS"; exit 1; }
mkdir -p .build/lvgl-counter
cd .build
source ../graphics-deps.sh
dependency zig https://ziglang.org/download/0.14.1/zig-aarch64-macos-0.14.1.tar.xz \
    39f3dc5e79c22088ce878edc821dedb4ca5a1cd9f5ef915e9b3cc3053e8faefa 1
dependency lvgl https://codeload.github.com/lvgl/lvgl/tar.gz/refs/tags/v9.4.0 \
    932c864de98431b38c5758a87f1de12bbee7b76943b8312bcf13d2f29ac14627 1

if [[ ! -f lvgl-counter/liblvgl.a || ../lvgl-counter/lv_conf.h -nt lvgl-counter/liblvgl.a || lvgl/.ready -nt lvgl-counter/liblvgl.a || ../lvgl-counter/build.sh -nt lvgl-counter/liblvgl.a ]]; then
    mkdir -p lvgl-counter/objects
    find lvgl/src -name '*.c' -print0 | xargs -0 -P 8 -n 1 bash -c '
        clang -O2 -DLV_CONF_INCLUDE_SIMPLE -I../lvgl-counter -Ilvgl -c "$1" -o "lvgl-counter/objects/${1//\//_}.o"
    ' _
    libtool -static -no_warning_for_no_symbols -o lvgl-counter/liblvgl.a lvgl-counter/objects/*.o
fi
if [[ ${1:-} == --library-only ]]; then exit 0; fi
zig/zig build-obj ../lvgl-counter/main.zig -target aarch64-macos.14.0 -O ReleaseSmall -lc \
    -Iraylib/include -Ilvgl -I../lvgl-counter -femit-bin=lvgl-counter/main.o
clang -Wl,-dead_strip lvgl-counter/main.o lvgl-counter/liblvgl.a raylib/lib/libraylib.a \
    -framework QuartzCore -framework Cocoa -framework IOKit -framework CoreVideo \
    -framework OpenGL -framework CoreFoundation -framework CoreGraphics -o lvgl-counter/counter
counts=$(VID_COUNTER_TEST=1 lvgl-counter/counter)
echo "LVGL counter: $counts"
[[ "$counts" == $'Count: 0\nCount: 1\nCount: 2\nCount: 0' ]]

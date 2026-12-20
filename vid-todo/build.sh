#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
cd .build
mkdir -p vid-todo
zig/zig build-obj ../vid-todo/main.zig -target aarch64-macos.14.0 -fcompiler-rt -O ReleaseSmall -lc \
  -Iraylib/include -Ilvgl -I../lvgl-counter -femit-bin=vid-todo/main.o
clang -Wl,-dead_strip vid-todo/main.o lvgl-counter/liblvgl.a raylib/lib/libraylib.a \
  -framework QuartzCore -framework Cocoa -framework IOKit -framework CoreVideo \
  -framework OpenGL -framework CoreFoundation -framework CoreGraphics -o vid-todo/todo
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export VID_TODO_DIR="$tmp"
VID_TODO_TEST=create vid-todo/todo
VID_TODO_TEST=reload vid-todo/todo
printf "invalid JSON" > "$tmp/todos.json"
if VID_TODO_TEST=reload vid-todo/todo 2>"$tmp/error"; then exit 1; fi
grep -q SyntaxError "$tmp/error"
[[ $(cat "$tmp/todos.json") == "invalid JSON" ]]
echo "Invalid file preserved"
echo 'Launch with .build/vid-todo/todo'

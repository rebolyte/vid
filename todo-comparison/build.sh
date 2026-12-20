#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
case ${1:-both} in
  clay) targets=clay ;;
  lvgl) targets=lvgl ;;
  both) targets="clay lvgl" ;;
  *) exit 2 ;;
esac
if [[ "$targets" == *lvgl* ]]; then ./lvgl-counter/build.sh --library-only; fi
cd .build
source ../graphics-deps.sh
dependency zig https://ziglang.org/download/0.14.1/zig-aarch64-macos-0.14.1.tar.xz \
    39f3dc5e79c22088ce878edc821dedb4ca5a1cd9f5ef915e9b3cc3053e8faefa 1
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for backend in $targets; do
    src=vid-todo
    suffix="$backend"
    if [[ ${VID_VARIANT:-} == reactive ]]; then
        src=reactive
        suffix=reactive-$backend
    fi
    if [[ ${VID_VARIANT:-} == subscribed ]]; then
        [[ $backend == lvgl ]] || exit 2
        src=reactive-lvgl
        suffix=subscribed-lvgl
    fi
    out=vid-todo-$suffix
    mkdir -p "$out"
    cp "../$src/app.zig" ../todo-comparison/main.zig "../vid-todo-$backend/vid.zig" "$out/"
    if [[ $src == reactive* ]]; then cp ../reactive/{signals,tasks}.zig "$out/"; fi
    if [[ $src == reactive-lvgl ]]; then
        cp ../reactive/app.zig "$out/base.zig"
        cp ../reactive-lvgl/subscriptions.zig "$out/"
    fi
    sed "s|Application Support/VID Todo|Application Support/VID Todo $suffix|" ../vid-todo/model.zig > "$out/model.zig"
    if [[ $backend == clay ]]; then
        clang -O2 -Iraylib/include -Iclay -c ../zig-counter/clay.c -o "$out/clay.o"
        includes=(-Iraylib/include -Iclay)
        libs=("$out/clay.o" raylib/lib/libraylib.a -framework QuartzCore -framework Cocoa -framework IOKit -framework CoreVideo -framework OpenGL -framework CoreFoundation -framework CoreGraphics)
    else
        includes=(-Ilvgl -I../lvgl-counter -I"$(sdl2-config --prefix)/include/SDL2")
        libs=(lvgl-counter/liblvgl.a $(sdl2-config --static-libs))
    fi
    zig/zig build-obj "$out/main.zig" -target aarch64-macos.14.0 -fcompiler-rt -O ReleaseSmall -lc "${includes[@]}" -femit-bin="$out/main.o"
    clang -Wl,-dead_strip "$out/main.o" "${libs[@]}" -o "$out/todo"
    export VID_TODO_DIR="$tmp/$backend"
    VID_TODO_TEST=create "$out/todo"
    VID_TODO_TEST=reload "$out/todo"
    wc -c "$out/todo"
done

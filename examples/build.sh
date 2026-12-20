#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd .build
apps=(todo temperature bill words colors clipboard notes system contacts compression http stopwatch database)
if (( $# )); then apps=("$@"); fi
for name in "${apps[@]}"; do
    [[ $name =~ ^[a-z]+$ && -f ../examples/$name/app.zig ]] || { echo "Unknown example $name"; exit 1; }
    out=examples/$name
    mkdir -p "$out"
    cp ../vid-components/{vid,layout,forms,collection,main}.zig ../reactive/signals.zig ../examples/"$name"/*.zig "$out/"
    if compgen -G "../examples/$name/*.sql" > /dev/null; then cp ../examples/"$name"/*.sql "$out/"; fi
    link=(-lc)
    case "$name" in
        todo) zig/zig test "$out/collection.zig" -target aarch64-macos.14.0 -lc -fno-lld ;;
        http) link+=(-lcurl) ;;
        compression) link+=(-lz) ;;
        contacts|database) link+=(-lsqlite3) ;;
    esac
    if [[ -f ../examples/$name/native.c ]]; then
        clang -O2 -c "../examples/$name/native.c" -o "$out/native.o"
        link+=("$out/native.o")
    fi
    zig/zig build-obj "$out/main.zig" -target aarch64-macos.14.0 -fcompiler-rt -O ReleaseSmall -lc \
      -Ilvgl -I../lvgl-counter -I"$(sdl2-config --prefix)/include/SDL2" -femit-bin="$out/main.o"
    clang -Wl,-dead_strip "$out/main.o" lvgl-counter/liblvgl.a $(sdl2-config --static-libs) "${link[@]}" -o "$out/app"
    mkdir -p "$tmp/$name"
    if [[ $name == http ]]; then
        python3 ../examples/http/test.py "$out/app"
    else
        VID_EXAMPLE_DIR="$tmp/$name" VID_TODO_DIR="$tmp/$name" "$out/app" --test
        if [[ $name == todo ]]; then VID_EXAMPLE_DIR="$tmp/$name" "$out/app" --test; fi
    fi
done

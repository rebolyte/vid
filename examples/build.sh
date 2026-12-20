#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd .build
apps=(todo temperature bill words colors clipboard notes system contacts compression http stopwatch database chat themes shadcn)
if (( $# )); then apps=("$@"); fi
for name in "${apps[@]}"; do
    [[ $name =~ ^[a-z]+$ && -f ../examples/$name/app.zig ]] || { echo "Unknown example $name"; exit 1; }
    out=examples/$name
    mkdir -p "$out"
    cp ../examples/"$name"/*.zig "$out/"
    for data in ../examples/"$name"/*.{sql,png,ttf}; do # Files an app embeds.
        if [[ -f $data ]]; then cp "$data" "$out/"; fi
    done
    link=()
    case "$name" in
        http) link+=(-lcurl) ;;
        chat) ../examples/chat/deps.sh; link+=(zmq/src/.libs/libzmq.a -lc++) ;;
        shadcn) ../examples/shadcn/deps.sh; cp fonts/*.ttf "$out/" ;;
        compression) link+=(-lz) ;;
        contacts|database) link+=(-lsqlite3) ;;
    esac
    if [[ -f ../examples/$name/native.c ]]; then
        clang -O2 -c "../examples/$name/native.c" -o "$out/native.o"
        link+=("$out/native.o")
    fi
    ../vid-components/build-app.sh "$out" ${link[@]+"${link[@]}"}
    if [[ $name == todo ]]; then zig/zig test "$out/collection.zig" -target aarch64-macos.14.0 -lc -fno-lld; fi
    mkdir -p "$tmp/$name"
    if [[ -f ../examples/$name/test.py ]]; then
        python3 "../examples/$name/test.py" "$out/app"
    else
        VID_EXAMPLE_DIR="$tmp/$name" VID_TODO_DIR="$tmp/$name" "$out/app" --test
        if [[ $name == todo ]]; then VID_EXAMPLE_DIR="$tmp/$name" "$out/app" --test; fi
    fi
done

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(uname -sm) != "Darwin arm64" ]]; then
    echo "This prototype targets Apple Silicon macOS." >&2
    exit 1
fi

mkdir -p .build/app/node_modules/vid
root=$PWD
cd .build
source ../graphics-deps.sh
dependency perry https://github.com/PerryTS/perry/releases/download/v0.5.1665/perry-macos-aarch64.tar.gz \
    08d6ee4f314cd89805e3d445068b4c6a30c7120fb8c289a3eee872cbacc21037 0
clang -Iraylib/include -Iclay -c ../vid/vid.c -o vid.o
libtool -static -o app/node_modules/vid/libvid.a vid.o raylib/lib/libraylib.a
export PERRY_RUNTIME_DIR="$PWD/perry"
perry="$PERRY_RUNTIME_DIR/perry"
cd app
cp "$root"/{main.ts,dyn.ts,package.json} .
cp "$root"/vid/{index.ts,package.json} node_modules/vid/
# Only the locally rebuilt archive changes in this isolated project.
if [[ -f perry.lock ]]; then "$perry" lock --update vid; fi
"$perry" compile main.ts -o render
"$perry" compile dyn.ts -o sqlite
width=$(./render)
echo "Clay width after pixel check: $width (expected 400)"
[[ $width == 400 ]]
version=$(./sqlite)
echo "SQLite version number via bun:ffi: $version"
[[ $version =~ ^[0-9]+$ && $version -ge 3000000 ]]

cp "$root/counter.ts" .
"$perry" compile counter.ts -o counter
echo "Launch the native counter with: open .build/app/counter.app"
"$root/raylib-counter/build.sh"

"$root/zig-counter/build.sh"
"$root/vid-counter/build.sh"

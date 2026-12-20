#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -x .build/perry/perry || ! -f .build/clay/.ready || ! -f .build/raylib/.ready ]]; then
    exec ./test.sh
fi
src="$PWD/raylib-counter"
export PERRY_RUNTIME_DIR="$PWD/.build/perry"
mkdir -p .build/raylib-counter/node_modules/vid
cd .build/raylib-counter
cp "$src"/{counter.ts,package.json} .
cp "$src"/native/{index.ts,package.json} node_modules/vid/
clang -O2 -I../raylib/include -I../clay -c "$src/native/counter.c" -o counter.o
libtool -static -o node_modules/vid/libvid.a counter.o ../raylib/lib/libraylib.a
if [[ -f perry.lock ]]; then ../perry/perry lock --update vid; fi
../perry/perry compile counter.ts -o counter
counts=$(VID_COUNTER_TEST=1 ./counter)
echo "Raylib counter: $counts"
[[ "$counts" == $'0\n1\n2\n0' ]]

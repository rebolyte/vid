#!/bin/bash
# build-app.sh <folder> [linker flags]: compile the app.zig in a folder against VID.
# The folder must also hold probe.zig. Needs the LVGL library to be built.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
out=$(cd "$1" && pwd)
shift
cp "$root"/vid-components/{vid,theme,themes,motion,layout,forms,collection,menu,window,main}.zig "$root/reactive/signals.zig" "$out/"
"$root/.build/zig/zig" build-obj "$out/main.zig" -target aarch64-macos.14.0 -fcompiler-rt -O "${VID_MODE:-ReleaseSmall}" -lc \
    -I"$root/.build/lvgl" -I"$root/lvgl-counter" -I"$(sdl2-config --prefix)/include/SDL2" -femit-bin="$out/main.o"
clang -Os -fobjc-arc -mmacosx-version-min=14.0 -c "$root/vid-components/menu.m" -o "$out/menu.o"
clang -Os -mmacosx-version-min=14.0 -DLV_CONF_INCLUDE_SIMPLE -I"$root/.build/lvgl" -I"$root/lvgl-counter" \
    -c "$root/vid-components/paint.c" -o "$out/paint.o"
# macOS names an app in the menu bar after its executable, so use the title.
name=$(sed -n 's/^pub const title = "\(.*\)";.*/\1/p' "$out/app.zig")
[[ -n $name && $name != */* ]] || { echo "app.zig needs: pub const title = \"...\";"; exit 1; }
clang -Wl,-dead_strip "$out/main.o" "$out/menu.o" "$out/paint.o" "$root/.build/lvgl-counter/liblvgl.a" $(sdl2-config --static-libs) \
    -lc "$@" -o "$out/$name"
# A stable path to launch. A link would put "app" in the menu bar.
rm -f "$out/app"
printf '#!/bin/bash\nexec "$(dirname "$0")/%s" "$@"\n' "$name" > "$out/app"
chmod +x "$out/app"

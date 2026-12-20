#!/bin/bash
# Build and run every complete app in the docs. A complete app declares a title.
set -euo pipefail
cd "$(dirname "$0")/.."
./lvgl-counter/build.sh --library-only
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
python3 - "$tmp" <<'PY'
import pathlib, re, sys
for page in sorted(pathlib.Path("docs").glob("*.md")):
    for i, code in enumerate(re.findall(r"^```zig\n(.*?)^```", page.read_text(), re.S | re.M)):
        if "pub const title" not in code:
            continue
        out = pathlib.Path(sys.argv[1], f"{page.stem}-{i}")
        out.mkdir()
        (out / "app.zig").write_text(code)
        (out / "probe.zig").write_text("pub fn run() !void {}\n")
PY
sdl=$(sdl2-config --prefix)/include/SDL2
export sdl
# Each app has its own folder, so four can build at once. xargs fails if any does.
printf '%s\0' "$tmp"/*/ | xargs -0 -P 4 -n 1 bash -euc '
    out=$1
    cp vid-components/{vid,layout,forms,collection,main}.zig reactive/signals.zig "$out"
    .build/zig/zig build-obj "$out/main.zig" -target aarch64-macos.14.0 -fcompiler-rt -O ReleaseSmall -lc \
        -I.build/lvgl -Ilvgl-counter -I"$sdl" -femit-bin="$out/main.o"
    clang -Wl,-dead_strip "$out/main.o" .build/lvgl-counter/liblvgl.a $(sdl2-config --static-libs) -lc -lz -o "$out/app"
    VID_EXAMPLE_DIR="$out" "$out/app" --test
' _

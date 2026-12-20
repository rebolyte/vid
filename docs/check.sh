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
# Each app has its own folder, so four can build at once. xargs fails if any does.
printf '%s\0' "$tmp"/*/ | xargs -0 -P 4 -n 1 bash -euc '
    ./vid-components/build-app.sh "$1" -lz
    VID_EXAMPLE_DIR="$1" "$1/app" --test
' _

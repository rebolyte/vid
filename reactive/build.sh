#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
VID_VARIANT=reactive ./todo-comparison/build.sh "${1:-both}"
.build/zig/zig test reactive/signals.zig -target aarch64-macos.14.0 -lc -fno-lld

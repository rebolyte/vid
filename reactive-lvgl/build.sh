#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
VID_VARIANT=subscribed ./todo-comparison/build.sh lvgl

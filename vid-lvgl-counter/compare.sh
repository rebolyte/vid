#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.build"
apps=(vid-counter/counter vid-lvgl-counter/counter)
pids=()
cleanup() {
    for pid in "${pids[@]}"; do kill "$pid" 2>/dev/null || true; done
}
trap cleanup EXIT
unset VID_COUNTER_TEST
for app in "${apps[@]}"; do
    "./$app" &
    pids+=("$!")
    echo "$! $(wc -c < "$app") bytes $app"
done
sleep 3
for sample in 1 2 3; do
    for pid in "${pids[@]}"; do kill -0 "$pid"; done
    ps -o pid,time,rss,pcpu -p "$(IFS=,; echo "${pids[*]}")"
    if [[ $sample != 3 ]]; then sleep 5; fi
done

#!/bin/bash
# Download the fonts to .build/fonts. Nothing is installed on the system.
set -euo pipefail
mkdir -p "$(dirname "$0")/../../.build/fonts"
cd "$(dirname "$0")/../../.build/fonts"
font() { # font <file> <package path> <sha256>
    [[ -f $1 ]] && return
    curl -fsSL --retry 2 "https://cdn.jsdelivr.net/npm/$2" -o "$1.tmp"
    echo "$3  $1.tmp" | shasum -a 256 -c - > /dev/null
    mv "$1.tmp" "$1"
}
inter=@expo-google-fonts/inter@0.4.3
font inter-regular.ttf $inter/400Regular/Inter_400Regular.ttf a414b48aa577ef2c62ebb135341ddeef33ee26a4f5dc9f787f93c1aab08ebb50
font inter-medium.ttf $inter/500Medium/Inter_500Medium.ttf f1738576525e86db1d5cf63a6c1b56e0a7e2a2898b499ac93db95f2e7a9f9cd5
font inter-semibold.ttf $inter/600SemiBold/Inter_600SemiBold.ttf f30e9d2574c3bec5144347ff965f9841c8f06857f0b7383000f8c9489a161841
font lucide.ttf lucide-static@1.94.0/font/lucide.ttf 672c7f49000d124e71ed337d5265d1ce9e3746f943ce9acd5c40c875ce0b1d78

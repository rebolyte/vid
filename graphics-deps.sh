# Source from .build/ with errexit enabled.
dependency() {
    local name=$1 url=$2 digest=$3
    if [[ ! -f $name/.ready ]]; then
        if [[ ! -f $name.tar.gz ]]; then
            curl -fL --retry 2 "$url" -o "$name.tmp"
            mv "$name.tmp" "$name.tar.gz"
        fi
        echo "$digest  $name.tar.gz" | shasum -a 256 -c -
        mkdir -p "$name"
        tar xzf "$name.tar.gz" -C "$name" --strip-components="$4"
        touch "$name/.ready"
    fi
}

dependency raylib https://github.com/raysan5/raylib/releases/download/6.2/raylib-6.2_macos.tar.gz \
    100437734a44d56ed9d2a1c4b249dbfc6d6cc3477a45e306f9f56fe5f1e2b4ef 1
dependency clay https://codeload.github.com/nicbarker/clay/tar.gz/e6cc36941ab2af5d81107617039d6f527a1c660b \
    e356d1ceec37d2fa29709f600789b6cd8cfa42272a5f05b99194b360945e0334 1


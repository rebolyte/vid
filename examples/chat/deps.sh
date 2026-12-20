#!/bin/bash
# Build a static libzmq in .build/zmq. Nothing is installed on the system.
set -euo pipefail
cd "$(dirname "$0")/../../.build"
[[ -f zmq/src/.libs/libzmq.a ]] && exit 0
file=zmq.tar.gz
[[ -f $file ]] || { curl -fL --retry 2 https://github.com/zeromq/libzmq/releases/download/v4.3.5/zeromq-4.3.5.tar.gz -o $file.tmp && mv $file.tmp $file; }
echo "6653ef5910f17954861fe72332e68b03ca6e4d9c7160eb3a8de5a5a913bfab43  $file" | shasum -a 256 -c -
mkdir -p zmq
tar xzf $file -C zmq --strip-components=1
cd zmq
MACOSX_DEPLOYMENT_TARGET=14.0 ./configure --disable-shared --enable-static --disable-perf --disable-curve \
    --disable-curve-keygen --disable-Werror --without-docs --without-libsodium CXXFLAGS=-O2 > configure.out
MACOSX_DEPLOYMENT_TARGET=14.0 make -j8 src/libzmq.la > make.out 2>&1

#!/bin/bash
# Compile the three ARM64 test programs into a fresh directory. No device access.
set -euo pipefail
out=$(realpath -m "${1:?usage: bash build/build-tests.sh NEW_DIRECTORY}")
cd "$(dirname -- "$0")/.."
mkdir "$out"
gcc -O2 -Idrivers/librga/include tests/rga.c prebuilt/media/librga.so -o "$out/rga"
g++ -std=c++17 -O2 -Itests/camera -Itests/camera/inc tests/test-camera.cpp prebuilt/media/librockchip_mpp.so.1 -o "$out/test-camera"
gcc -O2 tests/gpu.c -Lprebuilt/mali -lEGL -lGLESv2 -ldl -o "$out/gpu"

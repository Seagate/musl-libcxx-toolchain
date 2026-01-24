#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Build all example projects for all architectures

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly IMAGE="musl-libcxx-toolchain"

# Architectures to build for
ARCHITECTURES=(
    "x86_64"
    "aarch64"
    "armv7hf"
    "riscv64"
)

# Common compiler flags
COMMON_FLAGS="-O2 -fuse-ld=lld -rtlib=compiler-rt -static"

echo "=== Building Example Projects ==="
echo ""

# Build hello-c
echo "Building hello-c..."
for arch in "${ARCHITECTURES[@]}"; do
    triple="${arch}-unknown-linux-musl"
    if [[ "$arch" == "armv7hf" ]]; then
        triple="armv7-unknown-linux-musleabihf"
    fi

    echo "  → ${arch}"
    docker run --rm -v "${SCRIPT_DIR}:/work" -w /work/hello-c "${IMAGE}" bash -c \
        "clang --target=${triple} \
         --sysroot=/opt/sysroots/${triple} \
         ${COMMON_FLAGS} \
         hello.c -o hello-${arch}"
done

# Build hello-cpp
echo ""
echo "Building hello-cpp..."
for arch in "${ARCHITECTURES[@]}"; do
    triple="${arch}-unknown-linux-musl"
    if [[ "$arch" == "armv7hf" ]]; then
        triple="armv7-unknown-linux-musleabihf"
    fi

    echo "  → ${arch}"
    docker run --rm -v "${SCRIPT_DIR}:/work" -w /work/hello-cpp "${IMAGE}" bash -c \
        "clang++ --target=${triple} \
         --sysroot=/opt/sysroots/${triple} \
         ${COMMON_FLAGS} -std=c++17 \
         -lc++ -lc++abi -lunwind \
         hello.cpp -o hello-${arch}"
done

echo ""
echo "=== Build Summary ==="
echo ""

for arch in "${ARCHITECTURES[@]}"; do
    echo "Architecture: ${arch}"
    echo "  C binary:   $(ls -lh "${SCRIPT_DIR}/hello-c/hello-${arch}" 2>/dev/null | awk '{print $5}' || echo 'FAILED')"
    echo "  C++ binary: $(ls -lh "${SCRIPT_DIR}/hello-cpp/hello-${arch}" 2>/dev/null | awk '{print $5}' || echo 'FAILED')"
done

echo ""
echo "✅ All examples built successfully!"
echo ""
echo "To test a binary:"
echo "  ./hello-c/hello-x86_64"
echo "  (or use QEMU for cross-architecture testing)"

#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -x
cd /tmp
mkdir -p test
cd test
cat > main.c <<'EOF'
#include <stdio.h>
int main() {
    printf("Hello\n");
    return 0;
}
EOF

cat > CMakeLists.txt <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(test C)
add_executable(test main.c)
EOF

echo "====== Running CMake ======"
cmake -DCMAKE_TOOLCHAIN_FILE=/toolchains/aarch64-unknown-linux-musl.cmake . 2>&1
echo "CMake exit code: $?"

if [ -f Makefile ]; then
    echo "====== Running Make ======"
    make VERBOSE=1 2>&1
    echo "Make exit code: $?"
fi

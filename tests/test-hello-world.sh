#!/bin/bash
# SPDX-License-Identifier: Apache-2.0
set -e

cd /tmp

echo "=========================================="
echo "Testing C and C++ Hello World Programs"
echo "=========================================="
echo ""

# Test C (x86_64)
echo "=== C Hello World (x86_64-musl) ==="
cat > hello.c <<'EOF'
#include <stdio.h>
int main() {
    printf("Hello from C with musl!\n");
    return 0;
}
EOF

SYSROOT_X64=/opt/sysroots/x86_64-unknown-linux-musl
clang --target=x86_64-unknown-linux-musl \
      --sysroot=$SYSROOT_X64 \
      -fuse-ld=lld \
      -rtlib=compiler-rt \
      --unwindlib=none \
      -static \
      -nostartfiles \
      $SYSROOT_X64/usr/lib/crt1.o \
      $SYSROOT_X64/usr/lib/crti.o \
      hello.c \
      $SYSROOT_X64/usr/lib/crtn.o \
      -lc \
      -o hello_c_x64

./hello_c_x64
echo "✅ C x86_64 PASS"
echo ""

# Test C (aarch64)
echo "=== C Hello World (aarch64-musl) ==="
SYSROOT_ARM=/opt/sysroots/aarch64-unknown-linux-musl
clang --target=aarch64-unknown-linux-musl \
      --sysroot=$SYSROOT_ARM \
      -fuse-ld=lld \
      -rtlib=compiler-rt \
      --unwindlib=none \
      -static \
      -nostartfiles \
      $SYSROOT_ARM/usr/lib/crt1.o \
      $SYSROOT_ARM/usr/lib/crti.o \
      hello.c \
      $SYSROOT_ARM/usr/lib/crtn.o \
      -lc \
      -o hello_c_arm64

if command -v qemu-aarch64-static >/dev/null 2>&1; then
    qemu-aarch64-static ./hello_c_arm64
    echo "✅ C aarch64 PASS (with qemu)"
else
    echo "✅ C aarch64 compiled (qemu not available)"
fi
echo ""

# Test C++ (x86_64)
echo "=== C++ Hello World (x86_64-libc++) ==="
cat > hello.cpp <<'EOF'
#include <iostream>
#include <vector>
#include <string>

int main() {
    std::vector<std::string> words = {"Hello", "from", "C++", "with", "libc++!"};
    for (const auto& word : words) {
        std::cout << word << " ";
    }
    std::cout << std::endl;
    return 0;
}
EOF

clang++ --target=x86_64-unknown-linux-musl \
        --sysroot=$SYSROOT_X64 \
        -stdlib=libc++ \
        -fuse-ld=lld \
        -rtlib=compiler-rt \
        --unwindlib=none \
        -static \
        -nostartfiles \
        $SYSROOT_X64/usr/lib/crt1.o \
        $SYSROOT_X64/usr/lib/crti.o \
        hello.cpp \
        $SYSROOT_X64/usr/lib/crtn.o \
        -lc++ -lc++abi -lc \
        -o hello_cpp_x64

./hello_cpp_x64
echo "✅ C++ x86_64 PASS"
echo ""

# Test C++ (aarch64)
echo "=== C++ Hello World (aarch64-libc++) ==="
clang++ --target=aarch64-unknown-linux-musl \
        --sysroot=$SYSROOT_ARM \
        -stdlib=libc++ \
        -fuse-ld=lld \
        -rtlib=compiler-rt \
        --unwindlib=none \
        -static \
        -nostartfiles \
        $SYSROOT_ARM/usr/lib/crt1.o \
        $SYSROOT_ARM/usr/lib/crti.o \
        hello.cpp \
        $SYSROOT_ARM/usr/lib/crtn.o \
        -lc++ -lc++abi -lc \
        -o hello_cpp_arm64

if command -v qemu-aarch64-static >/dev/null 2>&1; then
    qemu-aarch64-static ./hello_cpp_arm64
    echo "✅ C++ aarch64 PASS (with qemu)"
else
    echo "✅ C++ aarch64 compiled (qemu not available)"
fi
echo ""

echo "=========================================="
echo "✅ ALL HELLO WORLD TESTS PASSED"
echo "=========================================="

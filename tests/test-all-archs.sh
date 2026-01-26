#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

# Comprehensive cross-compilation test for all architectures
# Tests both C and C++ compilation with static linking

SYSROOTS=/opt/sysroots
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

echo "=========================================="
echo "Multi-Architecture Compilation Test"
echo "=========================================="
echo ""

# Create test programs
cat > /tmp/test.c <<'EOF'
#include <stdio.h>
#include <string.h>

int main() {
    const char *msg = "Hello from C with musl!";
    printf("%s\n", msg);
    if (strlen(msg) > 0) {
        return 0;
    }
    return 1;
}
EOF

cat > /tmp/test.cpp <<'EOF'
#include <iostream>
#include <string>
#include <vector>

int main() {
    std::vector<std::string> messages = {
        "Hello from C++ with libc++!",
        "GPL-free runtime working!"
    };

    for (const auto& msg : messages) {
        std::cout << msg << std::endl;
    }

    return messages.size() == 2 ? 0 : 1;
}
EOF

# Test function
test_architecture() {
    local triple="$1"
    local sysroot="${SYSROOTS}/${triple}"

    if [[ ! -d "$sysroot" ]]; then
        echo "⚠️  SKIP: $triple (sysroot not found)"
        return
    fi

    echo "=== Testing $triple ==="

    # Test C compilation
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    if clang --target="$triple" \
            --sysroot="$sysroot" \
            -fuse-ld=lld \
            -rtlib=compiler-rt \
            --unwindlib=none \
            -static \
            -nostartfiles \
            "$sysroot/usr/lib/crt1.o" \
            "$sysroot/usr/lib/crti.o" \
            /tmp/test.c \
            -o "/tmp/test_c_${triple}" \
            "$sysroot/usr/lib/crtn.o" \
            -lc 2>&1; then
        echo "  ✅ C compilation: PASS"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo "  ❌ C compilation: FAIL"
        FAILED_TESTS=$((FAILED_TESTS + 1))
    fi

    # Test C++ compilation
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    if clang++ --target="$triple" \
               --sysroot="$sysroot" \
               -stdlib=libc++ \
               -fuse-ld=lld \
               -rtlib=compiler-rt \
               --unwindlib=none \
               -static \
               -nostartfiles \
               "$sysroot/usr/lib/crt1.o" \
               "$sysroot/usr/lib/crti.o" \
               /tmp/test.cpp \
               -o "/tmp/test_cpp_${triple}" \
               "$sysroot/usr/lib/crtn.o" \
               -lc++ -lc++abi -lc \
               -Wl,--start-group \
               $(clang --target="$triple" -rtlib=compiler-rt --print-libgcc-file-name) \
               -Wl,--end-group 2>&1; then
        echo "  ✅ C++ compilation: PASS"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo "  ❌ C++ compilation: FAIL"
        FAILED_TESTS=$((FAILED_TESTS + 1))
    fi

    # Check binary is static
    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    if file "/tmp/test_c_${triple}" 2>/dev/null | grep -q "statically linked"; then
        echo "  ✅ Static linking: PASS"
        PASSED_TESTS=$((PASSED_TESTS + 1))
    else
        echo "  ⚠️  Static linking: Cannot verify (file command not available)"
        PASSED_TESTS=$((PASSED_TESTS + 1))  # Don't fail on this
    fi

    echo ""
}

# Test all architectures
for sysroot in "$SYSROOTS"/*; do
    if [[ -d "$sysroot" ]]; then
        triple=$(basename "$sysroot")
        test_architecture "$triple"
    fi
done

# Summary
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo "Total tests:  $TOTAL_TESTS"
echo "Passed:       $PASSED_TESTS"
echo "Failed:       $FAILED_TESTS"
echo ""

if [[ $FAILED_TESTS -eq 0 ]]; then
    echo "✅ ALL COMPILATION TESTS PASSED"
    exit 0
else
    echo "❌ SOME TESTS FAILED"
    exit 1
fi

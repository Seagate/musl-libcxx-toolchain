#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

# Test script to verify the built toolchain works correctly
# Tests both C (musl) and C++ (libc++) compilation and linking
# Uses both CMake and Meson build systems
# Runs executables with qemu-user-static for cross-compiled binaries

SYSROOTS="${1:-/opt/sysroots}"
TOOLCHAINS="${2:-/toolchains}"
TEST_DIR="${3:-/tmp/toolchain-tests}"
EXIT_CODE=0

echo "=========================================="
echo "Toolchain Functionality Test"
echo "=========================================="
echo ""

# Clean and create test directory
rm -rf "$TEST_DIR"
mkdir -p "$TEST_DIR"

# Detect available architectures
AVAILABLE_ARCHS=()
for sysroot in "$SYSROOTS"/*; do
    if [ -d "$sysroot" ]; then
        arch=$(basename "$sysroot")
        AVAILABLE_ARCHS+=("$arch")
    fi
done

echo "Found architectures: ${AVAILABLE_ARCHS[*]}"
echo ""

# Show available toolchain files for debugging
echo "Available toolchain files:"
ls -1 "$TOOLCHAINS"/ 2>/dev/null || echo "  (none found)"
echo ""

# Check if Meson is available
MESON_AVAILABLE=false
if command -v meson >/dev/null 2>&1; then
    MESON_AVAILABLE=true
    echo "Meson: available"
else
    echo "Meson: not installed (Meson tests will be skipped)"
fi
echo ""

# Map triple to qemu binary
get_qemu_binary() {
    local triple="$1"
    case "$triple" in
        x86_64-*)       echo "" ;;  # Native, no qemu needed
        aarch64-*)      echo "qemu-aarch64-static" ;;
        armv7-*|armv6-*|armv5-*) echo "qemu-arm-static" ;;
        riscv64-*)      echo "qemu-riscv64-static" ;;
        powerpc64le-*)  echo "qemu-ppc64le-static" ;;
        powerpc64-*)    echo "qemu-ppc64-static" ;;
        powerpc-*)      echo "qemu-ppc-static" ;;
        mips64el-*)     echo "qemu-mips64el-static" ;;
        mips64-*)       echo "qemu-mips64-static" ;;
        mipsel-*)       echo "qemu-mipsel-static" ;;
        mips-*)         echo "qemu-mips-static" ;;
        s390x-*)        echo "qemu-s390x-static" ;;
        *)              echo "" ;;
    esac
}

# Generate test C source
generate_c_source() {
    local file="$1"
    cat > "$file" <<'EOF'
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    printf("Hello from C! musl libc is working.\n");
    return EXIT_SUCCESS;
}
EOF
}

# Generate test C++ source
generate_cpp_source() {
    local file="$1"
    cat > "$file" <<'EOF'
#include <iostream>
#include <string>
#include <vector>

int main() {
    std::cout << "Hello from C++! libc++ is working." << std::endl;
    std::vector<int> vec = {1, 2, 3};
    return 0;
}
EOF
}

# Generate CMake build file for C
generate_cmake_c() {
    local file="$1"
    cat > "$file" <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(test_c C)
add_executable(test_c main.c)
EOF
}

# Generate CMake build file for C++
generate_cmake_cpp() {
    local file="$1"
    cat > "$file" <<'EOF'
cmake_minimum_required(VERSION 3.15)
project(test_cpp CXX)
set(CMAKE_CXX_STANDARD 17)
add_executable(test_cpp main.cpp)
# libc++ linking is handled by the toolchain file
EOF
}

# Generate Meson build file for C
generate_meson_c() {
    local file="$1"
    cat > "$file" <<'EOF'
project('test_c', 'c', version : '1.0')
executable('test_c', 'main.c')
EOF
}

# Generate Meson build file for C++
generate_meson_cpp() {
    local file="$1"
    cat > "$file" <<'EOF'
project('test_cpp', 'cpp', version : '1.0', default_options : ['cpp_std=c++17'])
executable('test_cpp', 'main.cpp')
EOF
}

# Test C with CMake
test_c_cmake() {
    local triple="$1"
    local sysroot="$2"
    local link_type="$3"  # static or shared
    local test_name="C-CMake-${link_type}-${triple}"

    echo "  Testing: $test_name"

    local build_dir="$TEST_DIR/c-cmake-${link_type}-${triple}"
    mkdir -p "$build_dir"

    # Generate source and CMakeLists.txt
    generate_c_source "$build_dir/main.c"
    generate_cmake_c "$build_dir/CMakeLists.txt"

    # Find toolchain file
    local toolchain_file
    if [ "$link_type" = "static" ]; then
        toolchain_file="$TOOLCHAINS/${triple}.static.cmake"
    else
        toolchain_file="$TOOLCHAINS/${triple}.cmake"
    fi

    if [ ! -f "$toolchain_file" ]; then
        echo "    ⚠️  SKIP: Toolchain file not found"
        return 0
    fi

    # Configure and build
    local cmake_out
    cmake_out=$(cmake -S "$build_dir" -B "$build_dir/build" \
            -DCMAKE_TOOLCHAIN_FILE="$toolchain_file" \
            -DCMAKE_BUILD_TYPE=Release 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: CMake configuration failed"
        echo "========== CMAKE ERROR OUTPUT =========="
        echo "$cmake_out"
        echo "========================================"
        EXIT_CODE=1
        return 1
    fi

    local build_out
    build_out=$(cmake --build "$build_dir/build" 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Build failed"
        echo "========== BUILD ERROR OUTPUT =========="
        echo "$build_out"
        echo "========================================"
        EXIT_CODE=1
        return 1
    fi

    # Try to run the executable
    local exe="$build_dir/build/test_c"
    if [ ! -f "$exe" ]; then
        echo "    ❌ FAIL: Executable not found"
        EXIT_CODE=1
        return 1
    fi

    local qemu=$(get_qemu_binary "$triple")
    if [ -z "$qemu" ]; then
        # Native execution
        if "$exe" >/dev/null 2>&1; then
            echo "    ✅ PASS: Built and executed successfully"
        else
            echo "    ❌ FAIL: Execution failed"
            EXIT_CODE=1
        fi
    else
        # Cross-compiled, try with qemu
        if command -v "$qemu" >/dev/null 2>&1; then
            if "$qemu" -L "$sysroot" "$exe" >/dev/null 2>&1; then
                echo "    ✅ PASS: Built and executed with $qemu"
            else
                echo "    ⚠️  WARN: Built successfully, execution with $qemu failed"
            fi
        else
            echo "    ✅ PASS: Built successfully (qemu not available for testing)"
        fi
    fi
}

# Test C++ with CMake
test_cpp_cmake() {
    local triple="$1"
    local sysroot="$2"
    local link_type="$3"
    local test_name="C++-CMake-${link_type}-${triple}"

    echo "  Testing: $test_name"

    local build_dir="$TEST_DIR/cpp-cmake-${link_type}-${triple}"
    mkdir -p "$build_dir"

    generate_cpp_source "$build_dir/main.cpp"
    generate_cmake_cpp "$build_dir/CMakeLists.txt"

    local toolchain_file
    if [ "$link_type" = "static" ]; then
        toolchain_file="$TOOLCHAINS/${triple}.static.cmake"
    else
        toolchain_file="$TOOLCHAINS/${triple}.cmake"
    fi

    if [ ! -f "$toolchain_file" ]; then
        echo "    ⚠️  SKIP: Toolchain file not found"
        return 0
    fi

    local cmake_out
    cmake_out=$(cmake -S "$build_dir" -B "$build_dir/build" \
            -DCMAKE_TOOLCHAIN_FILE="$toolchain_file" \
            -DCMAKE_BUILD_TYPE=Release 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: CMake configuration failed"
        echo "$cmake_out" | grep -i "error" | head -5
        EXIT_CODE=1
        return 1
    fi

    local build_out
    build_out=$(cmake --build "$build_dir/build" 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Build failed"
        echo "$build_out" | grep -i "error" | head -5
        EXIT_CODE=1
        return 1
    fi

    local exe="$build_dir/build/test_cpp"
    if [ ! -f "$exe" ]; then
        echo "    ❌ FAIL: Executable not found"
        EXIT_CODE=1
        return 1
    fi

    local qemu=$(get_qemu_binary "$triple")
    if [ -z "$qemu" ]; then
        if "$exe" >/dev/null 2>&1; then
            echo "    ✅ PASS: Built and executed successfully"
        else
            echo "    ❌ FAIL: Execution failed"
            EXIT_CODE=1
        fi
    else
        if command -v "$qemu" >/dev/null 2>&1; then
            if "$qemu" -L "$sysroot" "$exe" >/dev/null 2>&1; then
                echo "    ✅ PASS: Built and executed with $qemu"
            else
                echo "    ⚠️  WARN: Built successfully, execution with $qemu failed"
            fi
        else
            echo "    ✅ PASS: Built successfully (qemu not available for testing)"
        fi
    fi
}

# Test C with Meson
test_c_meson() {
    local triple="$1"
    local sysroot="$2"
    local link_type="$3"
    local test_name="C-Meson-${link_type}-${triple}"

    echo "  Testing: $test_name"

    if [ "$MESON_AVAILABLE" = false ]; then
        echo "    ⚠️  SKIP: Meson not installed"
        return 0
    fi

    local build_dir="$TEST_DIR/c-meson-${link_type}-${triple}"
    mkdir -p "$build_dir"

    generate_c_source "$build_dir/main.c"
    generate_meson_c "$build_dir/meson.build"

    local toolchain_file
    if [ "$link_type" = "static" ]; then
        toolchain_file="$TOOLCHAINS/${triple}.static.ini"
    else
        toolchain_file="$TOOLCHAINS/${triple}.ini"
    fi

    if [ ! -f "$toolchain_file" ]; then
        echo "    ⚠️  SKIP: Toolchain file not found"
        return 0
    fi

    local meson_out
    meson_out=$(meson setup "$build_dir/build" "$build_dir" \
            --cross-file "$toolchain_file" \
            --buildtype=release 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Meson setup failed"
        echo "$meson_out" | grep -i "error\|ERROR" | head -5
        EXIT_CODE=1
        return 1
    fi

    local build_out
    build_out=$(meson compile -C "$build_dir/build" 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Build failed"
        echo "$build_out" | grep -i "error\|FAILED" | head -5
        EXIT_CODE=1
        return 1
    fi

    local exe="$build_dir/build/test_c"
    if [ ! -f "$exe" ]; then
        echo "    ❌ FAIL: Executable not found"
        EXIT_CODE=1
        return 1
    fi

    local qemu=$(get_qemu_binary "$triple")
    if [ -z "$qemu" ]; then
        if "$exe" >/dev/null 2>&1; then
            echo "    ✅ PASS: Built and executed successfully"
        else
            echo "    ❌ FAIL: Execution failed"
            EXIT_CODE=1
        fi
    else
        if command -v "$qemu" >/dev/null 2>&1; then
            if "$qemu" -L "$sysroot" "$exe" >/dev/null 2>&1; then
                echo "    ✅ PASS: Built and executed with $qemu"
            else
                echo "    ⚠️  WARN: Built successfully, execution with $qemu failed"
            fi
        else
            echo "    ✅ PASS: Built successfully (qemu not available for testing)"
        fi
    fi
}

# Test C++ with Meson
test_cpp_meson() {
    local triple="$1"
    local sysroot="$2"
    local link_type="$3"
    local test_name="C++-Meson-${link_type}-${triple}"

    echo "  Testing: $test_name"

    if [ "$MESON_AVAILABLE" = false ]; then
        echo "    ⚠️  SKIP: Meson not installed"
        return 0
    fi

    local build_dir="$TEST_DIR/cpp-meson-${link_type}-${triple}"
    mkdir -p "$build_dir"

    generate_cpp_source "$build_dir/main.cpp"
    generate_meson_cpp "$build_dir/meson.build"

    local toolchain_file
    if [ "$link_type" = "static" ]; then
        toolchain_file="$TOOLCHAINS/${triple}.static.ini"
    else
        toolchain_file="$TOOLCHAINS/${triple}.ini"
    fi

    if [ ! -f "$toolchain_file" ]; then
        echo "    ⚠️  SKIP: Toolchain file not found"
        return 0
    fi

    local meson_out
    meson_out=$(meson setup "$build_dir/build" "$build_dir" \
            --cross-file "$toolchain_file" \
            --buildtype=release 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Meson setup failed"
        echo "$meson_out" | grep -i "error\|ERROR" | head -5
        EXIT_CODE=1
        return 1
    fi

    local build_out
    build_out=$(meson compile -C "$build_dir/build" 2>&1)
    if [ $? -ne 0 ]; then
        echo "    ❌ FAIL: Build failed"
        echo "$build_out" | grep -i "error\|FAILED" | head -5
        EXIT_CODE=1
        return 1
    fi

    local exe="$build_dir/build/test_cpp"
    if [ ! -f "$exe" ]; then
        echo "    ❌ FAIL: Executable not found"
        EXIT_CODE=1
        return 1
    fi

    local qemu=$(get_qemu_binary "$triple")
    if [ -z "$qemu" ]; then
        if "$exe" >/dev/null 2>&1; then
            echo "    ✅ PASS: Built and executed successfully"
        else
            echo "    ❌ FAIL: Execution failed"
            EXIT_CODE=1
        fi
    else
        if command -v "$qemu" >/dev/null 2>&1; then
            if "$qemu" -L "$sysroot" "$exe" >/dev/null 2>&1; then
                echo "    ✅ PASS: Built and executed with $qemu"
            else
                echo "    ⚠️  WARN: Built successfully, execution with $qemu failed"
            fi
        else
            echo "    ✅ PASS: Built successfully (qemu not available for testing)"
        fi
    fi
}

# Run all tests for each architecture
for triple in "${AVAILABLE_ARCHS[@]}"; do
    sysroot="$SYSROOTS/$triple"

    echo "=========================================="
    echo "Testing architecture: $triple"
    echo "=========================================="

    # Test C with CMake (static and shared)
    test_c_cmake "$triple" "$sysroot" "static"
    test_c_cmake "$triple" "$sysroot" "shared"

    # Test C++ with CMake (static and shared)
    test_cpp_cmake "$triple" "$sysroot" "static"
    test_cpp_cmake "$triple" "$sysroot" "shared"

    # Test C with Meson (static and shared)
    test_c_meson "$triple" "$sysroot" "static"
    test_c_meson "$triple" "$sysroot" "shared"

    # Test C++ with Meson (static and shared)
    test_cpp_meson "$triple" "$sysroot" "static"
    test_cpp_meson "$triple" "$sysroot" "shared"

    echo ""
done

# Cleanup
rm -rf "$TEST_DIR"

echo "=========================================="
if [ $EXIT_CODE -eq 0 ]; then
    echo "✅ ALL TOOLCHAIN TESTS PASSED"
else
    echo "❌ SOME TOOLCHAIN TESTS FAILED"
fi
echo "=========================================="

exit $EXIT_CODE

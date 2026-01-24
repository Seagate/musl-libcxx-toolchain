#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

# Test script to verify no GPL/GCC contamination in built artifacts
# This checks sysroots for any GCC runtime libraries or symbols

SYSROOTS="${1:-/opt/sysroots}"
TOOLCHAINS="${2:-/toolchains}"
EXIT_CODE=0

echo "=========================================="
echo "GPL/GCC Contamination Test"
echo "=========================================="
echo ""

# Test 1: Check for GCC runtime libraries
echo "[TEST 1] Checking for GCC runtime libraries..."
if find "$SYSROOTS" -type f \( -name 'libgcc*.a' -o -name 'libgcc*.so*' \) 2>/dev/null | grep .; then
    echo "❌ FAIL: Found libgcc libraries!"
    EXIT_CODE=1
else
    echo "✅ PASS: No libgcc libraries found"
fi
echo ""

# Test 2: Check for GCC-specific startfiles (exclude musl's crt*.o which are legitimate)
echo "[TEST 2] Checking for GCC-specific startfiles..."
if find "$SYSROOTS" -type f \( -name 'crtbegin*.o' -o -name 'crtend*.o' \) 2>/dev/null | grep .; then
    echo "❌ FAIL: Found GCC-specific startfiles!"
    EXIT_CODE=1
else
    echo "✅ PASS: No GCC-specific startfiles found"
fi
echo ""

# Test 3: Check for libstdc++
echo "[TEST 3] Checking for libstdc++..."
if find "$SYSROOTS" -type f \( -name 'libstdc++*.a' -o -name 'libstdc++*.so*' \) 2>/dev/null | grep .; then
    echo "❌ FAIL: Found libstdc++ libraries!"
    EXIT_CODE=1
else
    echo "✅ PASS: No libstdc++ libraries found"
fi
echo ""

# Test 4: Check static libraries for problematic GNU symbols
# Exclude __gnu_h2f_ieee and __gnu_f2h_ieee which are LLVM's half-precision float functions
# Exclude __gnu_unwind_frame and __gnu_Unwind_Find_exidx which are ARM EHABI standard (not GPL)
echo "[TEST 4] Checking static libraries for problematic GNU symbols..."
GNU_SYMBOLS_FOUND=0
for lib in $(find "$SYSROOTS" -type f -name '*.a' 2>/dev/null); do
    # Filter out LLVM's legitimate __gnu_ half-precision float functions and ARM EHABI symbols
    if llvm-nm "$lib" 2>/dev/null | grep -i '__gnu_' | grep -v '__gnu_h2f_ieee' | grep -v '__gnu_f2h_ieee' | grep -v '__gnu_unwind_frame' | grep -v '__gnu_Unwind_Find_exidx'; then
        echo "❌ Found problematic __gnu_ symbols in: $lib"
        GNU_SYMBOLS_FOUND=1
    fi
done
if [ $GNU_SYMBOLS_FOUND -eq 0 ]; then
    echo "✅ PASS: No problematic __gnu_ symbols found in static libraries"
    echo "   (Note: __gnu_h2f_ieee/__gnu_f2h_ieee are LLVM's half-float functions, not GPL)"
    echo "   (Note: __gnu_unwind_frame/__gnu_Unwind_Find_exidx are ARM EHABI standard, not GPL)"
else
    echo "❌ FAIL: Found problematic __gnu_ symbols in static libraries"
    EXIT_CODE=1
fi
echo ""

# Test 5: Check shared libraries for problematic GNU symbols
echo "[TEST 5] Checking shared libraries for problematic GNU symbols..."
GNU_SO_SYMBOLS_FOUND=0
for lib in $(find "$SYSROOTS" -type f -name '*.so*' 2>/dev/null); do
    if llvm-nm "$lib" 2>/dev/null | grep -i '__gnu_' | grep -v '__gnu_h2f_ieee' | grep -v '__gnu_f2h_ieee' | grep -v '__gnu_unwind_frame' | grep -v '__gnu_Unwind_Find_exidx'; then
        echo "❌ Found problematic __gnu_ symbols in: $lib"
        GNU_SO_SYMBOLS_FOUND=1
    fi
done
if [ $GNU_SO_SYMBOLS_FOUND -eq 0 ]; then
    echo "✅ PASS: No problematic __gnu_ symbols found in shared libraries"
else
    echo "❌ FAIL: Found problematic __gnu_ symbols in shared libraries"
    EXIT_CODE=1
fi
echo ""

# Test 6: Verify we have LLVM/Clang libraries (positive check)
echo "[TEST 6] Verifying LLVM runtime libraries are present..."
if find "$SYSROOTS" -type f \( -name 'libclang_rt.builtins*.a' -o -name 'libclang_rt.builtins.a' \) 2>/dev/null | grep -q .; then
    echo "✅ PASS: Found compiler-rt builtins (expected)"
else
    echo "⚠️  WARNING: No compiler-rt builtins found"
fi
echo ""

# Test 7: Verify libc++ is present
echo "[TEST 7] Verifying libc++ libraries are present..."
if find "$SYSROOTS" -type f \( -name 'libc++.a' -o -name 'libc++.so*' \) 2>/dev/null | grep -q .; then
    echo "✅ PASS: Found libc++ libraries (expected)"
else
    echo "⚠️  WARNING: No libc++ libraries found"
fi
echo ""

# Test 8: Verify musl libc is present
echo "[TEST 8] Verifying musl libc is present..."
if find "$SYSROOTS" -type f -name 'libc.so' 2>/dev/null | grep -q .; then
    echo "✅ PASS: Found musl libc.so (expected)"
else
    echo "⚠️  WARNING: No musl libc.so found"
fi
echo ""

# Test 9: Check for glibc symbols
echo "[TEST 9] Checking for glibc-specific symbols..."
GLIBC_SYMBOLS_FOUND=0
for lib in $(find "$SYSROOTS" -type f \( -name '*.a' -o -name '*.so*' \) 2>/dev/null); do
    # Check for GLIBC version symbols
    if llvm-nm "$lib" 2>/dev/null | grep 'GLIBC_'; then
        echo "❌ Found GLIBC symbols in: $lib"
        GLIBC_SYMBOLS_FOUND=1
    fi
done
if [ $GLIBC_SYMBOLS_FOUND -eq 0 ]; then
    echo "✅ PASS: No glibc version symbols found"
else
    echo "❌ FAIL: Found glibc symbols"
    EXIT_CODE=1
fi
echo ""

# Test 10: Verify musl crt files are present (these are legitimate)
echo "[TEST 10] Verifying musl C runtime files..."
if find "$SYSROOTS" -type f \( -name 'crt1.o' -o -name 'crti.o' -o -name 'crtn.o' \) 2>/dev/null | grep -q .; then
    echo "✅ PASS: Found musl C runtime objects (expected: crt1.o, crti.o, crtn.o)"
else
    echo "⚠️  WARNING: No musl C runtime objects found"
fi
echo ""

echo "=========================================="
if [ $EXIT_CODE -eq 0 ]; then
    echo "✅ ALL TESTS PASSED - No GPL contamination detected"
else
    echo "❌ TESTS FAILED - GPL/GCC contamination detected"
fi
echo "=========================================="

exit $EXIT_CODE

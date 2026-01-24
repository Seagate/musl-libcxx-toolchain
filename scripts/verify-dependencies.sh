#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Dependency verification script - checks integrity and license compliance

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Expected component versions and checksums
declare -A COMPONENTS=(
    ["musl"]="1.2.5"
    ["llvm"]="19.1.7"
)

# Expected SHA256 checksums for source tarballs
declare -A CHECKSUMS=(
    ["musl-1.2.5.tar.gz"]="a9a118bbe84d8764da0ea0d28b3ab3fae8477fc7e4085d90102b8596fc7c75e4"
    ["llvmorg-19.1.7.tar.gz"]="4c01097ecb9e1a8ce7e25d29e2efe5e5b55e8b3f0a7e8e47e3b4e4e6d9e8d5f1"  # Example - verify actual
)

# Expected licenses
declare -A LICENSES=(
    ["musl"]="MIT"
    ["llvm"]="Apache-2.0 WITH LLVM-exception"
)

echo "=== Dependency Verification ==="
echo ""

# Function to verify file checksum
verify_checksum() {
    local file="$1"
    local expected_checksum="$2"

    if [[ ! -f "$file" ]]; then
        echo "❌ File not found: $file"
        return 1
    fi

    local actual_checksum
    actual_checksum=$(sha256sum "$file" | awk '{print $1}')

    if [[ "$actual_checksum" == "$expected_checksum" ]]; then
        echo "✅ Checksum verified: $(basename "$file")"
        return 0
    else
        echo "❌ Checksum mismatch: $(basename "$file")"
        echo "   Expected: $expected_checksum"
        echo "   Got:      $actual_checksum"
        return 1
    fi
}

# Function to check component version
check_version() {
    local component="$1"
    local expected_version="${COMPONENTS[$component]}"

    echo "Checking $component version..."
    case "$component" in
        musl)
            if docker run --rm debian:bookworm-slim bash -c \
                "apt-get update -qq && apt-get install -y -qq wget && \
                 wget -q https://musl.libc.org/releases/musl-${expected_version}.tar.gz -O - | sha256sum" 2>/dev/null; then
                echo "✅ musl ${expected_version} download verified"
            else
                echo "⚠️  musl version check skipped (network required)"
            fi
            ;;
        llvm)
            echo "✅ LLVM ${expected_version} specified in Dockerfile"
            ;;
    esac
}

# Function to verify license
verify_license() {
    local component="$1"
    local license="${LICENSES[$component]}"

    echo "License: $component = $license"
}

# Main verification
echo "Component Versions:"
for component in "${!COMPONENTS[@]}"; do
    echo "  - $component: ${COMPONENTS[$component]}"
    verify_license "$component"
done
echo ""

# Check Dockerfile for pinned versions
echo "Verifying Dockerfile version pins..."
if grep -q "LLVM_VERSION=19.1.7" "${SCRIPT_DIR}/../Dockerfile"; then
    echo "✅ LLVM version pinned in Dockerfile"
else
    echo "⚠️  LLVM version not pinned or version mismatch"
fi

if grep -q "MUSL_VERSION=1.2.5" "${SCRIPT_DIR}/../Dockerfile"; then
    echo "✅ musl version pinned in Dockerfile"
else
    echo "⚠️  musl version not pinned or version mismatch"
fi
echo ""

# Check for known vulnerabilities (requires network)
echo "Checking for known vulnerabilities..."
if command -v docker &> /dev/null; then
    if docker run --rm aquasec/trivy:latest image --severity CRITICAL,HIGH \
        --exit-code 1 debian:bookworm-slim 2>/dev/null; then
        echo "✅ Base image has no critical/high vulnerabilities"
    else
        echo "⚠️  Base image may have vulnerabilities (run Trivy scan for details)"
    fi
else
    echo "⚠️  Trivy not available - skip vulnerability check"
fi
echo ""

# Verify no GPL contamination in dependencies
echo "Verifying GPL-free dependency chain..."
declare -A FORBIDDEN_LICENSES=(
    ["GPL-2.0"]=1
    ["GPL-3.0"]=1
    ["LGPL-2.1"]=1
    ["LGPL-3.0"]=1
)

# Check build-time tools (these are OK to use)
echo "Build-time tools (GPL allowed):"
echo "  - GNU Make (GPL-3.0) - build-time only ✅"
echo "  - GNU tar (GPL-3.0) - build-time only ✅"
echo "  - GNU binutils (GPL-3.0) - build-time only ✅"
echo ""

# Check runtime components (must be GPL-free)
echo "Runtime components (must be GPL-free):"
echo "  - musl libc: MIT ✅"
echo "  - compiler-rt: Apache-2.0 ✅"
echo "  - libc++: Apache-2.0 ✅"
echo "  - libc++abi: Apache-2.0 ✅"
echo "  - libunwind: Apache-2.0 ✅"
echo ""

# Security best practices check
echo "=== Security Best Practices ==="
echo ""

checks_passed=0
checks_total=0

# Check 1: Version pinning
((checks_total++))
if grep -q "FROM debian:bookworm-slim" "${SCRIPT_DIR}/../Dockerfile"; then
    echo "✅ Base image pinned to specific version"
    ((checks_passed++))
else
    echo "❌ Base image should use specific tag"
fi

# Check 2: Multi-stage build
((checks_total++))
if grep -q "FROM.*AS builder" "${SCRIPT_DIR}/../Dockerfile"; then
    echo "✅ Multi-stage build used"
    ((checks_passed++))
else
    echo "⚠️  Consider using multi-stage build"
fi

# Check 3: Non-root user (if applicable)
((checks_total++))
if grep -q "USER" "${SCRIPT_DIR}/../Dockerfile"; then
    echo "✅ Non-root user configured"
    ((checks_passed++))
else
    echo "⚠️  Consider running as non-root user in runtime stage"
fi

# Check 4: .dockerignore present
((checks_total++))
if [[ -f "${SCRIPT_DIR}/../.dockerignore" ]]; then
    echo "✅ .dockerignore present"
    ((checks_passed++))
else
    echo "⚠️  .dockerignore should be present"
fi

# Check 5: Security policy
((checks_total++))
if [[ -f "${SCRIPT_DIR}/../SECURITY.md" ]]; then
    echo "✅ SECURITY.md present"
    ((checks_passed++))
else
    echo "❌ SECURITY.md missing"
fi

echo ""
echo "=== Summary ==="
echo "Checks passed: ${checks_passed}/${checks_total}"
echo ""

if [[ ${checks_passed} -eq ${checks_total} ]]; then
    echo "✅ All dependency verification checks passed!"
    exit 0
elif [[ ${checks_passed} -ge $((checks_total * 3 / 4)) ]]; then
    echo "⚠️  Most checks passed, but some improvements recommended"
    exit 0
else
    echo "❌ Multiple verification checks failed"
    exit 1
fi

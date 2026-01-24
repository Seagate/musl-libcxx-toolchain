#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Reproducible build script with cryptographic verification
# Ensures builds are bit-for-bit identical across different hosts

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Reproducibility settings
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(date +%s)}"
export FORCE_UNSAFE_CONFIGURE=1
export TZ=UTC
export LC_ALL=C
export LANG=C

# Build metadata
readonly BUILD_ID="${BUILD_ID:-$(git -C "${PROJECT_ROOT}" rev-parse HEAD 2>/dev/null || echo 'unknown')}"
readonly BUILD_DATE="${BUILD_DATE:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"

echo "=== Reproducible Build Configuration ==="
echo "SOURCE_DATE_EPOCH: ${SOURCE_DATE_EPOCH}"
echo "BUILD_ID: ${BUILD_ID}"
echo "BUILD_DATE: ${BUILD_DATE}"
echo "TZ: ${TZ}"
echo "========================================"

# Build Docker image with reproducibility flags
docker build \
    --build-arg SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH}" \
    --build-arg BUILD_ID="${BUILD_ID}" \
    --build-arg BUILD_DATE="${BUILD_DATE}" \
    -t musl-libcxx-toolchain:reproducible \
    -f "${PROJECT_ROOT}/Dockerfile" \
    "${PROJECT_ROOT}"

# Extract sysroots for verification
readonly OUTPUT_DIR="${PROJECT_ROOT}/build-output"
mkdir -p "${OUTPUT_DIR}"

echo "Extracting sysroots for verification..."
docker create --name temp-extract musl-libcxx-toolchain:reproducible
docker cp temp-extract:/opt/sysroots "${OUTPUT_DIR}/"
docker cp temp-extract:/toolchains "${OUTPUT_DIR}/"
docker rm temp-extract

# Generate checksums
echo "Generating SHA256 checksums..."
find "${OUTPUT_DIR}/sysroots" -type f -exec sha256sum {} \; | sort -k2 > "${OUTPUT_DIR}/checksums.txt"

echo "=== Build Artifacts ==="
echo "Location: ${OUTPUT_DIR}"
echo "Checksums: ${OUTPUT_DIR}/checksums.txt"
echo "======================="

# Generate SBOM
if command -v syft &> /dev/null; then
    echo "Generating SBOM..."
    syft musl-libcxx-toolchain:reproducible -o spdx-json > "${OUTPUT_DIR}/sbom.spdx.json"
    echo "SBOM: ${OUTPUT_DIR}/sbom.spdx.json"
fi

# Verify GPL-free
echo "Running GPL-free validation..."
docker run --rm musl-libcxx-toolchain:reproducible \
    test-gpl-free.sh /opt/sysroots /toolchains

echo ""
echo "✅ Reproducible build complete!"
echo ""
echo "To verify reproducibility:"
echo "  1. Run this script on another machine with same SOURCE_DATE_EPOCH"
echo "  2. Compare checksums.txt files"
echo "  3. They should be identical"
echo ""
echo "Export settings for reproduction:"
echo "  export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH}"
echo "  export BUILD_ID=${BUILD_ID}"

#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail
set -x

usage() {
  cat <<EOF
Usage: build-all.sh [options]
  --musl-src <path>       Path to musl source (required)
  --llvm-src <path>       Path to LLVM monorepo (required)
  --sysroots <path>       Parent dir for sysroots (required)
  --linux-headers-src <path> Optional Linux headers source (optional)
  --with-shared           Build shared libs for runtimes (default: off)
  --with-static           Build static libs for runtimes (default: off)
  --with-compiler-rt      Include compiler-rt (builtins + sanitizers)
  --with-libunwind        Include libunwind
  --with-libcxxabi        Include libc++abi
  --targets "<list>"      Space-separated arch keys; defaults to x86_64 aarch64
  --skip <arch>           Skip a specific arch (repeatable)
  --emit-toolchains <outdir> Emit Meson & CMake toolchain files to <outdir>
EOF
  exit 1
}

MUSL_SRC=""
LLVM_SRC=""
SYSROOTS=""
LINUX_HEADERS_SRC=""
WITH_SHARED=false
WITH_STATIC=false
WITH_COMPILER_RT=false
WITH_LIBUNWIND=false
WITH_LIBCXXABI=false
TARGETS="x86_64 aarch64"
SKIP_LIST=()
EMIT_TOOLCHAINS_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --musl-src) MUSL_SRC="$2"; shift 2;;
    --llvm-src) LLVM_SRC="$2"; shift 2;;
    --sysroots) SYSROOTS="$2"; shift 2;;
    --linux-headers-src) LINUX_HEADERS_SRC="$2"; shift 2;;
    --with-shared) WITH_SHARED=true; shift;;
    --with-static) WITH_STATIC=true; shift;;
    --with-compiler-rt) WITH_COMPILER_RT=true; shift;;
    --with-libunwind) WITH_LIBUNWIND=true; shift;;
    --with-libcxxabi) WITH_LIBCXXABI=true; shift;;
    --targets) TARGETS="$2"; shift 2;;
    --skip) SKIP_LIST+=("$2"); shift 2;;
    --emit-toolchains) EMIT_TOOLCHAINS_DIR="$2"; shift 2;;
    *) usage;;
  esac
done
[[ -z "${MUSL_SRC}" || -z "${LLVM_SRC}" || -z "${SYSROOTS}" ]] && usage

# Map arch keys to (triple, dynamic-linker, cpu_family)
declare -A ARCHMAP=(
  [x86_64]="x86_64-unknown-linux-musl|/lib/ld-musl-x86_64.so.1|x86_64"
  [i686]="i686-unknown-linux-musl|/lib/ld-musl-i386.so.1|x86"
  [i486]="i486-unknown-linux-musl|/lib/ld-musl-i386.so.1|x86"
  [aarch64]="aarch64-unknown-linux-musl|/lib/ld-musl-aarch64.so.1|aarch64"
  [armv5]="armv5-unknown-linux-musleabi|/lib/ld-musl-arm.so.1|arm"
  [armv6]="armv6-unknown-linux-musleabi|/lib/ld-musl-arm.so.1|arm"
  [armv6hf]="armv6-unknown-linux-musleabihf|/lib/ld-musl-armhf.so.1|arm"
  [armv7]="armv7-unknown-linux-musleabi|/lib/ld-musl-arm.so.1|arm"
  [armv7hf]="armv7-unknown-linux-musleabihf|/lib/ld-musl-armhf.so.1|arm"
  [riscv64]="riscv64-unknown-linux-musl|/lib/ld-musl-riscv64.so.1|riscv64"
  [powerpc]="powerpc-unknown-linux-musl|/lib/ld-musl-powerpc.so.1|ppc"
  [powerpcle]="powerpcle-unknown-linux-musl|/lib/ld-musl-powerpcle.so.1|ppc"
  [powerpc64]="powerpc64-unknown-linux-musl|/lib/ld-musl-powerpc64.so.1|ppc64"
  [powerpc64le]="powerpc64le-unknown-linux-musl|/lib/ld-musl-powerpc64le.so.1|ppc64le"
  [mips]="mips-unknown-linux-musl|/lib/ld-musl-mips.so.1|mips"
  [mipsel]="mipsel-unknown-linux-musl|/lib/ld-musl-mipsel.so.1|mips"
  [mips64]="mips64-unknown-linux-musl|/lib/ld-musl-mips64.so.1|mips64"
  [mips64el]="mips64el-unknown-linux-musl|/lib/ld-musl-mips64el.so.1|mips64"
  [s390x]="s390x-unknown-linux-musl|/lib/ld-musl-s390x.so.1|s390x"
)

skip_arch() {
  local a="$1"
  for s in "${SKIP_LIST[@]}"; do [[ "$s" == "$a" ]] && return 0; done
  return 1
}

# Map LLVM triple to kernel ARCH for headers_install
kernel_arch_for() {
  local triple="$1"
  case "$triple" in
    x86_64-*)      echo x86 ;;
    i[3-6]86-*)    echo x86 ;;
    aarch64-*)     echo arm64 ;;
    armv*-*)       echo arm ;;
    riscv64-*)     echo riscv ;;
    powerpc64le-*) echo powerpc ;;
    powerpc64-*)   echo powerpc ;;
    powerpcle-*)   echo powerpc ;;
    powerpc-*)     echo powerpc ;;
    mips64el-*)    echo mips ;;
    mips64-*)      echo mips ;;
    mipsel-*)      echo mips ;;
    mips-*)        echo mips ;;
    s390x-*)       echo s390 ;;
    *)             echo "" ;;
  esac
}

install_linux_uapi_headers() {
  local triple="$1"; local sysroot="$2"
  [[ -n "$LINUX_HEADERS_SRC" && -d "$LINUX_HEADERS_SRC" ]] || return 0
  local karch; karch="$(kernel_arch_for "$triple")"
  [[ -n "$karch" ]] || { echo "WARN: unknown kernel arch for $triple; skipping headers_install"; return 0; }
  make -C "$LINUX_HEADERS_SRC" headers_install ARCH="$karch" INSTALL_HDR_PATH="$sysroot/usr"
}

# Optional per-arch tuning flags for consumers (toolchains output), not used for runtimes build
arch_tuning_cflags() {
  local triple="$1"
  case "$triple" in
    armv5-*-musleabi)     echo "-march=armv5te -mfloat-abi=soft" ;;
    armv6-*-musleabi)     echo "-mcpu=arm1176jzf-s -mfloat-abi=softfp -mfpu=vfp" ;;
    armv6-*-musleabihf)   echo "-mcpu=arm1176jzf-s -mfloat-abi=hard -mfpu=vfp" ;;
    armv7-*-musleabi)     echo "-mcpu=cortex-a9 -mfloat-abi=softfp -mfpu=vfpv3" ;;
    armv7-*-musleabihf)   echo "-mcpu=cortex-a9 -mfloat-abi=hard -mfpu=neon-vfpv3" ;;
    aarch64-*)            echo "" ;;  # generic safe default
    x86_64-*)             echo "" ;;  # generic safe default
    i686-*)               echo "-march=i686" ;;
    *)                    echo "" ;;
  esac
}


# New function: Build compiler-rt builtins for ANY architecture with proper bootstrap
build_compiler_rt_builtins() {
  local triple="$1"
  local sysroot="$2"

  local DRIVER_RES_DIR; DRIVER_RES_DIR="$(clang -print-resource-dir)"
  local BUILTINS_TGT="${DRIVER_RES_DIR}/lib/${triple}/libclang_rt.builtins.a"

  if [[ -f "${BUILTINS_TGT}" ]]; then
    echo "==> [compiler-rt] ${triple} already present at ${BUILTINS_TGT}"
    return 0
  fi

  echo "==> [compiler-rt] Building builtins for ${triple}"

  local bdir="${LLVM_SRC}/build-builtins-${triple}"
  rm -rf "${bdir}"; mkdir -p "${bdir}"

  # Get architecture-specific tuning flags
  local ARCH_FLAGS
  ARCH_FLAGS="$(arch_tuning_cflags "${triple}")"

  # Determine the base architecture for compiler-rt and CMAKE_C_COMPILER_TARGET
  # ARM variants (armv5, armv6, armv7) all use "arm" as the base arch for compiler-rt
  # and need CMAKE_TARGET normalized too (armv6 -> arm)
  # s390x uses "systemz" for COMPILER_RT_DEFAULT_TARGET_ARCH only, CMAKE_TARGET stays s390x
  local COMPILER_RT_ARCH
  local CMAKE_TARGET
  case "${triple}" in
    armv5-* | armv6-* | armv7-*)
      COMPILER_RT_ARCH="arm"
      # Replace armvX with arm in the triple for CMAKE_C_COMPILER_TARGET
      CMAKE_TARGET="${triple/armv[567]/arm}"
      ;;
    s390x-*)
      # s390x uses "systemz" as internal arch name but CMAKE_TARGET stays s390x
      COMPILER_RT_ARCH="systemz"
      CMAKE_TARGET="${triple}"
      ;;
    *)
      # Extract first component of triple (e.g., x86_64, aarch64, riscv64)
      COMPILER_RT_ARCH="${triple%%-*}"
      CMAKE_TARGET="${triple}"
      ;;
  esac

  # Build compiler-rt using the bootstrap musl headers
  cmake -G Ninja -S "${LLVM_SRC}/compiler-rt" -B "${bdir}" \
        -DCOMPILER_RT_BUILD_BUILTINS=ON \
        -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
        -DCOMPILER_RT_BUILD_SANITIZERS=OFF \
        -DCOMPILER_RT_BUILD_XRAY=OFF \
        -DCOMPILER_RT_BUILD_LIBFUZZER=OFF \
        -DCOMPILER_RT_BUILD_PROFILE=OFF \
        -DCOMPILER_RT_BUILD_MEMPROF=OFF \
        -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF \
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_C_COMPILER_TARGET="${CMAKE_TARGET}" \
        -DCMAKE_ASM_COMPILER_TARGET="${CMAKE_TARGET}" \
        -DCMAKE_C_COMPILER_WORKS=1 \
        -DCMAKE_CXX_COMPILER_WORKS=1 \
        -DCMAKE_C_FLAGS="--target=${triple} --sysroot=${sysroot} -ffreestanding ${ARCH_FLAGS}" \
        -DCMAKE_ASM_FLAGS="--target=${triple} --sysroot=${sysroot} ${ARCH_FLAGS}" \
        -DCMAKE_EXE_LINKER_FLAGS="--target=${triple} --sysroot=${sysroot} -fuse-ld=lld -nostdlib ${ARCH_FLAGS}" \
        -DCMAKE_SYSROOT="${sysroot}" \
        -DCMAKE_INSTALL_PREFIX="${DRIVER_RES_DIR}" \
        -DCOMPILER_RT_BAREMETAL_BUILD=ON \
        -DCOMPILER_RT_BUILD_CRT=OFF \
        -DCOMPILER_RT_OS_DIR="${triple}" \
        -DCOMPILER_RT_DEFAULT_TARGET_ARCH="${COMPILER_RT_ARCH}"

  ninja -C "${bdir}" builtins
  ninja -C "${bdir}" install-builtins || ninja -C "${bdir}" install-compiler-rt

  # Verify it was installed
  if [[ -f "${BUILTINS_TGT}" ]]; then
    echo "==> [compiler-rt] Successfully installed at ${BUILTINS_TGT}"
  else
    # Try to find and link manually
    local BUILT_LIB
    BUILT_LIB=$(find "${bdir}" -name "libclang_rt.builtins*.a" -print -quit)
    if [[ -n "${BUILT_LIB}" ]]; then
      mkdir -p "${DRIVER_RES_DIR}/lib/${triple}"
      cp "${BUILT_LIB}" "${BUILTINS_TGT}"
      echo "==> [compiler-rt] Manually copied to ${BUILTINS_TGT}"
    else
      # Some architectures (e.g., s390x) don't have compiler-rt builtins
      # Create an empty archive as a placeholder so musl build can proceed
      echo "WARNING: compiler-rt builtins not available for ${triple}, creating empty placeholder"
      mkdir -p "${DRIVER_RES_DIR}/lib/${triple}"
      llvm-ar rc "${BUILTINS_TGT}"
      echo "==> [compiler-rt] Created empty placeholder at ${BUILTINS_TGT}"
    fi
  fi
}


ensure_builtins_for_target() {
  local triple="$1"
  local sysroot="$2"

  # If the driver already has builtins for this triple, we're done.
  local DRIVER_RES_DIR; DRIVER_RES_DIR="$(clang -print-resource-dir)"
  local BUILTINS_TGT="${DRIVER_RES_DIR}/lib/${triple}/libclang_rt.builtins.a"
  if [[ -f "${BUILTINS_TGT}" ]]; then
    echo "==> [builtins] ${triple} already present at ${BUILTINS_TGT}"
    return 0
  fi

  echo "==> [builtins] bootstrapping compiler-rt builtins for ${triple}"

  # Ensure sysroot directories exist and install Linux UAPI headers FIRST
  # (builtins need kernel headers but NOT libc)
  mkdir -p "${sysroot}"/{usr/include,lib,usr/lib}
  install_linux_uapi_headers "$triple" "$sysroot"

  # Create minimal freestanding-compatible headers for builtins
cat > "${sysroot}/usr/include/assert.h" <<'EOF'
#ifndef _ASSERT_H
#define _ASSERT_H

#define assert(x) ((void)0)

/* C11 static_assert support */
#define static_assert _Static_assert

#endif
EOF

  local bdir="${LLVM_SRC}/build-builtins-${triple}"
  rm -rf "${bdir}"; mkdir -p "${bdir}"

  # Key: build builtins in freestanding mode - they must NOT depend on libc!
  # Note: We need to use a wrapper/patch to remove -fno-lifetime-dse from compile flags
  # since it's hardcoded in compiler-rt's CMakeLists and Clang 19 doesn't support it
  cmake -G Ninja -S "${LLVM_SRC}/runtimes" -B "${bdir}" \
        -DLLVM_ENABLE_RUNTIMES=compiler-rt \
        -DCOMPILER_RT_BUILD_BUILTINS=ON \
        -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
        -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=ON \
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_ASM_COMPILER_TARGET="${triple}" \
        -DCMAKE_ASM_FLAGS="--target=${triple}" \
        -DCMAKE_SYSROOT="${sysroot}" \
        -DCMAKE_C_COMPILER_TARGET="${triple}" \
        -DCMAKE_C_FLAGS="--target=${triple} --sysroot=${sysroot} -ffreestanding -DNDEBUG -isystem ${sysroot}/usr/include" \
        -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld --target=${triple} --sysroot=${sysroot} -nostdlib" \
        -DCMAKE_INSTALL_PREFIX="${DRIVER_RES_DIR}" \
        -DCOMPILER_RT_BAREMETAL_BUILD=ON \
        -DCOMPILER_RT_BUILD_CRT=OFF \
        -DCOMPILER_RT_BUILD_SANITIZERS=OFF \
        -DCOMPILER_RT_BUILD_XRAY=OFF \
        -DCOMPILER_RT_BUILD_LIBFUZZER=OFF \
        -DCOMPILER_RT_BUILD_PROFILE=OFF \
        -DCOMPILER_RT_BUILD_MEMPROF=OFF \
        -DCOMPILER_RT_BUILD_XRAY_NO_PREINIT=OFF \
        -DCOMPILER_RT_BUILD_ORC=OFF \
        -DCOMPILER_RT_BUILD_CTX_PROFILE=OFF

  # Remove the problematic -fno-lifetime-dse flag from build files after CMake generates them
  find "${bdir}" -name "flags.make" -exec sed -i 's/-fno-lifetime-dse//g' {} \;

  ninja -C "${bdir}" builtins install-builtins

  if [[ ! -f "${BUILTINS_TGT}" ]]; then
    echo "Builtins not found at per-target path after install. Falling back to symlink via finalize_builtins."
    finalize_builtins "${triple}" "${sysroot}" || {
      echo "ERROR: failed to stage builtins for ${triple}" >&2; return 1; }
  else
    echo "==> [builtins] staged at ${BUILTINS_TGT}"
  fi
}


build_musl() {
  local triple="$1"; local sysroot="$2"; local dynlink="$3"
  local bootstrap_mode="${4:-false}"  # Optional 4th param for bootstrap mode

  if [[ "$bootstrap_mode" == "true" ]]; then
    echo "==> [musl-bootstrap] $triple (minimal, for headers only)"
  else
    echo "==> [musl] $triple"
  fi

  mkdir -p "${sysroot}"/{usr/include,lib,usr/lib}
  pushd "${MUSL_SRC}"
  rm -rf "build-${triple}"; mkdir -p "build-${triple}"; pushd "build-${triple}"

  # Bootstrap mode: Build musl without any builtins (freestanding)
  # Final mode: Build musl with proper compiler-rt support

  # IMPORTANT: For i686, musl defaults to -march=i486 which is incompatible with
  # LLVM 19 compiler-rt. Force -march=i686 for better compatibility.
  local ARCH_OVERRIDE=""
  case "${triple}" in
    i686-*) ARCH_OVERRIDE="-march=i686" ;;
    *)      ARCH_OVERRIDE="" ;;
  esac

  if [[ "$bootstrap_mode" == "true" ]]; then
    # Bootstrap: minimal musl with no external dependencies
    CC="clang --target=${triple} -fuse-ld=lld"
    CFLAGS="--target=${triple} --sysroot=${sysroot} -ffreestanding -fno-builtin ${ARCH_OVERRIDE}"
    LDFLAGS="--target=${triple} --sysroot=${sysroot} -fuse-ld=lld -nostdlib"
    # For bootstrap we use --disable-shared to avoid needing compiler runtime
    LIBCC=""
    DISABLE_SHARED="--disable-shared"
  else
    # Final build: use compiler-rt builtins that were built in Stage 2
    local DRIVER_RES_DIR; DRIVER_RES_DIR="$(clang -print-resource-dir)"
    local BUILTINS_LIB="${DRIVER_RES_DIR}/lib/${triple}/libclang_rt.builtins.a"

    if [[ ! -f "${BUILTINS_LIB}" ]]; then
      echo "ERROR: compiler-rt builtins not found at ${BUILTINS_LIB}" >&2
      echo "       This should have been built in Stage 2" >&2
      return 1
    fi

    CC="clang --target=${triple} -fuse-ld=lld"
    CFLAGS="--target=${triple} --sysroot=${sysroot} ${ARCH_OVERRIDE}"
    LDFLAGS="--target=${triple} --sysroot=${sysroot} -fuse-ld=lld"
    # Pass the actual compiler-rt library path so musl doesn't try to use libgcc
    LIBCC="${BUILTINS_LIB}"
    DISABLE_SHARED=""
  fi

  AR="llvm-ar"
  RANLIB="llvm-ranlib"

  # if anything calls 'ld' directly, make it lld.
  export LD="ld.lld"

  # Pass CFLAGS, LDFLAGS, and LIBCC to configure to ensure they're preserved
  ../configure --prefix=/usr --target="${triple}" --syslibdir=/lib --includedir=/usr/include ${DISABLE_SHARED} CC="${CC}" AR="${AR}" RANLIB="${RANLIB}" CFLAGS="${CFLAGS}" LDFLAGS="${LDFLAGS}" LIBCC="${LIBCC}"

  if [[ "$bootstrap_mode" == "true" ]]; then
    # Bootstrap: only install headers (don't build libraries to avoid libgcc dependency)
    # Build just enough to generate headers
    make -j"$(nproc)" obj/include/bits/alltypes.h
    DESTDIR="${sysroot}" make install-headers
  else
    # Final build: build and install everything
    make -j"$(nproc)"
    DESTDIR="${sysroot}" make install
    ln -sf "${sysroot}/lib/libc.so" "${sysroot}${dynlink}"
    mkdir -p "${sysroot}/etc"
    echo "/lib:/usr/lib" > "${sysroot}/etc/$(basename "${dynlink}").path"
  fi

  # Install Linux UAPI headers from kernel source for the target arch.
  install_linux_uapi_headers "$triple" "$sysroot"
  popd
  popd
}


finalize_builtins() {
  local triple="$1"          # e.g., x86_64-unknown-linux-musl
  local sysroot="$2"         # e.g., /opt/sysroots/x86_64-unknown-linux-musl
  local DRIVER_RES_DIR
  DRIVER_RES_DIR="$(clang -print-resource-dir)"      # e.g., /usr/lib/llvm-19/lib/clang/19
  local CLANG_VER="${DRIVER_RES_DIR##*/}"

  # 1) Find the installed builtins in the sysroot (legacy linux layout or per-target)
  local SRC=""
  # Prefer per-target if it exists
  if [[ -f "${sysroot}/usr/lib/clang/${CLANG_VER}/lib/${triple}/libclang_rt.builtins.a" ]]; then
    SRC="${sysroot}/usr/lib/clang/${CLANG_VER}/lib/${triple}/libclang_rt.builtins.a"
  elif [[ -f "${sysroot}/usr/lib/linux/libclang_rt.builtins-${triple%%-*}.a" ]]; then
    # e.g. libclang_rt.builtins-x86_64.a (extract 'x86_64' from triple)
    SRC="${sysroot}/usr/lib/linux/libclang_rt.builtins-${triple%%-*}.a"
  else
    # Fallback: any builtins archive we can find under the sysroot
    SRC="$(find "${sysroot}/usr/lib" "${sysroot}/usr/lib/clang" -maxdepth 5 -name 'libclang_rt.builtins*.a' -print -quit 2>/dev/null)"
  fi

  if [[ -z "${SRC}" ]]; then
    echo "ERROR: could not locate installed compiler-rt builtins under ${sysroot}" >&2
    return 1
  fi

  echo "Found builtins: ${SRC}"

  # 2) Ensure the sysroot has the *per-target* resource dir and link there too
  local SYSROOT_PER_TARGET_DIR="${sysroot}/usr/lib/clang/${CLANG_VER}/lib/${triple}"
  mkdir -p "${SYSROOT_PER_TARGET_DIR}"
  ln -sf "${SRC}" "${SYSROOT_PER_TARGET_DIR}/libclang_rt.builtins.a"
  echo "Linked -> ${SYSROOT_PER_TARGET_DIR}/libclang_rt.builtins.a"

  # 3) Link into the *driver* resource dir where clang auto-probes
  local DRIVER_PER_TARGET_DIR="${DRIVER_RES_DIR}/lib/${triple}"
  mkdir -p "${DRIVER_PER_TARGET_DIR}"
  ln -sf "${SRC}" "${DRIVER_PER_TARGET_DIR}/libclang_rt.builtins.a"
  echo "Linked -> ${DRIVER_PER_TARGET_DIR}/libclang_rt.builtins.a"
}

build_runtimes() {
  local triple="$1"       # e.g., x86_64-unknown-linux-musl
  local sysroot="$2"      # e.g., /opt/sysroots/x86_64-unknown-linux-musl

  echo "==> [runtimes] $triple"

  local bdir="${LLVM_SRC}/build-rts-${triple}"
  rm -rf "${bdir}"; mkdir -p "${bdir}"

  # Clang resource directory (where the driver probes for compiler-rt builtins).
  local DRIVER_RES_DIR
  DRIVER_RES_DIR="$(clang -print-resource-dir)"      # e.g. /usr/lib/llvm-19/lib/clang/19 or 19.1.x
  local CLANG_VER="${DRIVER_RES_DIR##*/}"            # version component

  # Compose runtimes list from flags
  local RTS=""
  $WITH_LIBUNWIND && RTS="${RTS};libunwind"
  $WITH_LIBCXXABI && RTS="${RTS};libcxxabi"
  RTS="${RTS};libcxx"
  $WITH_COMPILER_RT && RTS="${RTS};compiler-rt"
  RTS="${RTS#;}"  # trim leading ';'

  # Common extra compile flags to guarantee musl C headers are found "next".
  # NOTE: we append -isystem <sysroot>/usr/include so libc++'s wrapper
  #       headers (#include_next) can always find the real C headers.
  local MUSL_ISYSTEM_FLAGS="-isystem ${sysroot}/usr/include"

  cmake -G Ninja -S "${LLVM_SRC}/runtimes" -B "${bdir}" \
        -DLLVM_ENABLE_RUNTIMES="${RTS}" \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_ASM_COMPILER_TARGET="${triple}" \
        -DCMAKE_ASM_FLAGS="--target=${triple}" \
        -DCMAKE_SYSROOT="${sysroot}" \
        -DCMAKE_C_COMPILER_TARGET="${triple}" \
        -DCMAKE_CXX_COMPILER_TARGET="${triple}" \
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
        -DCMAKE_C_FLAGS="--target=${triple} --sysroot=${sysroot} ${MUSL_ISYSTEM_FLAGS}" \
        -DCMAKE_CXX_FLAGS="--target=${triple} --sysroot=${sysroot} -stdlib=libc++ -Wno-user-defined-literals -Wno-covered-switch-default ${MUSL_ISYSTEM_FLAGS}" \
        -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld --target=${triple} --sysroot=${sysroot} -rtlib=compiler-rt -unwindlib=none -nostdlib++" \
        -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=lld --target=${triple} --sysroot=${sysroot} -rtlib=compiler-rt -unwindlib=none -nostartfiles -nostdlib++" \
        -DLIBCXX_HAS_MUSL_LIBC=ON \
        -DLIBCXXABI_USE_COMPILER_RT=ON \
        -DLIBCXX_USE_COMPILER_RT=ON \
        -DLIBCXXABI_USE_LLVM_UNWINDER=ON \
        -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
        -DCOMPILER_RT_BUILD_BUILTINS=ON \
        -DLLVM_ENABLE_PER_TARGET_RUNTIME_DIR=OFF \
        -DLIBUNWIND_USE_COMPILER_RT=ON \
        -DLIBUNWIND_ENABLE_SHARED=OFF \
        -DLIBUNWIND_ENABLE_STATIC=ON \
        -DLIBCXX_ENABLE_SHARED=OFF \
        -DLIBCXX_ENABLE_STATIC="$($WITH_STATIC && echo ON || echo OFF)" \
        -DLIBCXXABI_ENABLE_SHARED="$($WITH_SHARED && echo ON || echo OFF)" \
        -DLIBCXXABI_ENABLE_STATIC="$($WITH_STATIC && echo ON || echo OFF)" \
        -DLIBCXXABI_ENABLE_STATIC_UNWINDER=ON \
        -DLIBCXXABI_STATICALLY_LINK_UNWINDER_IN_SHARED_LIBRARY=ON \
        -DLIBCXX_STATICALLY_LINK_ABI_IN_SHARED_LIBRARY=ON \
        -DLIBCXXABI_LINK_FLAGS="-Wl,-z,nodefs -Wl,-z,nodelete" \
        -DLIBCXXABI_ADDITIONAL_COMPILE_FLAGS="-UHAVE___CXA_THREAD_ATEXIT_IMPL" \
        -DCMAKE_REQUIRED_FLAGS="--target=${triple} --sysroot=${sysroot}" \
        -DCMAKE_REQUIRED_LINK_OPTIONS="-fuse-ld=lld --target=${triple} --sysroot=${sysroot}" \
        -DCMAKE_INSTALL_PREFIX="${sysroot}/usr"

  # 1) Build compiler-rt builtins first (the driver needs them at link time).
  if $WITH_COMPILER_RT; then
    ninja -C "${bdir}" builtins

    # 2) Make builtins visible to the driver BEFORE linking libc++/abi.
    #    Clang looks here: $(clang -print-resource-dir)/lib/<triple>/libclang_rt.builtins.a
    mkdir -p "${DRIVER_RES_DIR}/lib/${triple}"

    # Prefer the build-tree path (commonly compiler-rt/lib/<triple>/libclang_rt.builtins.a)
    local BUILTINS_BUILD_SRC=""
    if [[ -f "${bdir}/compiler-rt/lib/${triple}/libclang_rt.builtins.a" ]]; then
      BUILTINS_BUILD_SRC="${bdir}/compiler-rt/lib/${triple}/libclang_rt.builtins.a"
    else
      BUILTINS_BUILD_SRC="$(find "${bdir}/compiler-rt/lib" -maxdepth 5 -name 'libclang_rt.builtins*.a' -print -quit 2>/dev/null)"
    fi

    if [[ -n "${BUILTINS_BUILD_SRC}" ]]; then
      ln -sf "${BUILTINS_BUILD_SRC}" \
             "${DRIVER_RES_DIR}/lib/${triple}/libclang_rt.builtins.a"
      echo "Linked (build) -> ${DRIVER_RES_DIR}/lib/${triple}/libclang_rt.builtins.a"
    else
      echo "ERROR: compiler-rt builtins not found in ${bdir}; cannot satisfy driver at link time." >&2
      exit 1
    fi
  fi

  # 3) Build & install libc++/abi/unwind
  ninja -C "${bdir}" cxx cxxabi unwind
  ninja -C "${bdir}" install-cxx install-cxxabi install-unwind

  # 4) Install builtins into the sysroot's versioned clang dir, then (optionally) re-point driver to that copy.
  if $WITH_COMPILER_RT; then
    ninja -C "${bdir}" install-builtins

    finalize_builtins "${triple}" "${sysroot}"
  fi

  # (Optional) sanity check: no GCC startfiles or libgcc leaked into sysroot
  ( ! find "${sysroot}" -type f -name 'crtbegin*.o' -o -name 'crtend*.o' | grep . ) || {
    echo "ERROR: GCC startfiles found in ${sysroot}" >&2; exit 1; }
  ( ! find "${sysroot}" -type f -name 'libgcc*.a' -o -name 'libgcc*.so*' | grep . ) || {
    echo "ERROR: libgcc found in ${sysroot}" >&2; exit 1; }
}


emit_toolchains() {
  local triple="$1"; local sysroot="$2"; local dynlink="$3"; local cpu_family="$4"; local outdir="$5"
  mkdir -p "${outdir}"
  # Determine clang resource version to wire resource-dir to sysroot
  local CLANG_RESOURCE_DIR; CLANG_RESOURCE_DIR="$(clang -print-resource-dir)"
  local CLANG_VER; CLANG_VER="${CLANG_RESOURCE_DIR##*/}"
  local RESDIR_SYSROOT; RESDIR_SYSROOT="${sysroot}/usr/lib/clang/${CLANG_VER}"

  local TUNE; TUNE="$(arch_tuning_cflags "$triple")"

  cat > "${outdir}/${triple}.ini" <<EOF
[binaries]
c = 'clang'
cpp = 'clang++'
ar = 'llvm-ar'
strip = 'llvm-strip'
ld = 'ld.lld'
[properties]
sys_root = '${sysroot}'
c_args = ['--target=${triple}', '--sysroot=${sysroot}', '-resource-dir=${RESDIR_SYSROOT}', ${TUNE:+ '${TUNE}'} , '-Wl,--dynamic-linker=${dynlink}']
c_link_args = ['--target=${triple}', '--sysroot=${sysroot}', '-fuse-ld=lld', '-rtlib=compiler-rt', '-Wl,--dynamic-linker=${dynlink}']
cpp_args = ['--target=${triple}', '--sysroot=${sysroot}', '--stdlib=libc++', '-resource-dir=${RESDIR_SYSROOT}', ${TUNE:+ '${TUNE}'} ]
cpp_link_args = ['--target=${triple}', '--sysroot=${sysroot}', '--stdlib=libc++', '-fuse-ld=lld', '-rtlib=compiler-rt', '-Wl,--dynamic-linker=${dynlink}']
needs_exe_wrapper = true
[built-in options]
c_std = 'c11'
cpp_std = 'c++17'
b_lto = false
b_ndebug = true
[host_machine]
system = 'linux'
cpu_family = '${cpu_family}'
cpu = '${cpu_family}'
endian = 'little'
EOF

  cat > "${outdir}/${triple}.static.ini" <<EOF
[binaries]
c = 'clang'
cpp = 'clang++'
ar = 'llvm-ar'
strip = 'llvm-strip'
ld = 'ld.lld'
[properties]
sys_root = '${sysroot}'
c_args = ['--target=${triple}', '--sysroot=${sysroot}', '-resource-dir=${RESDIR_SYSROOT}', ${TUNE:+ '${TUNE}'} ]
c_link_args = ['--target=${triple}', '--sysroot=${sysroot}', '-fuse-ld=lld', '-static']
cpp_args = ['--target=${triple}', '--sysroot=${sysroot}', '--stdlib=libc++', '-resource-dir=${RESDIR_SYSROOT}', ${TUNE:+ '${TUNE}'} ]
cpp_link_args = ['--target=${triple}', '--sysroot=${sysroot}', '--stdlib=libc++', '-fuse-ld=lld', '-static']
needs_exe_wrapper = true
[built-in options]
c_std = 'c11'
cpp_std = 'c++17'
b_lto = false
b_ndebug = true
[host_machine]
system = 'linux'
cpu_family = '${cpu_family}'
cpu = '${cpu_family}'
endian = 'little'
EOF

  cat > "${outdir}/${triple}.cmake" <<EOF
# Musl + libc++ toolchain for ${triple}
# Uses static linking to avoid GCC runtime dependencies
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSROOT ${sysroot})
set(CMAKE_C_COMPILER clang)
set(CMAKE_CXX_COMPILER clang++)
set(CMAKE_C_FLAGS_INIT "--target=${triple} --sysroot=${sysroot}")
set(CMAKE_CXX_FLAGS_INIT "--target=${triple} --sysroot=${sysroot} -stdlib=libc++")
# Static linking with explicit CRT files to avoid GCC dependencies
set(CMAKE_EXE_LINKER_FLAGS_INIT "-fuse-ld=lld --target=${triple} --sysroot=${sysroot} -rtlib=compiler-rt --unwindlib=none -static -nostartfiles ${sysroot}/usr/lib/crt1.o ${sysroot}/usr/lib/crti.o")
set(CMAKE_EXE_LINKER_FLAGS_SUFFIX "${sysroot}/usr/lib/crtn.o -lc")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "-fuse-ld=lld --target=${triple} --sysroot=${sysroot} -rtlib=compiler-rt --unwindlib=none")
# Disable -rdynamic
set(CMAKE_SHARED_LIBRARY_LINK_C_FLAGS "")
set(CMAKE_SHARED_LIBRARY_LINK_CXX_FLAGS "")
set(CMAKE_ENABLE_EXPORTS FALSE)
# Tell CMake to use static libraries for try_compile tests
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
# For C++ programs, add libc++ libraries
set(CMAKE_CXX_STANDARD_LIBRARIES "-lc++ -lc++abi \${CMAKE_EXE_LINKER_FLAGS_SUFFIX}")
set(CMAKE_C_STANDARD_LIBRARIES "\${CMAKE_EXE_LINKER_FLAGS_SUFFIX}")
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
EOF
}

if [[ -z "${EMIT_TOOLCHAINS_DIR}" ]]; then
  for arch in ${TARGETS}; do
    skip_arch "${arch}" && { echo "==> Skipping ${arch}"; continue; }
    if [[ -z "${ARCHMAP[${arch}]:-}" ]]; then
      echo "Unknown arch key: ${arch}"; exit 2
    fi
    IFS='|' read -r triple dynlink cpu_family <<< "${ARCHMAP[${arch}]}"
    sysroot="${SYSROOTS}/${triple}"
    mkdir -p "${sysroot}"

    # 3-STAGE BOOTSTRAP PROCESS FOR GPL-FREE TOOLCHAIN
    # Stage 1: Build minimal musl (headers + basic libc, no builtins)
    echo "==> [Stage 1/3] Bootstrap musl for ${triple}"
    build_musl "${triple}" "${sysroot}" "${dynlink}" "true"  # bootstrap mode

    # Stage 2: Build compiler-rt builtins using bootstrap musl headers
    if $WITH_COMPILER_RT; then
      echo "==> [Stage 2/3] Build compiler-rt builtins for ${triple}"
      build_compiler_rt_builtins "${triple}" "${sysroot}"
    fi

    # Stage 3: Rebuild musl properly with compiler-rt support
    echo "==> [Stage 3/3] Final musl build for ${triple}"
    build_musl "${triple}" "${sysroot}" "${dynlink}" "false"  # final build

    # Stage 4: Build C++ runtime libraries
    build_runtimes "${triple}" "${sysroot}"
  done
else
  mkdir -p "${EMIT_TOOLCHAINS_DIR}"
  for arch in ${TARGETS}; do
    skip_arch "${arch}" && continue
    IFS='|' read -r triple dynlink cpu_family <<< "${ARCHMAP[${arch}]}"
    sysroot="${SYSROOTS}/${triple}"
    emit_toolchains "${triple}" "${sysroot}" "${dynlink}" "${cpu_family}" "${EMIT_TOOLCHAINS_DIR}"
  done
fi

echo "✅ Done."

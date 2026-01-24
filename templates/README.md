# Cross-Compilation Toolchain Files

This directory contains templates for CMake and Meson cross-compilation toolchain files. These templates are processed by `build-all.sh` to generate architecture-specific toolchain files for all 15 supported architectures.

## Supported Architectures

Toolchain files are generated for:
- x86_64, i686
- aarch64, armv6, armv6hf, armv7, armv7hf
- riscv64
- powerpc, powerpc64, powerpc64le
- mips, mipsel, mips64, mips64el

## Template Variables

Templates use placeholders that are replaced during generation:
- `@ARCH@` - Architecture identifier (e.g., aarch64, armv7)
- `@TARGET_TRIPLE@` - Full target triple (e.g., aarch64-linux-musl)
- `@SYSROOT@` - Path to architecture-specific sysroot
- `@ARCH_FLAGS@` - Architecture-specific compiler flags (CMake only)
- `@CPU_FAMILY@` - CPU family for Meson (e.g., aarch64, x86_64)
- `@ENDIAN@` - Endianness (little or big)

## Usage

### CMake

```bash
# Generate toolchain files (done automatically during Docker build)
docker build -t musl-libcxx-toolchain .

# Use generated toolchain file
docker run --rm -v $(pwd):/work musl-libcxx-toolchain bash -c "
  cd /work
  cmake -DCMAKE_TOOLCHAIN_FILE=/toolchains/aarch64-linux-musl.cmake -B build
  cmake --build build
"
```

### Meson

```bash
# Use generated cross-file
docker run --rm -v $(pwd):/work musl-libcxx-toolchain bash -c "
  cd /work
  meson setup builddir --cross-file /toolchains/aarch64-linux-musl.meson
  meson compile -C builddir
"
```

## Generated Files Location

Toolchain files are generated at:
- `/toolchains/<target-triple>.cmake` - CMake toolchain files
- `/toolchains/<target-triple>.meson` - Meson cross-files

## Notes

- All toolchain files use LLVM/Clang with musl libc and libc++
- Static linking is default (no glibc/libgcc dependencies)
- Compiler-rt is used for runtime builtins
- All generated binaries are GPL-free


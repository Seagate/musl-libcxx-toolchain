# GPL-Free Multi-Architecture Cross-Compilation Toolchain

[![OpenSSF Scorecard](https://api.securityscorecards.dev/projects/github.com/Seagate/musl-libcxx-toolchain/badge)](https://securityscorecards.dev/viewer/?uri=github.com/Seagate/musl-libcxx-toolchain)
[![OpenSSF Best Practices](https://www.bestpractices.coreinfrastructure.org/projects/XXXX/badge)](https://www.bestpractices.coreinfrastructure.org/projects/XXXX)
[![SLSA 3](https://slsa.dev/images/gh-badge-level3.svg)](https://slsa.dev)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](https://opensource.org/licenses/Apache-2.0)

A comprehensive, GPL-free cross-compilation toolchain supporting 15 architectures with C and C++ support.

## 🎯 Features

- **15 Architectures**: x86_64, i686, aarch64, armv6, armv6hf, armv7, armv7hf, riscv64, powerpc, powerpc64, powerpc64le, mips, mipsel, mips64, mips64el
- **GPL-Free Runtime**: No libgcc, libstdc++, or other GPL code in compiled binaries
- **Full C++ Support**: libc++, libc++abi, libunwind (all Apache 2.0)
- **musl libc**: MIT-licensed C library (1.2.5)
- **LLVM/Clang 19**: Modern compiler with excellent optimization

## 🚀 Quick Start

### Build the Docker Image

```bash
cd musl-libcxx-toolchain
docker build -t musl-libcxx-toolchain .
```

### Run the Container

```bash
docker run -it --rm -v $(pwd):/work musl-libcxx-toolchain
```

## 📝 Usage Examples

### Using musl-clang Wrapper (Easiest)

```bash
# C program
musl-clang -target x86_64-unknown-linux-musl -static hello.c -o hello

# C++ program
musl-clang++ -target aarch64-unknown-linux-musl -static hello.cpp -o hello
```

### Using CMake

```bash
cmake -DCMAKE_TOOLCHAIN_FILE=/toolchains/aarch64-unknown-linux-musl.cmake ..
cmake --build .
```

### Using Meson

```bash
# Shared linking (default)
meson setup build --cross-file /toolchains/riscv64-unknown-linux-musl.ini

# Static linking
meson setup build --cross-file /toolchains/riscv64-unknown-linux-musl.static.ini
```

### Manual clang Invocation

```bash
clang --target=armv7-unknown-linux-musleabihf \
      --sysroot=/opt/sysroots/armv7-unknown-linux-musleabihf \
      -fuse-ld=lld \
      -rtlib=compiler-rt \
      -stdlib=libc++ \
      -static \
      hello.cpp -o hello
```

## 🏗️ Architecture Details

### Supported Architectures

| Architecture | Triple | Endianness | Use Cases |
|-------------|--------|------------|-----------|
| x86_64 | x86_64-unknown-linux-musl | Little | Desktop, Server |
| i686 | i686-unknown-linux-musl | Little | Legacy x86, Embedded |
| aarch64 | aarch64-unknown-linux-musl | Little | ARM64 Server, Mobile |
| armv6 | armv6-unknown-linux-musleabi | Little | Raspberry Pi 1, Embedded |
| armv6hf | armv6-unknown-linux-musleabihf | Little | Raspberry Pi 1 (hard float) |
| armv7 | armv7-unknown-linux-musleabi | Little | Older ARM devices |
| armv7hf | armv7-unknown-linux-musleabihf | Little | Raspberry Pi 2/3, most ARM |
| riscv64 | riscv64-unknown-linux-musl | Little | RISC-V boards, VisionFive |
| powerpc | powerpc-unknown-linux-musl | Big | PowerPC 32-bit |
| powerpc64 | powerpc64-unknown-linux-musl | Big | PowerPC 64-bit BE |
| powerpc64le | powerpc64le-unknown-linux-musl | Little | POWER8/9 servers |
| mips64 | mips64-unknown-linux-musl | Big | MIPS64 big-endian |
| mips64el | mips64el-unknown-linux-musl | Little | MIPS64 little-endian |

### Excluded Architectures (Technical Reasons)

- **i486**: Too old for LLVM 19
- **armv5**: Lacks DMB instruction (ARMv6+ required for atomics)
- **s390x**: No compiler-rt builtins in LLVM 19

## 🔧 Component Versions

- **Compiler**: LLVM/Clang 19.1.7
- **Linker**: LLD 19
- **C Library**: musl 1.2.5 (MIT)
- **C++ Library**: libc++ 19.1.0 (Apache 2.0)
- **C++ ABI**: libc++abi 19.1.0 (Apache 2.0)
- **Unwinder**: libunwind 19.1.0 (Apache 2.0)
- **Compiler Runtime**: compiler-rt 19.1.0 (Apache 2.0)

## 🧪 Testing

### Run GPL-Free Validation

```bash
docker run --rm musl-libcxx-toolchain /usr/local/bin/test-gpl-free.sh /opt/sysroots /toolchains
```

### Run Hello World Tests

```bash
docker run --rm musl-libcxx-toolchain /usr/local/bin/test-hello-world.sh
```

## 📦 What's Included

### Sysroots (`/opt/sysroots/`)
Each architecture has a complete sysroot with:
- Headers (libc, libc++, compiler-rt)
- Static libraries (.a)
- Shared libraries (.so)
- C runtime objects (crt1.o, crti.o, crtn.o)

### Toolchain Files (`/toolchains/`)
For each architecture:
- `<triple>.cmake` - CMake toolchain file
- `<triple>.ini` - Meson cross-file (shared linking)
- `<triple>.static.ini` - Meson cross-file (static linking)

## 🛡️ GPL-Free Guarantee

All 10 validation tests pass:
1. ✅ No libgcc libraries
2. ✅ No GCC startfiles
3. ✅ No libstdc++
4. ✅ No problematic __gnu_ symbols (except whitelisted)
5. ✅ No GPL symbols in shared libraries
6. ✅ LLVM runtimes present
7. ✅ libc++ present
8. ✅ musl libc present
9. ✅ No glibc symbols
10. ✅ C runtime objects present

### Whitelisted Symbols (Non-GPL)
- `__gnu_h2f_ieee`, `__gnu_f2h_ieee` - LLVM half-precision float (Apache 2.0)
- `__gnu_unwind_frame`, `__gnu_Unwind_Find_exidx` - ARM EHABI standard (architecture spec)

## 📖 License

This toolchain uses only permissively-licensed components:
- **LLVM/Clang/libc++**: Apache 2.0 with LLVM Exception
- **musl libc**: MIT License
- **Build scripts**: Your choice

No GPL or LGPL code is included in compiled binaries.

## 🔨 Build Process

The toolchain uses a 4-stage bootstrap process to eliminate libgcc:

1. **Stage 1**: Bootstrap musl (headers only, no shared lib)
2. **Stage 2**: Build compiler-rt builtins (freestanding)
3. **Stage 3**: Final musl with compiler-rt (no libgcc)
4. **Stage 4**: C++ runtimes (libunwind, libc++abi, libc++)

## 🤝 Contributing

Issues and improvements welcome! Key areas:
- Additional architecture support
- Build optimizations
- Documentation improvements
- Test coverage

## 📚 Further Reading

- [musl libc](https://musl.libc.org/)
- [LLVM libc++](https://libcxx.llvm.org/)
- [compiler-rt](https://compiler-rt.llvm.org/)
- [ARM EHABI](https://github.com/ARM-software/abi-aa/blob/main/ehabi32/ehabi32.rst)

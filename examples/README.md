# Example Projects

This directory contains example projects demonstrating how to use the musl-libcxx toolchain.

## Examples

### 1. Hello World (C)
Simple C program demonstrating basic compilation.
- **Directory**: `hello-c/`
- **Language**: C
- **Features**: Static linking, minimal binary

### 2. Hello World (C++)
C++ program using STL and modern features.
- **Directory**: `hello-cpp/`
- **Language**: C++17
- **Features**: libc++, static linking, RAII

### 3. CMake Project
Multi-file project with CMake build system.
- **Directory**: `cmake-project/`
- **Build System**: CMake
- **Features**: Cross-compilation, toolchain files

### 4. Meson Project
Multi-file project with Meson build system.
- **Directory**: `meson-project/`
- **Build System**: Meson
- **Features**: Cross-compilation, cross-files

## Quick Start

### Build All Examples

```bash
cd examples
./build-all.sh
```

### Build Specific Example

```bash
cd examples/hello-c
docker run --rm -v $(pwd):/work musl-libcxx-toolchain bash -c \
  "clang --target=x86_64-unknown-linux-musl \
   --sysroot=/opt/sysroots/x86_64-unknown-linux-musl \
   -fuse-ld=lld -rtlib=compiler-rt -static \
   hello.c -o hello-x86_64"
```

## Compiler Flags Explained

- `--target=TRIPLE`: Target architecture triple
- `--sysroot=PATH`: Path to sysroot with headers and libraries
- `-fuse-ld=lld`: Use LLVM linker (lld)
- `-rtlib=compiler-rt`: Use LLVM compiler runtime
- `-static`: Produce statically linked binary
- `-O2`: Optimization level 2
- `-flto`: Link-time optimization (optional)

## Security Flags

For production builds, add:

```bash
-fstack-protector-strong \
-fPIE -pie \
-D_FORTIFY_SOURCE=2 \
-Wl,-z,relro,-z,now
```

## Testing Binaries

```bash
# Check binary format
file hello-x86_64

# Verify static linking (should show "statically linked")
file hello-x86_64 | grep static

# Check for GPL symbols (should be empty)
llvm-nm hello-x86_64 | grep -i gnu || echo "No GPL symbols ✅"

# Run binary (requires QEMU for cross-arch)
./hello-x86_64
```

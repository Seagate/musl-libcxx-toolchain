# CMake toolchain file for @ARCH@ cross-compilation with musl libc and LLVM libc++
# Generated for musl-libcxx-toolchain
# Usage: cmake -DCMAKE_TOOLCHAIN_FILE=/path/to/this/file ..

set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR @ARCH@)

# Specify the cross compilers
set(CMAKE_C_COMPILER clang)
set(CMAKE_CXX_COMPILER clang++)
set(CMAKE_AR llvm-ar)
set(CMAKE_RANLIB llvm-ranlib)
set(CMAKE_STRIP llvm-strip)
set(CMAKE_LINKER ld.lld)

# Target triple and sysroot
set(CROSS_TARGET "@TARGET_TRIPLE@")
set(CMAKE_SYSROOT "@SYSROOT@")

# Compiler flags for cross-compilation
set(CMAKE_C_FLAGS_INIT "--target=${CROSS_TARGET} --sysroot=${CMAKE_SYSROOT} -rtlib=compiler-rt")
set(CMAKE_CXX_FLAGS_INIT "--target=${CROSS_TARGET} --sysroot=${CMAKE_SYSROOT} -rtlib=compiler-rt -stdlib=libc++")

# Linker flags
set(CMAKE_EXE_LINKER_FLAGS_INIT "--target=${CROSS_TARGET} --sysroot=${CMAKE_SYSROOT} -rtlib=compiler-rt -fuse-ld=lld")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "--target=${CROSS_TARGET} --sysroot=${CMAKE_SYSROOT} -rtlib=compiler-rt -fuse-ld=lld")

# Search paths
set(CMAKE_FIND_ROOT_PATH ${CMAKE_SYSROOT})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

# Architecture-specific flags
@ARCH_FLAGS@

// SPDX-License-Identifier: Apache-2.0
#include <stdio.h>
#include <string.h>

int main(int argc, char *argv[]) {
    const char *arch = "unknown";

    #if defined(__x86_64__)
        arch = "x86_64";
    #elif defined(__i386__)
        arch = "i686";
    #elif defined(__aarch64__)
        arch = "aarch64";
    #elif defined(__arm__)
        #if defined(__ARM_ARCH_7A__)
            arch = "armv7";
        #elif defined(__ARM_ARCH_6__)
            arch = "armv6";
        #else
            arch = "arm";
        #endif
    #elif defined(__riscv)
        arch = "riscv64";
    #elif defined(__powerpc64__)
        #if defined(__LITTLE_ENDIAN__)
            arch = "powerpc64le";
        #else
            arch = "powerpc64";
        #endif
    #elif defined(__powerpc__)
        arch = "powerpc";
    #elif defined(__mips__)
        #if defined(__mips64)
            #if defined(__MIPSEL__)
                arch = "mips64el";
            #else
                arch = "mips64";
            #endif
        #else
            #if defined(__MIPSEL__)
                arch = "mipsel";
            #else
                arch = "mips";
            #endif
        #endif
    #endif

    printf("Hello from musl-libcxx toolchain!\n");
    printf("Architecture: %s\n", arch);
    printf("Compiled with: Clang/LLVM + musl libc\n");
    printf("GPL-free: Yes ✅\n");

    if (argc > 1) {
        printf("\nArguments received:\n");
        for (int i = 1; i < argc; i++) {
            printf("  [%d] %s\n", i, argv[i]);
        }
    }

    return 0;
}

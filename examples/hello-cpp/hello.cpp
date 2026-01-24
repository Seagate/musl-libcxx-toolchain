// SPDX-License-Identifier: Apache-2.0
#include <iostream>
#include <vector>
#include <string>
#include <algorithm>
#include <memory>

class Greeting {
private:
    std::string arch_;

    std::string detect_architecture() const {
        #if defined(__x86_64__)
            return "x86_64";
        #elif defined(__i386__)
            return "i686";
        #elif defined(__aarch64__)
            return "aarch64";
        #elif defined(__arm__)
            #if defined(__ARM_ARCH_7A__)
                return "armv7";
            #elif defined(__ARM_ARCH_6__)
                return "armv6";
            #else
                return "arm";
            #endif
        #elif defined(__riscv)
            return "riscv64";
        #elif defined(__powerpc64__)
            #if defined(__LITTLE_ENDIAN__)
                return "powerpc64le";
            #else
                return "powerpc64";
            #endif
        #elif defined(__powerpc__)
            return "powerpc";
        #elif defined(__mips__)
            #if defined(__mips64)
                #if defined(__MIPSEL__)
                    return "mips64el";
                #else
                    return "mips64";
                #endif
            #else
                #if defined(__MIPSEL__)
                    return "mipsel";
                #else
                    return "mips";
                #endif
            #endif
        #else
            return "unknown";
        #endif
    }

public:
    Greeting() : arch_(detect_architecture()) {}

    void print() const {
        std::cout << "Hello from musl-libcxx toolchain!" << std::endl;
        std::cout << "Architecture: " << arch_ << std::endl;
        std::cout << "Compiled with: Clang/LLVM + libc++" << std::endl;
        std::cout << "GPL-free: Yes ✅" << std::endl;
    }

    void print_features() const {
        std::vector<std::string> features = {
            "C++17 Standard Library",
            "RAII and Smart Pointers",
            "STL Containers",
            "Exception Handling",
            "Static Linking"
        };

        std::cout << "\nFeatures demonstrated:" << std::endl;
        for (const auto& feature : features) {
            std::cout << "  ✓ " << feature << std::endl;
        }
    }
};

int main(int argc, char *argv[]) {
    auto greeting = std::make_unique<Greeting>();
    greeting->print();
    greeting->print_features();

    if (argc > 1) {
        std::vector<std::string> args(argv + 1, argv + argc);
        std::cout << "\nArguments received:" << std::endl;

        int i = 1;
        for (const auto& arg : args) {
            std::cout << "  [" << i++ << "] " << arg << std::endl;
        }
    }

    return 0;
}

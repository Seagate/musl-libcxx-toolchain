---
description: 'Custom instructions for GPL-free musl/libC++ multi-architecture toolchain development'
---

# GPL-Free Musl/libC++ Multi-Architecture Toolchain Development

## Project Context

This project provides a completely GPL-free C/C++ toolchain using:
- **musl libc**: MIT-licensed standard C library
- **LLVM libc++**: Apache 2.0/LLVM licensed C++ standard library
- **LLVM/Clang**: Apache 2.0/LLVM licensed compiler toolchain
- **Multi-architecture support**: x86_64, i686, aarch64, armv6, armv6hf, armv7, armv7hf, riscv64, powerpc, powerpc64, powerpc64le, mips, mipsel, mips64, mips64el (15 architectures)

### Critical Requirements

**GPL-Free Guarantee**: This project MUST remain completely free of GPL/LGPL components. Every dependency, tool, and library must use permissive licenses (MIT, Apache, BSD, LLVM, etc.).

**Supported Architectures**:
- x86_64 (x86_64-linux-musl)
- i686 (i686-linux-musl)
- aarch64 (aarch64-linux-musl)
- armv6 (armv6-linux-musleabihf)
- armv6hf (armv6-linux-musleabihf) - hard-float variant
- armv7 (armv7-linux-musleabihf)
- armv7hf (armv7-linux-musleabihf) - hard-float variant
- riscv64 (riscv64-linux-musl)
- powerpc (powerpc-linux-musl)
- powerpc64 (powerpc64-linux-musl)
- powerpc64le (powerpc64le-linux-musl)
- mips (mips-linux-musl)
- mipsel (mipsel-linux-musl)
- mips64 (mips64-linux-musl)
- mips64el (mips64el-linux-musl)

## General Instructions

- Prioritize security, reproducibility, and GPL-free compliance in all code generation
- Use Clang/LLVM-specific features and idioms, avoiding GCC-specific syntax
- Focus on cross-compilation patterns and multi-architecture support
- Ensure all suggestions maintain musl libc compatibility (avoid glibc-specific features)
- Generate code that works consistently across all 15 target architectures

## Domain-Specific Guidelines

This project uses specialized instruction files for different development domains. When working with specific file types, GitHub Copilot will automatically apply the relevant instructions:

- **Shell Scripts** (`.sh` files): `.github/instructions/shell.instructions.md`
- **Makefiles**: `.github/instructions/makefile.instructions.md`
- **Dockerfiles**: `.github/instructions/containerization-docker-best-practices.instructions.md`
- **GitHub Actions Workflows**: `.github/instructions/github-actions-ci-cd-best-practices.instructions.md`
- **Security & OWASP**: `.github/instructions/security-and-owasp.instructions.md`
- **Code Review**: `.github/instructions/code-review-generic.instructions.md`
- **Performance Optimization**: `.github/instructions/performance-optimization.instructions.md`
- **Self-Explanatory Code**: `.github/instructions/self-explanatory-code-commenting.instructions.md`
- **DevOps Principles**: `.github/instructions/devops-core-principles.instructions.md`
- **Markdown Documentation**: `.github/instructions/markdown.instructions.md`

**Important**: When applying these general instructions, always enforce the GPL-free requirements specific to this project (see below).

## GPL-Free Compliance (Project-Specific Override)

**CRITICAL**: When applying the domain-specific instruction files above, always enforce these GPL-free requirements:

### License Verification for All Dependencies

Before adding **any** dependency (including Docker base images, build tools, libraries):
1. Check the `LICENSE` file in the source repository
2. Verify no GPL/LGPL components are pulled transitively
3. Document the license in this project's `LICENSE` file (third-party section)
4. Run `scripts/verify-dependencies.sh` to validate
5. Scan with license detection tools (e.g., `syft`, SPDX)

### Allowed Licenses Only
- MIT
- Apache 2.0
- BSD (2-clause, 3-clause)
- LLVM Exception
- Public Domain
- ISC
- Zlib

### Prohibited Licenses
- GPL (any version)
- LGPL (any version)
- AGPL
- Any copyleft license

### Docker-Specific GPL Avoidance

When following containerization best practices from `.github/instructions/containerization-docker-best-practices.instructions.md`:
- **Base Images**: Use Alpine (MIT) or Debian slim (verify all packages are GPL-free)
- **Build Tools**: Use LLVM/Clang exclusively (never GCC unless specifically noted)
- **System Libraries**: Always prefer musl over glibc
- **Utilities**: Check license of every utility installed via `apk info -L` or `dpkg -L`
- **Multi-Stage Builds**: Critical for this project - separate build deps, sysroot construction, and runtime

### CI/CD GPL Checks

Every GitHub Actions workflow **must** include GPL detection steps:
```yaml
- name: Verify GPL-Free
  run: |
    ./scripts/test-gpl-free.sh
    syft packages dir:. -o json | jq '.artifacts[] | select(.licenses[]? | contains("GPL"))' && exit 1 || echo "✓ GPL-free"
```

### Shell Script GPL Considerations

When following shell scripting best practices from `.github/instructions/shell.instructions.md`:
- Prefer LLVM tools over GNU alternatives where possible
- Use `clang` instead of `gcc` in build scripts
- Avoid GNU-specific utilities (use POSIX-compatible alternatives)

## Architecture-Specific Considerations

### x86_64
- Default architecture for build tools
- Use for building cross-compilers for other architectures
- Standard 64-bit x86 with full LLVM support

### i686
- 32-bit x86 architecture
- Ensure compatibility with i686 instruction set (no newer extensions required)
- Test for 32-bit pointer and integer size issues

### aarch64 (ARM64)
- Ensure compatibility with ARMv8-A instruction set
- Little-endian by default
- Verify NEON optimizations don't break musl compatibility

### armv6 / armv6hf (ARM 32-bit)
- Hard-float ABI (`musleabihf`)
- Compatible with ARMv6 instruction set (e.g., Raspberry Pi 1)
- No Thumb-2 support required
- `armv6hf` explicitly denotes hard-float variant

### armv7 / armv7hf (ARM 32-bit)
- Hard-float ABI (`musleabihf`)
- Ensure compatibility with ARMv7-A instruction set
- Test Thumb-2 code generation
- `armv7hf` explicitly denotes hard-float variant

### riscv64 (RISC-V)
- Verify compiler-rt builtins are available
- Check LLVM support for RISC-V extensions used
- Validate atomic operations work correctly with musl

### powerpc (PowerPC 32-bit Big-Endian)
- Big-endian PowerPC architecture
- Ensure LLVM PowerPC backend support
- Test big-endian compatibility

### powerpc64 (PowerPC 64-bit Big-Endian)
- 64-bit big-endian PowerPC
- Common in older IBM systems
- Verify LLVM has full ppc64 backend support

### powerpc64le (PowerPC 64-bit Little-Endian)
- 64-bit little-endian PowerPC
- Common in modern IBM POWER systems
- Different ABI from big-endian variant

### mips (MIPS 32-bit Big-Endian)
- Big-endian 32-bit MIPS
- Legacy MIPS architecture
- Test endianness carefully

### mipsel (MIPS 32-bit Little-Endian)
- Little-endian MIPS architecture
- Ensure compiler-rt includes MIPS32 builtins
- Validate float ABI compatibility

### mips64 (MIPS 64-bit Big-Endian)
- Big-endian MIPS architecture
- Verify LLVM MIPS64 backend support
- Test endianness handling carefully

### mips64el (MIPS 64-bit Little-Endian)
- Little-endian 64-bit MIPS
- Common in modern MIPS systems
- Verify atomic operations and threading support

## Cross-Compilation Patterns (Project-Specific)

### Standard Cross-Compilation Setup

```bash
# Set target architecture
TARGET_ARCH="aarch64-linux-musl"
SYSROOT="/opt/sysroots/${TARGET_ARCH}"

# Configure compiler
export CC="clang --target=${TARGET_ARCH} --sysroot=${SYSROOT}"
export CXX="clang++ --target=${TARGET_ARCH} --sysroot=${SYSROOT}"
export LDFLAGS="-L${SYSROOT}/lib"
```

### Testing Cross-Compiled Binaries

```bash
# Verify binary architecture
file hello
readelf -h hello | grep Machine

# Check dynamic dependencies
readelf -d hello | grep NEEDED

# Validate no GPL libraries linked
ldd hello 2>/dev/null || echo "Static binary (expected)"
```

### SBOM Generation

```bash
# Generate SBOM with Syft
syft packages dir:. -o spdx-json > sbom.spdx.json

# Scan SBOM for GPL licenses
jq '.packages[] | select(.licenseDeclared | contains("GPL"))' sbom.spdx.json
```

### SBOM Generation

```bash
# Generate SBOM with Syft
syft packages dir:. -o spdx-json > sbom.spdx.json

# Scan SBOM for GPL licenses (must fail if found)
jq '.packages[] | select(.licenseDeclared | contains("GPL"))' sbom.spdx.json
```

## Build and Validation Commands (Project-Specific)

```bash
# Build all architectures
make build-all

# Test specific architecture
make test ARCH=aarch64

# Verify GPL-free
make verify-deps

# Run security scan
make security-scan
```

```bash
# Build all architectures
make build-all

# Test specific architecture
make test ARCH=aarch64

# Verify GPL-free
make verify-deps

# Run security scan
make security-scan
```

### Pre-Commit Checks for This Project

- Run `shellcheck` on all shell scripts
- Validate Dockerfile with `hadolint`
- Check Makefile syntax
- **Verify no GPL/LGPL strings in new dependencies** (critical for this project)

## Testing Guidelines (Project-Specific)

### Required Tests for Architecture Addition

1. Verify compiler-rt builtins build successfully
2. Confirm musl libc compiles and links
3. Validate libC++ builds and passes basic tests
4. Test cross-compilation from x86_64
5. Build simple "hello world" C program
6. Build simple "hello world" C++ program with STL
7. Verify no GPL libraries linked (`ldd` check)
8. Test exception handling works correctly
9. Validate thread support (if applicable)
10. Confirm static linking produces valid binaries

1. Verify compiler-rt builtins build successfully
2. Confirm musl libc compiles and links
3. Validate libC++ builds and passes basic tests
4. Test cross-compilation from x86_64
5. Build simple "hello world" C program
6. Build simple "hello world" C++ program with STL
7. **Verify no GPL libraries linked** (`ldd` check or `readelf -d` for static)
8. Test exception handling works correctly
9. Validate thread support (if applicable)
10. Confirm static linking produces valid binaries

### Continuous Integration Requirements

- All tests must pass on every PR
- **Security scans must show no critical vulnerabilities**
- **GPL-free validation must succeed** (project-critical)
- **SBOM must be generated and stored as artifact**
- Multi-architecture build must complete successfully

## Documentation Standards (Project-Specific)

### Code Comments

- Explain **why**, not **what** (follow `.github/instructions/self-explanatory-code-commenting.instructions.md`)
- **Document architecture-specific workarounds** (musl vs glibc differences)
- **Include references to LLVM/musl documentation when relevant**
- **Note GPL-free alternatives to common tools** (e.g., "Use clang instead of gcc")

### README Updates

- Keep architecture list synchronized with actual support
- Update version numbers when bumping LLVM/musl versions
- Document any breaking changes prominently
- **Emphasize GPL-free status in project description**

## Troubleshooting Common Issues (Project-Specific)

### Architecture Not Building

1. Verify LLVM has backend support for architecture
2. Check compiler-rt includes builtins for target
3. Confirm musl has assembly for architecture
4. Validate target triple is correct

### GPL Detected in Dependencies

1. Identify the GPL component with `grep -r GPL` or license scanning
2. **Find permissive alternative** (critical - do not proceed without one)
3. Update Dockerfile/build scripts
4. Re-run `scripts/verify-dependencies.sh`
5. Document change in commit message with license justification

### Cross-Compilation Failures

1. Check target triple matches sysroot (e.g., `aarch64-linux-musl`)
2. Verify `--sysroot` flag points to correct architecture sysroot
3. Confirm library paths include musl libs, not glibc
4. Test with verbose output (`clang -v`)
5. Check for musl vs glibc header incompatibilities

### musl vs glibc Compatibility Issues

**Common Problems**:
- Missing GNU extensions (e.g., `gnu_get_libc_version()`)
- Different `struct` definitions
- Thread-local storage differences

**Solutions**:
- Use POSIX-standard functions only
- Check musl documentation for alternatives
- Add conditional compilation for musl-specific code

## Contributing Guidelines (Project-Specific)

### Pull Request Requirements

- [ ] All tests pass (GPL-free, cross-compilation, security)
- [ ] **GPL-free validation passes** (run `scripts/test-gpl-free.sh`)
- [ ] Documentation updated (README, architecture list)
- [ ] CHANGELOG entry added
- [ ] **No GPL/LGPL dependencies introduced** (critical)
- [ ] Security scan shows no critical issues
- [ ] SBOM generated and reviewed for licenses
- [ ] Commit messages follow Conventional Commits format

### Architecture Addition Checklist

- [ ] LLVM backend support verified for target architecture
- [ ] musl libc support confirmed (check musl repo for arch support)
- [ ] compiler-rt builtins available for architecture
- [ ] Target triple documented (e.g., `riscv64-linux-musl`)
- [ ] Cross-compilation tested from x86_64
- [ ] All 10 required tests pass (see Testing Guidelines above)
- [ ] Example C/C++ programs compile and run
- [ ] CI matrix updated in `.github/workflows/`
- [ ] Documentation updated in `README.md`

## Performance Considerations (Project-Specific)

### Build Optimization

- Use `ccache` for incremental LLVM builds (multi-hour compile times)
- Leverage Docker BuildKit caching for sysroot layers
- Parallelize architecture builds in CI using matrix strategy
- Cache musl/libc++ sysroots between builds

### Runtime Efficiency for Toolchain

- Prefer static linking for portability (no runtime dependencies)
- Strip debug symbols from release binaries (`strip` or `llvm-strip`)
- Use LTO (Link-Time Optimization) for LLVM/Clang builds
- Profile build times and optimize critical paths

**Note**: For application-level performance optimization, see `.github/instructions/performance-optimization.instructions.md`

## Resources (Project-Specific)

## Resources (Project-Specific)

### Toolchain Documentation

- [LLVM Documentation](https://llvm.org/docs/) - Compiler, tools, cross-compilation
- [musl libc Wiki](https://wiki.musl-libc.org/) - C library reference, architecture support
- [libc++ Documentation](https://libcxx.llvm.org/) - C++ standard library
- [compiler-rt Documentation](https://compiler-rt.llvm.org/) - Runtime libraries

### Security & Supply Chain

- [OpenSSF Best Practices](https://bestpractices.coreinfrastructure.org/) - Security guidelines
- [SLSA Framework](https://slsa.dev/) - Supply chain security levels
- [SPDX Specification](https://spdx.dev/) - Software Bill of Materials format
- [Sigstore Documentation](https://docs.sigstore.dev/) - Keyless signing (Cosign)

### License & Compliance

- [SPDX License List](https://spdx.org/licenses/) - Standard license identifiers
- [Choose a License](https://choosealicense.com/) - License comparison
- [OSI Approved Licenses](https://opensource.org/licenses) - Open source license reference
- **[GPL Compatibility](https://www.gnu.org/licenses/license-list.html)** - What to avoid

### Cross-Compilation & Multi-Architecture

- [LLVM Cross-Compilation](https://clang.llvm.org/docs/CrossCompilation.html)
- [musl Cross-Compilation Guide](https://wiki.musl-libc.org/building.html)
- Target triple format: `<arch>-<vendor>-<os>-<abi>` (e.g., `aarch64-unknown-linux-musl`)

---

**Remember**: When in doubt about licensing, GPL-free compliance takes priority over all other considerations. Use the specialized instruction files for domain-specific guidance, but always apply the GPL-free requirements from this file.

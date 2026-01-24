# Contributing to musl-libcxx-toolchain

Thank you for your interest in contributing! This document provides guidelines for contributing to this project.

## Code of Conduct

This project follows the [Contributor Covenant Code of Conduct](https://www.contributor-covenant.org/version/2/1/code_of_conduct/). By participating, you are expected to uphold this code.

## How to Contribute

### Reporting Bugs

Before creating bug reports, please check existing issues. When creating a bug report, include:

- **Description**: Clear description of the problem
- **Architecture**: Which target architecture(s) are affected
- **Reproduction steps**: Minimal example to reproduce
- **Expected behavior**: What you expected to happen
- **Actual behavior**: What actually happened
- **Environment**: Docker version, host OS, build log excerpts

**Example:**
```markdown
### Bug: armv7hf compilation fails with undefined reference

**Architecture:** armv7-unknown-linux-musleabihf
**LLVM Version:** 19.1.7

**Reproduction:**
```bash
docker run --rm musl-libcxx-toolchain bash -c \
  "clang++ --target=armv7-unknown-linux-musleabihf \
   --sysroot=/opt/sysroots/armv7-unknown-linux-musleabihf \
   -fuse-ld=lld -rtlib=compiler-rt -static \
   -o test test.cpp"
```

**Error:**
```
ld.lld: error: undefined reference to __atomic_fetch_add_4
```

**Expected:** Successful compilation
**Actual:** Linker error
```

### Suggesting Enhancements

Enhancement suggestions are welcome! Include:

- **Use case**: Why this enhancement is useful
- **Proposed solution**: How it could be implemented
- **Alternatives considered**: Other approaches you've thought about
- **Impact**: Which architectures/components would be affected

### Architecture Support Requests

To request a new architecture:

1. **Check LLVM support**: Verify LLVM 19+ supports the architecture
2. **Check musl support**: Verify musl libc supports the architecture
3. **Check compiler-rt**: Verify compiler-rt has builtins for the architecture
4. **Provide rationale**: Explain the use case

**Example:**
```markdown
### Add loongarch64 support

**LLVM Support:** ✅ Yes (since LLVM 14)
**musl Support:** ✅ Yes (since 1.2.4)
**compiler-rt builtins:** ✅ Yes

**Use Case:** Growing Chinese market adoption (Loongson CPUs)
**Endianness:** Little-endian
**Floating point:** Hard float
```

### Pull Requests

#### Before Submitting

1. **Test locally**: Run full build and all tests
2. **Check for GPL contamination**: Run `test-gpl-free.sh`
3. **Verify all architectures**: Run `test-all-archs.sh`
4. **Update documentation**: Update README.md if needed
5. **Follow commit conventions**: See below

#### PR Guidelines

- **One feature per PR**: Keep PRs focused
- **Clear description**: Explain what and why
- **Reference issues**: Link related issues
- **Include tests**: Add or update tests as needed
- **Pass CI**: All GitHub Actions checks must pass

#### Commit Message Format

Follow [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>(<scope>): <description>

[optional body]

[optional footer]
```

**Types:**
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation only
- `style`: Code style changes (formatting)
- `refactor`: Code refactoring
- `test`: Adding or updating tests
- `chore`: Maintenance tasks
- `security`: Security improvements

**Scopes:**
- `arch`: Architecture-specific changes
- `build`: Build system changes
- `toolchain`: Toolchain configuration
- `tests`: Test suite changes
- `ci`: CI/CD changes

**Examples:**
```
feat(arch): add loongarch64 support

- Add loongarch64 triple to ARCHMAP
- Configure compiler-rt for loongarch64
- Add architecture-specific tuning flags
- Update documentation

Closes #42

---

fix(build): resolve armv7 atomic builtin issue

The atomic builtins weren't being linked correctly for ARMv7.
Added explicit --rtlib=compiler-rt to fix undefined references.

Fixes #38

---

docs(readme): add cross-compilation examples

Added examples for CMake and Meson cross-compilation
```

### Development Workflow

1. **Fork the repository**
2. **Create a feature branch**:
   ```bash
   git checkout -b feat/add-loongarch64
   ```
3. **Make changes**:
   - Edit `build-all.sh` for new architectures
   - Update `Dockerfile` targets
   - Add tests if needed
4. **Test locally**:
   ```bash
   cd musl-libcxx-toolchain
   docker build -t musl-libcxx-toolchain .
   docker run --rm musl-libcxx-toolchain test-gpl-free.sh /opt/sysroots /toolchains
   docker run --rm musl-libcxx-toolchain test-all-archs.sh
   ```
5. **Commit with conventional format**:
   ```bash
   git commit -m "feat(arch): add loongarch64 support"
   ```
6. **Push and create PR**:
   ```bash
   git push origin feat/add-loongarch64
   ```

## Code Style

### Shell Scripts

- Use bash for complex scripts
- Use shellcheck for linting
- Follow [Google Shell Style Guide](https://google.github.io/styleguide/shellguide.html)
- Use `set -euo pipefail` for safety
- Add comments for complex logic

**Example:**
```bash
#!/usr/bin/env bash
set -euo pipefail

# Build compiler-rt builtins for a specific architecture
# Args:
#   $1: Target triple (e.g., x86_64-unknown-linux-musl)
#   $2: Build directory
build_compiler_rt_builtins() {
    local triple="$1"
    local build_dir="$2"

    # Normalize architecture name for compiler-rt
    local arch
    case "${triple}" in
        armv[567]-*)
            arch="arm"
            ;;
        *)
            arch="${triple%%-*}"
            ;;
    esac

    cmake -B "${build_dir}" \
        -DCOMPILER_RT_DEFAULT_TARGET_ARCH="${arch}" \
        ...
}
```

### Dockerfile

- Use multi-stage builds
- Pin versions explicitly
- Minimize layer count
- Add labels for metadata
- Clean up in same layer

### Documentation

- Use clear, concise language
- Include examples for complex features
- Keep README.md up to date
- Add inline comments for non-obvious code

## Testing Requirements

All PRs must pass:

1. **GPL-Free Validation** (`test-gpl-free.sh`)
   - No GPL/LGPL libraries in sysroots
   - No contaminated symbols
   - All LLVM runtime components present

2. **Cross-Compilation Tests** (`test-all-archs.sh`)
   - C and C++ compilation for all architectures
   - Static linking verification
   - Binary file presence check

3. **CI/CD Checks** (GitHub Actions)
   - Docker build success
   - Security scanning (Trivy)
   - SBOM generation
   - CodeQL analysis (if applicable)

## Architecture Addition Checklist

When adding a new architecture:

- [ ] Add to `ARCHMAP` in `build-all.sh`
- [ ] Add tuning flags in `arch_tuning_cflags()`
- [ ] Handle special cases in `build_compiler_rt_builtins()` if needed
- [ ] Update `Dockerfile` main targets
- [ ] Update `Dockerfile` emit-toolchains targets
- [ ] Add to README.md architecture table
- [ ] Test full build locally
- [ ] Verify GPL-free compliance
- [ ] Test cross-compilation
- [ ] Update SECURITY.md if security considerations
- [ ] Add to CI test matrix if appropriate

## Review Process

1. **Automated checks**: GitHub Actions must pass
2. **Code review**: At least one maintainer approval required
3. **Security review**: For changes affecting security guarantees
4. **Architecture verification**: For new architectures, manual testing required

## Release Process

Releases follow semantic versioning (SemVer):
- **MAJOR**: Incompatible API/ABI changes
- **MINOR**: New architectures or features
- **PATCH**: Bug fixes

## Questions?

- **General questions**: Open a GitHub Discussion
- **Bug reports**: Open a GitHub Issue
- **Security issues**: See SECURITY.md
- **Feature requests**: Open a GitHub Issue with `enhancement` label

## License

By contributing, you agree that your contributions will be licensed under the same license as the project (see LICENSE file).

## Recognition

Contributors will be acknowledged in release notes and the README.md contributors section.

Thank you for contributing! 🎉

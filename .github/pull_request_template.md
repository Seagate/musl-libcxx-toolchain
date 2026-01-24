## Description
<!-- Provide a clear and concise description of your changes -->

## Type of Change
<!-- Mark the relevant option with an "x" -->

- [ ] Bug fix (non-breaking change which fixes an issue)
- [ ] New feature (non-breaking change which adds functionality)
- [ ] New architecture support
- [ ] Breaking change (fix or feature that would cause existing functionality to not work as expected)
- [ ] Documentation update
- [ ] Build/CI improvement
- [ ] Security fix

## Related Issues
<!-- Link related issues here -->
Fixes #
Closes #
Related to #

## Changes Made
<!-- Describe what you changed and why -->

-
-
-

## Testing
<!-- Describe how you tested your changes -->

### Build Test
- [ ] Full Docker build completes successfully
- [ ] All architectures build without errors

### GPL-Free Validation
- [ ] `test-gpl-free.sh` passes for all sysroots
- [ ] No GPL/LGPL libraries in runtime

### Cross-Compilation Test
- [ ] `test-all-archs.sh` passes
- [ ] All architectures compile test programs
- [ ] Static linking verified

### Additional Tests
<!-- Describe any additional testing performed -->

```bash
# Commands used for testing

```

## Checklist
<!-- Mark completed items with an "x" -->

- [ ] My code follows the project's style guidelines
- [ ] I have performed a self-review of my code
- [ ] I have commented my code, particularly in hard-to-understand areas
- [ ] I have updated the documentation (README, CONTRIBUTING, etc.)
- [ ] My changes generate no new warnings
- [ ] I have added tests that prove my fix is effective or that my feature works
- [ ] New and existing unit tests pass locally with my changes
- [ ] Any dependent changes have been merged and published

## Architecture-Specific (if applicable)
<!-- Fill out if adding a new architecture -->

- [ ] Added to ARCHMAP in build-all.sh
- [ ] Architecture-specific tuning flags configured
- [ ] Toolchain files generated (cmake + meson)
- [ ] README.md architecture table updated
- [ ] CI test matrix updated (if appropriate)

## Security Considerations
<!-- Describe any security implications -->

- [ ] No new dependencies with GPL/LGPL licenses
- [ ] Security scan passed (Trivy, etc.)
- [ ] No known vulnerabilities introduced

## Screenshots (if applicable)
<!-- Add screenshots to help explain your changes -->

## Additional Notes
<!-- Any additional information or context -->

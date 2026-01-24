# Makefile for musl-libcxx-toolchain

IMAGE_NAME := musl-libcxx-toolchain
DOCKERFILE := Dockerfile
CONTEXT := .

.PHONY: help build rebuild run test test-gpl test-compile clean shell security verify-deps examples list-archs list-toolchains version

help:
	@echo "musl-libcxx-toolchain - GPL-free multi-architecture cross-compiler"
	@echo ""
	@echo "Available targets:"
	@echo "  build         - Build the Docker image (uses cache)"
	@echo "  rebuild       - Rebuild from scratch (no cache)"
	@echo "  run           - Run interactive shell in container"
	@echo "  test          - Run all tests"
	@echo "  test-gpl      - Run GPL-free validation tests"
	@echo "  test-compile  - Test compilation for all architectures"
	@echo "  security      - Run security scans (Trivy, dependency check)"
	@echo "  verify-deps   - Verify dependencies and checksums"
	@echo "  examples      - Build example projects"
	@echo "  list-archs    - List all supported architectures"
	@echo "  list-toolchains - List all available toolchain files"
	@echo "  version       - Show compiler version"
	@echo "  clean         - Remove Docker image"
	@echo "  shell         - Alias for 'run'"

build:
	docker build -t $(IMAGE_NAME) -f $(DOCKERFILE) $(CONTEXT)

rebuild:
	docker build --no-cache -t $(IMAGE_NAME) -f $(DOCKERFILE) $(CONTEXT)

run: build
	docker run -it --rm -v $$(pwd):/work $(IMAGE_NAME) /bin/bash

shell: run

test: test-gpl test-compile

test-gpl: build
	docker run --rm $(IMAGE_NAME) /usr/local/bin/test-gpl-free.sh /opt/sysroots /toolchains

test-compile: build
	docker run --rm $(IMAGE_NAME) /usr/local/bin/test-all-archs.sh

security: build
	@echo "Running security scans..."
	docker run --rm -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest image --severity CRITICAL,HIGH $(IMAGE_NAME)

verify-deps:
	@echo "Verifying dependencies..."
	bash scripts/verify-dependencies.sh

examples: build
	@echo "Building example projects..."
	bash examples/build-all.sh

clean:
	docker rmi $(IMAGE_NAME) || true

# Quick reference commands
list-archs: build
	@docker run --rm $(IMAGE_NAME) ls -1 /opt/sysroots/

list-toolchains: build
	@docker run --rm $(IMAGE_NAME) ls -1 /toolchains/

version: build
	@docker run --rm $(IMAGE_NAME) clang --version

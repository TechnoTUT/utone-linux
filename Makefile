.PHONY: help build apps image test qcow2 release builder shell update-ndi submodule clean purge

# Everything runs in the builder container (build/Containerfile), so the host
# only needs podman or docker, make and git.
IMAGE_NAME ?= utone-linux
ENGINE ?= $(shell command -v podman >/dev/null 2>&1 && echo podman || echo docker)
# The builder image is published on GHCR by .github/workflows/builder-image.yml,
# tagged with the hash of build/Containerfile. If that tag cannot be pulled (the
# Containerfile was changed locally, or no network), it is built locally.
BUILDER_TAG := $(shell sha256sum build/Containerfile | cut -c1-12)
BUILDER := ghcr.io/technotut/utone-linux-builder:$(BUILDER_TAG)
BUILDER_STAMP := cache/.builder-$(BUILDER_TAG)
RUN := $(ENGINE) run --rm --privileged -e IMAGE_NAME=$(IMAGE_NAME) -v "$(CURDIR):/src" -w /src $(BUILDER)

IMG := out/$(IMAGE_NAME).img
QCOW2 := out/$(IMAGE_NAME).qcow2

help:
	@echo "Usage:"
	@echo "  make build       - Build the disk image (out/$(IMAGE_NAME).img) and the ISO (out/$(IMAGE_NAME).iso)"
	@echo "  make apps        - Build only the applications (out/apps)"
	@echo "  make test        - Boot the disk image and the ISO in QEMU and check that they reach the login prompt"
	@echo "  make qcow2       - Convert the disk image to qcow2 for virtual machines"
	@echo "  make release     - Put the files of a release in out/release (after make build)"
	@echo "  make shell       - Open a shell in the builder container"
	@echo "  make update-ndi  - Fetch the latest NDI SDK on the next build"
	@echo "  make clean       - Remove the build output (keeps the caches)"
	@echo "  make purge       - Remove the build output and all caches"

build: image

submodule:
	git submodule update --init --recursive

$(BUILDER_STAMP): build/Containerfile
	$(ENGINE) pull $(BUILDER) || $(ENGINE) build -t $(BUILDER) -f build/Containerfile build
	mkdir -p cache && rm -f cache/.builder-* && touch $@

builder: $(BUILDER_STAMP)

apps: submodule builder
	$(RUN) build/build-apps.sh

image: apps
	$(RUN) build/build-image.sh

test: builder
	@test -f '$(IMG)' || { echo "$(IMG) not found: run 'make build' first"; exit 1; }
	$(ENGINE) run --rm --privileged $(if $(wildcard /dev/kvm),--device /dev/kvm) -e IMAGE_NAME=$(IMAGE_NAME) -v "$(CURDIR):/src" -w /src $(BUILDER) build/test-boot.sh

qcow2:
	@test -f '$(IMG)' || { echo "$(IMG) not found: run 'make build' first"; exit 1; }
	$(RUN) qemu-img convert -f raw -O qcow2 -c '$(IMG)' '$(QCOW2)'
	@echo "Created $(QCOW2)"

# The files attached to a release. The disk image is compressed with xz (it is
# larger than the 2 GiB GitHub allows per file); balenaEtcher, Rufus and
# bmaptool write it as it is.
release: qcow2
	$(RUN) sh -euc 'rm -rf out/release && mkdir out/release && \
		xz -T0 -6 -c $(IMG) > out/release/$(IMAGE_NAME).img.xz && \
		cp $(IMG).bmap out/$(IMAGE_NAME).iso $(QCOW2) out/release/ && \
		cd out/release && sha256sum * > SHA256SUMS && cat SHA256SUMS'

shell: builder
	$(ENGINE) run --rm -it --privileged -v "$(CURDIR):/src" -w /src $(BUILDER) bash

update-ndi:
	rm -rf cache/ndi

clean:
	$(ENGINE) run --rm -v "$(CURDIR):/src" -w /src docker.io/library/debian:trixie rm -rf out

purge: clean
	$(ENGINE) run --rm -v "$(CURDIR):/src" -w /src docker.io/library/debian:trixie rm -rf cache

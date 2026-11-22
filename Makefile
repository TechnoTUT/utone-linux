.PHONY: all config build qcow2 clean purge submodule help

IMAGE_NAME ?= utone-linux
DISTRIBUTION ?= trixie
ARCHIVE_AREAS ?= main non-free non-free-firmware contrib
BOOTAPPEND_LIVE ?= boot=live components splash persistence

ISO := work/$(IMAGE_NAME)-amd64.hybrid.iso
QCOW2 := work/$(IMAGE_NAME)-amd64.qcow2

help:
	@echo "Usage:"
	@echo "  make build       - Configure and build the ISO image"
	@echo "  make qcow2       - Convert the built ISO image to a qcow2 disk image for virtual machines (needs qemu-utils)"
	@echo "  make config      - Run lb config"
	@echo "  make clean       - Clean temporary build files"
	@echo "  make purge       - Completely clean build files and caches"
	@echo "  make submodule   - Initialize and update git submodules"

submodule:
	git submodule update --init --recursive

config: submodule
	cd work && lb config \
		--distribution '$(DISTRIBUTION)' \
		--archive-areas '$(ARCHIVE_AREAS)' \
		--bootappend-live '$(BOOTAPPEND_LIVE)' \
		--image-name '$(IMAGE_NAME)'

build: config
	cd work && sudo lb build

# The hybrid ISO is also a bootable disk, so a virtual machine can boot the converted image as it is.
qcow2:
	@test -f '$(ISO)' || { echo "$(ISO) not found: run 'make build' first"; exit 1; }
	qemu-img convert -f raw -O qcow2 -c '$(ISO)' '$(QCOW2)'
	@echo "Created $(QCOW2)"

clean:
	cd work && sudo lb clean
	rm -f '$(QCOW2)'

purge:
	cd work && sudo lb clean --purge

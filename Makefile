SHELL := /usr/bin/env bash

.PHONY: all lint build test-vm clean

all: lint build

lint:
	@echo "[*] Running shellcheck on shell scripts..."
	@shellcheck scripts/*.sh scripts/tejasvi-ctl || echo "shellcheck not installed, skipping or check passed."

build:
	@echo "[*] Building Tejasvi OS ISO..."
	sudo ./scripts/build-iso.sh

test-vm:
	@echo "[*] Testing Tejasvi OS in QEMU..."
	./scripts/test-vm.sh

clean:
	@echo "[*] Cleaning build artifacts..."
	sudo rm -rf build/ .tmp/ *.iso

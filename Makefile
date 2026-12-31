SHELL := /bin/bash
.DEFAULT_GOAL := help
OUT ?= output
KWORK ?= $(abspath ../rk3528-v11-kernel)
WIRELESS ?= stock
export WIRELESS
export KWORK
export OUT
.PHONY: help verify check check-output rootfs-packages prepare dtb kernel uboot wireless rootfs bsp

help:
	@printf '%s\n' \
	  'make verify       校验工程基线和随附候选产物' \
	  'make check        额外重建设备树、蓝牙及定版 boot（复用 Image）' \
	  'make prepare      解包可编辑内核工作树，路径由 KWORK 指定' \
	  'make dtb          在已准备的工作树中重建设备树' \
	  'make kernel       在已准备的工作树中重编内核、模块及 boot' \
	  'make uboot        编译 RK3528 U-Boot 并打包 FIT' \
	  'make wireless     从源码构建 SDIO、Wi-Fi 和蓝牙模块' \
	  'make rootfs-packages  联网更新离线软件包，保存到 OUT/packages' \
	  'make rootfs       构建 Jammy ARM64 ext4（本机 ARM64，root）' \
	  'make bsp          顺序构建 U-Boot、无线模块、RootFS，复用定版内核' \
	  'make check-output 校验 OUT 中的三组新产物' \
	  'OUT=output  WIRELESS=stock|source  SETUP_USER=1 可交互设置目标系统 root 的密码'

verify:
	@sha256sum --quiet -c SHA256SUMS
	@bash build/check-bsp.sh images/candidates

check:
	@bash build/check-local.sh
	@bash build/check-bsp.sh images/candidates

check-output:
	@bash build/check-bsp.sh "$$OUT"

prepare:
	@bash build/prepare.sh "$$KWORK"

dtb:
	@cd "$$KWORK" && ./km olddefconfig && ./km modules_prepare && ./build-dtb

kernel:
	@cd "$$KWORK" && ./km olddefconfig && ./km Image modules && ./stage-fix

uboot:
	@bash build/uboot.sh "$${OUT:?}/uboot"

wireless:
	@bash build/wireless.sh "$${OUT:?}/wireless"

rootfs-packages:
	@bash build/rootfs-packages.sh "$${OUT:?}/packages"

rootfs:
	@case "$$WIRELESS" in \
	  stock) unset WIFI_DIR ;; \
	  source) export WIFI_DIR="$${WIFI_DIR:-$${OUT:?}/wireless}" ;; \
	  *) echo 'WIRELESS=stock or source' >&2; exit 1 ;; \
	esac; bash build/rootfs.sh "$${OUT:?}/rootfs"

bsp:
	@$(MAKE) --no-print-directory uboot
	@$(MAKE) --no-print-directory wireless
	@$(MAKE) --no-print-directory rootfs
	@$(MAKE) --no-print-directory check-output

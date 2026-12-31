# RK3528 U-Boot 构建

[源码目录](u-boot/) 来自 [Rockchip U-Boot 固定提交](https://github.com/rockchip-linux/u-boot/tree/1c535d65b8509f388d09e49fb6961f49fda35a1d)，版本 2017.09。保留原始 [Licenses](u-boot/Licenses/)。本地对主机工具 `bmp2gray16.c` 的版本打印限定了四字符宽度，避免读取未终止的字符串。

## 配置入口

- [rk3528_defconfig](u-boot/configs/rk3528_defconfig) 选择 ARM64、Android 启动和 FIT。
- [rk3528-evb.dts](u-boot/arch/arm/dts/rk3528-evb.dts) 和 [rk3528-u-boot.dtsi](u-boot/arch/arm/dts/rk3528-u-boot.dtsi) 描述引导阶段的硬件。Linux 使用独立的 [V11 DTS](../board/rk3528-v11.dts)。
- [板级代码](u-boot/board/rockchip/evb_rk3528/) 与 [SoC 初始化](u-boot/arch/arm/mach-rockchip/rk3528/) 是移植入口。
- [rkbin](rkbin/) 来自 [Rockchip 固定提交](https://github.com/rockchip-linux/rkbin/tree/3e288fe814e059dd06833495f845cab04ac20a5c)。BL31 v1.21 和 OP-TEE BL32 v1.08 以二进制形式提供，附带 [许可](rkbin/LICENSE) 和 [校验值](rkbin.sha256)。

## 构建与检查

从工程根目录运行。脚本把源码复制到临时目录，使用本次编译得到的 `tools/mkimage` 打包。

```bash
make uboot OUT=output/boot-test JOBS=6
cd output/boot-test/uboot
sha256sum -c SHA256SUMS
dumpimage -l uboot.img
```

`u-boot.bin` 和 `u-boot.dtb` 供调试。`uboot.itb` 包含 U-Boot、三个 BL31 加载段、OP-TEE 和引导设备树。[打包脚本](../build/uboot.sh) 按原机 FIT 的单个 32 位地址单元布局生成镜像。每份 FIT 补齐到 2 MiB 后写入两份，得到 4 MiB 的 `uboot.img`。[校验程序](../build/check-fit.py) 逐项核对加载地址、配置引用、载荷哈希和两份副本。

原机备份的 FIT 配置名为 `rk3528-evb`，版本为 2017.09，构建于 2025-07-15。现有源码和可信固件版本与原机有差异，引导设备树新增了部分 GPIO 和 PHY 节点。原机 U-Boot 的精确源码提交未确认。构建产物未经板端验证，也未提供设备专用签名。保留现有 Loader 和可恢复的分区备份，先确认串口、DDR 初始化、可信固件、启动介质和板级供电匹配。

## 重复构建

本机两次构建得到相同的 `u-boot.bin`、`u-boot.dtb`、配置和六份组件哈希。厂商 [mkimage 的实现](u-boot/tools/fit_image.c) 会把打包进程的映射地址写入 FIT 的 `/memreserve/`。这使两次 `uboot.itb` 和 `uboot.img` 的整体哈希可能不同。用每次生成的校验清单验证文件完整性，跨次比较时核对 `fit.txt` 中的载荷哈希、加载地址和配置。

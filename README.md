# 本工程由chatgpt astra6.3全程制作，如有问题请自行AI解决

## ChuyunPi Zero · RK3528 V11 Linux BSP

本工程面向 RK3528 V11 开发板，提供 U-Boot、Linux 6.1.172、设备树、Wi-Fi 和蓝牙驱动、RootFS 及分区镜像构建工具。

**启动镜像已完成 H.264 硬件编解码、RGA 2D 图像加速和 Mali-450 GPU 驱动适配，并通过实板测试。** 应用使用这些功能时，还需将 [MPP、RGA](prebuilt/media/) 和 [Mali](prebuilt/mali/) 用户态库部署到目标系统。默认构建的基础 RootFS 不含这些库。

**Ubuntu 22.04 ARM64 根文件系统已通过构建验证。** 其他系统可自行适配、编译、测试和烧录。烧录前请核对分区布局并备份原系统。

## 快速构建

在 Ubuntu 22.04 ARM64 主机上以 root 执行以下命令。

```bash
apt-get install build-essential gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  bc bison flex libssl-dev libelf-dev libgnutls28-dev python3 cpio gzip patch \
  device-tree-compiler kmod u-boot-tools e2fsprogs util-linux ubuntu-keyring gpgv curl
make verify
make bsp OUT=output/first SETUP_USER=1
```

`make bsp` 复用[启动镜像](images/boot.61.img)配套的内核模块包，在 `output/first/` 下生成 U-Boot、无线模块和 `rootfs/rootfs.img`。主机名为 `chuyunpizero`，按提示设置 `root` 密码。重新构建时请换用新的输出目录。

## 驱动开发

| 目标 | 命令 |
|---|---|
| [设备树](board/rk3528-v11.dts)与[内核驱动](drivers/README.md) | 首次执行 `make prepare`，再用 `make dtb` 或 `make kernel` |
| [Wi-Fi 和蓝牙](drivers/wireless/README.md) | `make wireless` |
| [U-Boot](bootloader/README.md) | `make uboot` |
| [Ubuntu RootFS](rootfs/README.md) | `make rootfs SETUP_USER=1` |

完整流程见[驱动开发示例](docs/driver-workflow.md)。U-Boot 和源码版无线模块已通过离线检查，仍需上板验证。

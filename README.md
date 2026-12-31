# ChuyunPi Zero · RK3528 V11 Linux BSP

以 RK3528 DEMO4 DDR4 V11 为例，演示从设备树、驱动、内核到 U-Boot、Ubuntu RootFS 和分区镜像的开发流程。目标架构为 ARM64，内核基线为 `6.1.172-rk3528-69 #6`。

**先区分两组产物。** [定版 boot](images/boot.61.img) 和 [模块包](images/modules61.tar.gz) 有原机验收记录。[U-Boot 和源码版无线模块](images/candidates/) 仅经过离线验证。脚本不写入实际分区，工程不提供整盘量产镜像。

## 从哪里开始

| 目标               | 源码与配置                                                                                                                                      | 工程根目录命令                          |
| ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------- |
| 修改板级接线和外设 | [Linux 设备树](board/rk3528-v11.dts)                                                                                                             | `make prepare` 后执行 `make dtb`    |
| 阅读内核驱动       | [驱动索引](drivers/README.md)、[内核配置](kernel/config-6.1.172-rk3528-69)                                                                        | `make prepare` 后执行 `make kernel` |
| 修改 Wi-Fi         | [网卡源码](drivers/wireless/unisocwifi/)、[SDIO 源码](drivers/wireless/unisocwcn/)                                                                | `make wireless`                       |
| 修改蓝牙           | [TTY 和 HCI 源码](drivers/wireless/bt61/)                                                                                                        | `make wireless`                       |
| 修改引导程序       | [U-Boot 源码](bootloader/u-boot/)、[配置](bootloader/u-boot/configs/rk3528_defconfig)、[引导设备树](bootloader/u-boot/arch/arm/dts/rk3528-evb.dts) | `make uboot`                          |
| 定制根文件系统     | [软件包清单](rootfs/packages)、[文件覆盖目录](rootfs/overlay/)                                                                                    | `make rootfs`                         |
| 验证和移植         | [驱动开发示例](docs/driver-workflow.md)                                                                    | `make verify` 或 `make check`       |

## 快速构建

已验证的主机环境为 Ubuntu 22.04 ARM64、GCC 11.4。RootFS 步骤在 ARM64 主机上以 root 运行，使用 chroot 配置 Jammy 软件包。构建前准备以下工具，已安装时可跳过。

```bash
apt-get install build-essential gcc-aarch64-linux-gnu binutils-aarch64-linux-gnu \
  bc bison flex libssl-dev libelf-dev libgnutls28-dev python3 cpio gzip patch \
  device-tree-compiler kmod u-boot-tools e2fsprogs util-linux ubuntu-keyring gpgv curl
```

进入工程根目录后执行以下命令。

```bash
make help
make verify
make bsp OUT=output/first SETUP_USER=1
```

`make bsp` 从源码编译 U-Boot 和无线驱动，独立生成 RootFS，再校验三组产物。它复用 #6 的内核及模块包。默认 RootFS 保留定版无线模块，源码编译结果单独存放。使用 `make bsp OUT=output/dev WIRELESS=source SETUP_USER=1` 可将新无线模块装入根文件系统，并交互设置 `root` 的密码。

**主机名为 `chuyunpizero`，本地登录用户为 `root`，主目录为 `/root`。** 首次构建按提示设置目标系统密码。仓库不含本地密码哈希和已配置密码的 RootFS 镜像。

每个独立构建目标使用新的输出子目录。重复构建请更换 `OUT`，路径不要含空格。`make check-output OUT=output/first` 可再次检查一组输出。

## 编译自己的内核和设备树

```bash
export KWORK="$HOME/rk3528-v11-dev"
make prepare
make dtb
make kernel WIRELESS=source
make rootfs MODULES_DIR="$KWORK/fix" OUT=output/custom SETUP_USER=1
```

1. `make prepare` 只需执行一次。它在工程外新建工作树，自动合并三个源码分卷，按 [SHA-256](kernel/SOURCE.sha256) 校验并解开 [Rockchip 内核](https://github.com/rockchip-linux/kernel/tree/77168c8d5ab82399f65a80e9f807b50ba37cf483)，应用补丁并复制板级 DTS 和无线源码。
2. 准备完成后修改 `$KWORK/linux6/`、`$KWORK/rk3528-v11.dts`、`$KWORK/unisocwifi/` 等实际构建输入。`drivers/linux6/` 仅供索引和对读。内核配置可在工作树中用 `./km menuconfig` 修改。
3. `make dtb` 输出 `$KWORK/v11.dtb` 和反编译文件 `v11.dts`。`make kernel` 输出 `$KWORK/fix/boot.61.img`、`modules61.tar.gz` 和校验清单。
4. 最后一条命令从新生成的模块包构建 RootFS。模块包内已包含上一步选择的无线版本。部署时使用同一次构建的 boot 和模块包，避免混用内核接口。

`make check` 面向未修改的工程基线，核对文件、源码、配置、DTB、蓝牙模块及镜像重打包，复用归档的内核 Image。改动源码后应使用相应的构建目标和 `make check-output` 验证新产物。重新编译整个内核可能改变构建号和哈希。

## 目录和交付边界

| 目录                                                       | 职责                                        |
| ---------------------------------------------------------- | ------------------------------------------- |
| [board](board/)                                             | Linux 板级 DTS、定版 DTB 和反编译结果       |
| [bootloader](bootloader/README.md)                          | Rockchip U-Boot 源码和配套 BL31、BL32 固件  |
| [kernel](kernel/) 与 [patches](patches/)                     | 内核源码包、配置、符号表、板级及无线补丁    |
| [drivers](drivers/README.md) 与 [firmware](firmware/)        | 驱动源码、公共头文件、无线固件与校准        |
| [rootfs](rootfs/README.md)                                  | Ubuntu Base、离线软件包、配置覆盖和构建说明 |
| [build](build/)                                             | 编译、打包和离线检查脚本                    |
| [prebuilt](prebuilt/)                                       | 定版外置模块及图形、多媒体用户态库          |
| [images](images/)                                           | 定版启动镜像、模块包和隔离存放的候选产物    |
| [tests](tests/) 与 [services](services/) | 测试程序、原机服务示例        |
| `output/`                                                | 本地构建输出，不计入基线校验                |

## 镜像如何配套

| 文件                                             | 内容和限制                                                                               |
| ------------------------------------------------ | ---------------------------------------------------------------------------------------- |
| [boot.61.img](images/boot.61.img)                 | 60 MiB Android boot v1。内含 Image、initramfs、Linux DTB 和 Logo。打包脚本复用本板模板。 |
| [modules61.tar.gz](images/modules61.tar.gz)       | #6 内核配置及 285 个模块，构建 RootFS 时安装。                                           |
| [uboot.img](images/candidates/uboot/uboot.img)    | 4 MiB 双副本 FIT。使用 RK3528 EVB 配置，尚未在 V11 验证启动。                            |
| `$OUT/rootfs/rootfs.img` | 1 GiB 稀疏 ext4。含 178 个已安装软件包、内核模块及无线固件。                             |
| [无线模块](images/candidates/wireless/)           | 从源码构建的三个候选模块。精确版本差异见[无线说明](drivers/wireless/README.md)。          |

**上板前请核对分区布局并准备可恢复的备份。** 原机仅有一个 boot 分区，现有 initramfs 会核对根分区编号、起始扇区、分区名和 UUID。本工程未制作新的 DDR Loader、GPT、整盘镜像或自动刷写脚本。换板时先阅读 [U-Boot 说明](bootloader/README.md) 和 [RootFS 说明](rootfs/README.md)。

## 开源与再分发

各组件保留各自的许可条件，参见 [Linux](kernel/COPYING)、[U-Boot](bootloader/u-boot/Licenses/)、[rkbin](bootloader/rkbin/LICENSE) 和 [Mali](prebuilt/mali/END_USER_LICENCE_AGREEMENT.txt)。Ubuntu 软件包版本与来源见 [packages.lock](rootfs/packages.lock)。

定版 Wi-Fi 二进制模块与仓库中的源码未确认一一对应。再分发时需核对对应源码和许可证要求，并分别确认无线固件、校准数据、图形库及启动 Logo 的使用范围。源码版无线驱动、U-Boot 和自建 RootFS 仍需在目标板上验证。

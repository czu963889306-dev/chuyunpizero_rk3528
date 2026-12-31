# 构建 Ubuntu 22.04 ARM64 根文件系统

从工程根目录执行 `make rootfs OUT=output/jammy`。脚本在 ARM64 Linux 主机上以 root 运行，在临时目录中完成软件包配置，不挂载开发板分区。默认使用随工程保存的输入，离线可构建。

## 输入与输出

| 输入 | 用途 |
|---|---|
| [inputs](inputs/) | [Ubuntu Base 22.04.5 ARM64](https://cdimage.ubuntu.com/ubuntu-base/releases/22.04/release/)、官方签名、校验清单和 129 个离线 deb 包的归档 |
| [packages](packages) 和 [sources.list](sources.list) | 请求安装的功能包和 Ubuntu Jammy 软件源 |
| [packages.lock](packages.lock) | 依赖解析后每个 deb 的 SHA-256 和来源 URL，含基础系统依赖 |
| [overlay](overlay/) | 主机名、fstab、无线模块加载顺序和串口登录服务 |
| [modules61.tar.gz](../images/modules61.tar.gz) | 与启动内核配套的模块和配置，可通过 `MODULES_DIR` 指定另一组已验证的构建输出 |
| [firmware](../firmware/) | 无线固件、校准文件、监管数据库和签名 |

输出的 `rootfs.img` 是一个 1 GiB 稀疏 ext4 文件，可用 `du -h` 查看实际占用。`packages.tsv` 记录完整软件包版本，`wireless.sha256` 记录镜像中三份无线模块的哈希，`SHA256SUMS` 用于交付校验。初始镜像含 systemd、udev、kmod、NetworkManager、wpa_supplicant、BlueZ、ALSA 和基础调试工具。原机 ROS、相机服务、图形库和用户数据没有打入基础镜像。

## 主机名和本地登录

主机名为 `chuyunpizero`，由 [hostname](overlay/etc/hostname) 和 [hosts](overlay/etc/hosts) 共同配置。串口或 HDMI 控制台使用系统自带的 `root` 账号登录，主目录为 `/root`，Shell 为 `/bin/bash`。构建过程不创建同名普通用户，也不启用 SSH 服务。

首次构建时按提示设置目标系统的 root 密码。需要无人值守构建时，可在本机通过 `(umask 077 && openssl passwd -6 > rootfs/local-root.hash)` 保存开发用密码哈希。此文件由 Git 忽略。`SETUP_USER=1` 始终使用交互设置。请勿提交密码哈希或带本地凭据的镜像。

## 添加软件和配置

1. 将自定义配置放入 `rootfs/overlay/`，按目标系统的目录结构组织。脚本在安装软件包前复制覆盖文件。使用软件支持的独立配置目录可以避免与包内文件冲突。
2. 编辑 `rootfs/packages`，以空白分隔 Ubuntu 软件包名。需要额外软件源时同步修改 `sources.list`，保持签名验证。
3. 使用以下命令生成新的离线包和镜像。仅第一条命令需要联网。刷新脚本通过独立的 APT 索引解析 ARM64 依赖，复用校验相符的缓存，保留工程原始输入。

```bash
make rootfs-packages OUT=output/custom
make rootfs OUT=output/custom DEBS_DIR=output/custom/packages SETUP_USER=1
bash build/check-rootfs.sh output/custom/rootfs/rootfs.img
```

使用 `WIRELESS=source` 时，默认从同一 `OUT/wireless/` 取三份模块，也可指定 `WIFI_DIR`。未指定时保留所选内核模块包中的无线驱动。仅加载可信的软件包和模块，尤其是使用自定义目录时。

## 与启动镜像配套

原机 initramfs 对常用布局检查第 10 分区、起始扇区 `208896`、GPT 分区名 `rootfs` 和文件系统 UUID `12450000-3528-4220-8000-000000002204`。脚本还保留历史迁移布局的识别逻辑。默认构建写入与定版 boot 匹配的 UUID 和 fstab。复制镜像到其他介质时，避免在同一设备上同时连接多个具有该 UUID 的文件系统。

[检查脚本](../build/check-rootfs.sh) 运行只读文件系统检查，核对 init、模块、固件和启动模板中的 UUID。它无法确认实际分区布局。更换启动介质或切换到其他板卡时，要同步调整 initramfs 的根分区选择逻辑、分区表和 fstab。仅修改 UUID 无法适配任意分区布局。

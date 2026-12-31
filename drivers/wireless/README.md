# RK3528 V11 无线驱动

Wi-Fi 和蓝牙通过 SDIO1 共用无线芯片。先读[板级 DTS](../../board/rk3528-v11.dts) 里的 `uwe-bsp`、`sprd-wlan` 和 `sprd-mtty`。内核设备树把 SDIO1 别名设为 `mmc0`，最高频率为 50 MHz。

| 功能 | 代码入口 | 匹配字符串 | 产物 |
|---|---|---|---|
| 上电、复位、固件 | [wcn_boot.c](unisocwcn/platform/wcn_boot.c) | `unisoc,uwe_bsp` | `uwe5622_bsp_sdio.ko` |
| SDIO 主机选择和数据通道 | [sdiohal_main.c](unisocwcn/sdio/sdiohal_main.c) | 读取 `sdhci-name` | 同上 |
| Wi-Fi 网卡注册 | [wl_core.c](unisocwifi/wl_core.c)、[cfg80211.c](unisocwifi/cfg80211.c) | `sprd,unisoc-wifi` | `sprdwl_ng.ko` |
| 校准文件选择 | [rf_marlin3.c](unisocwifi/rf_marlin3.c) | 按芯片和天线数量选择 | 同上 |
| 蓝牙 | [tty.c](bt61/tty.c)、[hci.c](bt61/hci.c) | `sprd,mtty` | `sprdbt_tty.ko` |

## 构建两种版本

1. [定版模块](../../prebuilt/modules/) 随 [#6 模块包](../../images/modules61.tar.gz) 保存。默认 RootFS 直接装入这组模块。完整重编内核时，`WIRELESS=stock` 沿用两份 Wi-Fi 模块并重新编译蓝牙。
2. 从工程根目录执行 `make wireless`，得到 `output/wireless/` 下三份新模块。先编译传输层，再用它导出的 `Module.symvers` 编译 Wi-Fi 和蓝牙。脚本检查模块名、版本、依赖及未解析符号。源码版尚待上板，三份模块应成组测试。

```bash
make wireless OUT=output/dev
make rootfs OUT=output/dev WIRELESS=source SETUP_USER=1
```

独立构建针对 #6 配置和归档的内核符号表。自行改过内核接口或配置时，请在新内核工作树中使用 `make kernel WIRELESS=source`，并将生成的 `fix/` 作为 RootFS 的 `MODULES_DIR`。不要把独立构建的 #6 模块覆盖到其他内核上。

## 适配范围

- 源码基于 Unisoc SDIO 驱动，适配代码取自 zte-cloud-computer 维护的公开仓库，提交 `cd4515503b0fe69cd834bcd3795d7d58e7d131bb`。保留[适配许可](LICENSE.MIT)和各文件版权声明。内核模块遵循各自的许可证。
- 上游使用 `CONFIG_RK_WIFI_DEVICE_UWE5621DS` 和 `CONFIG_WLAN_UWE5621DS` 选择 Rockchip SDIO、设备树解析和网卡模块。[构建脚本](../../build/build-wireless) 指定本板的模块名称和固件目录。模块名相同无法证明源码版本相同。
- [wifi61.patch](../../patches/wifi61.patch) 随 `make prepare` 应用到工作树，用结构体大小替代三处变长数组。[hci61.patch](../../patches/hci61.patch) 已应用到 `bt61/`，可用 [reference/tty-sdio](reference/tty-sdio/) 复核。[marlin61.patch](../../patches/marlin61.patch) 修改内核蓝牙逻辑。
- 定版 Wi-Fi 模块的精确源码版本仍未找到。实测新网卡模块提供 `rx_gro`，原版提供 `disable_powersave`。两版 TCP ACK 参数类型也有差异。替换前核对现有 modprobe 配置。
- [固件目录](../../firmware/uwe5622/) 包含 `wcnmodem.bin`、板级校准文件和指向该文件的 `wifi_56630001_3ant.ini` 相对链接。跨板移植应按实物核对芯片型号、供电 GPIO、SDIO 中断和天线配置。

## 板端验收

```bash
uname -r
modinfo -p sprdwl_ng
ls -l /lib/firmware/uwe5622/
lsmod | grep -E 'uwe5622|sprdwl|sprdbt'
dmesg | grep -Ei 'mmc0|sdio|uwe|sprd|firmware|bluetooth'
iw dev
nmcli device status
bluetoothctl list
```

先核实 SDIO 枚举和固件加载，再测试联网、断线重连、蓝牙扫描和两者并发。记录冷启动、重启和实际吞吐。远程调试时保留独立串口或有线连接，避免更换无线模块后失联。

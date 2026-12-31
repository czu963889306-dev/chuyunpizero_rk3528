# RK3528 V11 驱动源码索引

从 [V11 板级设备树](../board/rk3528-v11.dts) 和 [最终内核配置](../kernel/config-6.1.172-rk3528-69) 入手。设备树说明本板接线和启用的外设，配置决定驱动编入内核还是作为模块加载。目录中也保留了同系列代码，不能据文件名判断硬件是否存在。

## 内核驱动

[linux6](linux6/) 保留 Rockchip 内核中的相对路径。共 943 个文件，已与固定版本应用补丁后的源码逐一比对。编译时使用由 `make prepare` 解出的工作树，修改这里的浏览副本不会影响构建。

| 部件 | 源码入口 | 调试线索 |
|---|---|---|
| Mali-450 GPU | [Utgard](linux6/drivers/gpu/arm/mali400/) · [中断处理](linux6/drivers/gpu/arm/mali400/mali/linux/mali_osk_mali.c) | 查看 /dev/mali 和 Mali_GP、Mali_PP 中断 |
| RGA | [多核驱动](linux6/drivers/video/rockchip/rga3/rga_drv.c) · [RGA2 寄存器](linux6/drivers/video/rockchip/rga3/rga2_reg_info.c) | 本板用 RGA2，CONFIG_ROCKCHIP_MULTI_RGA 的实现位于 rga3 目录 |
| MPP | [任务调度](linux6/drivers/video/rockchip/mpp/mpp_service.c) · [视频解码](linux6/drivers/video/rockchip/mpp/mpp_rkvdec2.c) · [视频编码](linux6/drivers/video/rockchip/mpp/mpp_rkvenc2.c) · [JPEG 解码](linux6/drivers/video/rockchip/mpp/mpp_jpgdec.c) | /dev/mpp_service，查看 jpegd、rkvenc 和 rkvdec 中断 |
| HDMI 和原生终端 | [VOP2](linux6/drivers/gpu/drm/rockchip/rockchip_drm_vop2.c) · [HDMI](linux6/drivers/gpu/drm/bridge/synopsys/) · [fbcon](linux6/drivers/video/fbdev/core/fbcon.c) · [VT](linux6/drivers/tty/vt/vt.c) | tty0 指向活动终端，tty1 显示登录提示 |
| eMMC 和 SDIO | [核心](linux6/drivers/mmc/core/) · [控制器](linux6/drivers/mmc/host/) · [时钟](linux6/drivers/clk/rockchip/clk-rk3528.c) | 分开检查 eMMC 的 HS400 和 Wi-Fi 的 SDIO1 |
| USB | [DWC3](linux6/drivers/usb/dwc3/) · [集线器](linux6/drivers/usb/core/hub.c) · [PHY](linux6/drivers/phy/rockchip/) · [UVC](linux6/drivers/media/usb/uvc/) · [串口](linux6/drivers/usb/serial/) | 先检查 USB 枚举，再确认 video 和 ttyUSB 设备节点 |
| 音频 | [RK3528](linux6/sound/soc/codecs/rk3528_codec.c) · [ES7202](linux6/sound/soc/codecs/es7202.c) · [ASoC](linux6/sound/soc/rockchip/) | 对照设备树中的音频路由 |
| 有线网络 | [stmmac](linux6/drivers/net/ethernet/stmicro/stmmac/) · [PHY](linux6/drivers/net/phy/) | 已收集源码，实物链路待验证 |
| 自动挂载 | [autofs](linux6/fs/autofs/) | CONFIG_AUTOFS_FS=m，模块名为 autofs4 |

## Wi-Fi 与蓝牙

- [Wi-Fi 网卡驱动](wireless/unisocwifi/) 实现 cfg80211 接口、扫描、关联、收发和射频校准。
- [无线通信子系统](wireless/unisocwcn/) 处理 SDIO 传输、上电、固件和中断。蓝牙与 Wi-Fi 共用这部分。
- [蓝牙驱动](wireless/bt61/) 通过 TTY 和 HCI 接入内核。公共头文件位于 [unisocwcn/include](wireless/unisocwcn/include/)。
- 运行 `make wireless` 编译三份模块。硬件配置、源码出处和模块差异见[无线驱动说明](wireless/README.md)。

## 用户态接口与测试

[Rockchip librga](https://github.com/airockchip/librga/tree/2b32edcb97b601b25683e2941d888c8515da6d55) 的 [头文件](librga/include/) 和 [MPP 接口头文件](../tests/camera/inc/) 可用于编译测试程序。prebuilt/media 内的 librga.so 和 librockchip_mpp.so.1 取自本板。prebuilt/mali 使用 [Utgard r7p0 GBM 库](https://github.com/ayufan-rock64/libmali/blob/rockchip/lib/aarch64-linux-gnu/libmali-utgard-450-r7p0-gbm.so)。这些用户态库以二进制形式保留。

| 测试源码 | 检查内容 |
|---|---|
| [gpu.c](../tests/gpu.c) | EGL/GLES2 渲染和像素回读 |
| [rga.c](../tests/rga.c) | RGBA 拷贝与缩放结果核对 |
| [test-camera.cpp](../tests/test-camera.cpp) · [codec.hpp](../tests/camera/codec.hpp) | 使用测试图检查 JPEG 解码与 H.264 编码，实际摄像头还要单独验证 |
| [verify-prompt.py](../tests/verify-prompt.py) · [test-vt.py](../tests/test-vt.py) | HDMI 字形回读和 VT 切换。切换会影响屏幕显示 |

在本机 ARM64 环境安装 EGL 和 GLES2 开发头文件后，从工程根目录执行 `bash build/build-tests.sh /tmp/rk3528-tests`，目标目录应尚不存在。脚本只编译三个测试程序，不会操作设备。运行时需要相应硬件和动态库。

归档保留内核 COPYING 和 LICENSES、[无线适配许可](wireless/LICENSE.MIT)、librga 的 COPYING 及各源文件许可声明。固件、二进制库和原机镜像按其各自的授权使用。

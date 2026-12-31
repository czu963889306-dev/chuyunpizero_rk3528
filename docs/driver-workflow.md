# 从一个外设走完驱动开发流程

## 示例一　ES7202 音频采集

1. **确认硬件。** 在原理图上核对供电、I²C 地址和 PDM 引脚。打开 [Linux DTS](../board/rk3528-v11.dts)，找到 `&i2c2` 下的 `es7202@30`。I²C 负责寄存器控制，PDM 负责音频数据。继续查看 `&pdm` 和 `es7202-sound`。
2. **匹配驱动。** 在 [es7202.c](../drivers/linux6/sound/soc/codecs/es7202.c) 搜索 `ES7202_PDM_ADC_1`、`es7202_i2c_driver` 和 `es7202_i2c_probe`。检查 I²C 设备匹配、供电申请、组件注册和错误回退。
3. **核对内核配置。** [基线配置](../kernel/config-6.1.172-rk3528-69) 启用 `CONFIG_I2C_RK3X=y`、`CONFIG_SND_SOC_ES7202=y` 和 `CONFIG_SND_SIMPLE_CARD=y`。ES7202 已编入内核，在 `lsmod` 中看不到独立模块是正常的。
4. **编辑和编译。** 在工程根目录按下列示例准备工作树。需要调整的文件是工作树中的 `rk3528-v11.dts` 和 `linux6/sound/soc/codecs/es7202.c`。若新建驱动，同步添加相应子系统的 Kconfig、Makefile 和设备树绑定。
5. **在板上验证。** 使用匹配的启动镜像和模块，在串口查看 probe 日志。用 `arecord -l` 确认录音设备，再按实际声卡和支持的格式测试采集。历史记录中的采集通过只代表当时可以读取音频数据。

```bash
export KWORK="$HOME/rk3528-audio-dev"
make prepare
make dtb
fdtget "$KWORK/v11.dtb" /i2c@ffa60000/es7202@30 compatible
fdtget -tx "$KWORK/v11.dtb" /i2c@ffa60000/es7202@30 reg
make kernel
(cd "$KWORK/fix" && sha256sum -c candidate.sha256)
```

此例的匹配值应为 `ES7202_PDM_ADC_1`，地址为十六进制 `30`。准备工作树后再改工程里的原始 DTS 时，需要把修改同步到工作树。确认有效的改动应保存为板级源码或补丁，再从全新工作树验证。

## 示例二　独立开发无线模块

[无线驱动说明](../drivers/wireless/README.md) 展示了外置模块对导出符号的依赖。修改 `drivers/wireless/` 对应源码后，用新的输出目录执行 `make wireless OUT=output/radio-test`。核对 `modinfo` 的版本、依赖和参数，在保留恢复通道的环境中再测试硬件。

## 迁移到另一块板

- 为新板建立独立的 Linux DTS、内核配置、U-Boot 配置和固件目录。核对 GPIO 极性、pinmux、时钟、复位、供电和总线地址。
- 先验证串口输出和引导介质，再切换内核与根文件系统。明确每个阶段实际加载的设备树。
- 将分区和镜像规则集中检查。原有 `pack-fix.py`、`check-fit.py` 和 `check-rootfs.sh` 对 V11 有明确假设，移植时逐项替换并加入对应检查。
- 分别保存构建配置、源码提交、镜像哈希、板端日志和可恢复的定版产物。每次只变更一个待验证的部分，记录启动、功能、压力和重启结果。

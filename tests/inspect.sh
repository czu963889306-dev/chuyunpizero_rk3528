#!/bin/bash
set -u
cd /root/rkfix-v11
echo '--- Boot and units ---'
uname -a
id=$(tr -d '-' </proc/sys/kernel/random/boot_id)
echo "$id"
date -Is; cat /proc/uptime
systemctl is-system-running
systemd-analyze time; systemd-analyze critical-chain multi-user.target |head -14
systemctl --failed --no-pager
systemctl show micro-ros-agent.service chuyun-arm-bridge.service paths.target leap-camera-domain.path leap-camera-ros.service ustreamer-camera.service -p Id -p SubState -p NRestarts -p BindsTo
journalctl -b "$id" --no-pager -o short-monotonic |grep -Ei 'ordering cycle|ttyUSB0|micro-ros-agent|Startup finished in .*kernel|Started OpenBSD|job .*deleted|/dev/ttyUSB|audio-routing|autofs4|failed to (add .*devfreq|init opp|load regulatory)|Failed to start ' |tail -20
echo '--- Storage and network ---'
cat /sys/kernel/debug/mmc1/ios|grep -E 'clock|timing'
cat /sys/kernel/debug/mmc1/err_stats
grep . /sys/fs/ext4/mmcblk1p10/{errors_count,warning_count}
findmnt -no SOURCE,OPTIONS /
grep autofs /proc/filesystems
lsmod|grep -E 'sprd|uwe|autofs4'
ip -br -4 address show wlan0
grep . /sys/class/net/wlan0/statistics/{rx_errors,tx_errors}
iw reg get|head -2
hciconfig hci0 |grep -E 'UP RUNNING|errors'
echo '--- Media ---'
lsusb; cat /proc/asound/cards
cat /proc/fb /sys/class/tty/tty0/active /sys/class/drm/card0-HDMI-A-1/status
head -6 /sys/kernel/debug/dri/0/summary
grep -E 'Mali_PP|jpegd|rkvenc|rkvdec|rga2' /proc/interrupts
cat '/sys/kernel/debug/asoc/rk3528-acodec/dapm/Line Out Jack'
echo '--- Boot diagnostics ---'
dmesg |grep -Ei 'fb0:|rk3528:|Mali device driver loaded|rga.*probe successfully|mmc1: Got|mmc1: new|mmcblk1p10|wlan0: link|call trace:|Oops:|BUG:|kernel panic|I/O error|corrupt|fail.*regulatory|regulatory.db|invalid.*signature|rkvdec.*probing finish|rkvenc.*probing finish|error -ENXIO: IRQ .*PP|sdhci: Cmd:|timeout waiting|warning: CPU|iommu.*fault.*addr'|tail -40

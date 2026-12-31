#!/bin/bash
set -eu
cd /root/rk61-v11/tests
ulimit -c 0
t=$(mktemp -d /root/rk61-v11/check.XXXXXXXX)
trap 'rm -f "$t"/{pattern.hevc,enc.log,dec.log,mpp.log,block,block2,bt.log,gpu.log}; rmdir "$t"' EXIT
echo "$(uname -r) follow-up tests"
cat /sys/class/thermal/thermal_zone0/temp
grep -E 'rkvdec|rkvenc|rga2|Mali_GP$|Mali_PP_Broadcast' /proc/interrupts
ffmpeg -nostdin -v error -f lavfi -i testsrc2=size=640x360:rate=24 -frames:v 24 -an -c:v libx265 -preset ultrafast -x265-params 'pools=2:frame-threads=1:log-level=error' -f hevc "$t/pattern.hevc" 2>"$t/enc.log"
timeout 20 mpi_dec_test -i "$t/pattern.hevc" -t 16777220 -n 24 -o /dev/null >"$t/dec.log" 2>&1 || { tail -8 "$t/dec.log"; exit 2; }
tail -3 "$t/dec.log"
grep -q 'decode 24 frames' "$t/dec.log"
timeout 25 mpi_dec_test -i pattern.h264 -t 7 -n 340 -o /dev/null >"$t/mpp.log" 2>&1
tail -3 "$t/mpp.log"
grep -q 'decode 340 frames' "$t/mpp.log"
for i in $(seq 1 15); do timeout 8 ./rga >/dev/null; timeout 8 rk3528-mali >"$t/gpu.log"; done
echo '15/15 repeated RGA and GPU checks passed'
cat "$t/gpu.log"
grep -E 'rkvdec|rkvenc|rga2|Mali_GP$|Mali_PP_Broadcast' /proc/interrupts
cat /sys/class/thermal/thermal_zone0/temp
dd if=/dev/urandom of="$t/block" bs=1M count=16 conv=fsync status=none
dd if="$t/block" of="$t/block2" bs=1M iflag=direct status=none
cmp "$t/block" "$t/block2"
echo 'eMMC 16 MiB direct readback OK'
cat /sys/class/net/wlan0/statistics/{rx_errors,tx_errors}

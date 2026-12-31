#!/bin/bash
set -uo pipefail
cd "$(dirname "$0")"
ulimit -c 0
uname -r
irqs(){ grep -E 'Mali_GP$|Mali_PP_Broadcast$|Mali_PP[01]$|rga2|rkvenc|rkvdec' /proc/interrupts; }
irqs
timeout 15 ./rga; echo rga_rc=$?
timeout 10 env LD_LIBRARY_PATH="$PWD/mali" ./gpu /dev/dri/card0; echo gpu_rc=$?
timeout 20 mpi_enc_test -w 640 -h 480 -t 7 -n 12 -o test.h264 >enc.log 2>&1; echo enc_rc=$?
tail -5 enc.log
timeout 20 mpi_dec_test -i test.h264 -t 7 -n 12 -o decoded.yuv > dec.log 2>&1; echo dec_rc=$?
tail -6 dec.log
wc -c test.h264 decoded.yuv
irqs

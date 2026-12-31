#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
ulimit -c 0
g++ -std=c++17 -O2 -I/root/leap_camera -I/root/leap_camera/inc test-camera.cpp /usr/local/lib/librockchip_mpp.so.1 -o test-camera
ffmpeg -loglevel error -f lavfi -i testsrc2=size=1280x720:rate=1 -frames:v 1 -pix_fmt yuvj420p -q:v 3 -y pattern.jpg
grep -E 'jpegd|rkvenc' /proc/interrupts
timeout 20 ./test-camera
grep -E 'jpegd|rkvenc' /proc/interrupts
ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=codec_name,width,height,nb_read_frames pattern.h264
ffmpeg -loglevel error -xerror -r 17 -i pattern.h264 -vsync 0 -f rawvideo -pix_fmt yuv420p -y /dev/null

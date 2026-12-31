#!/bin/bash
# Usage: check-rootfs.sh <rootfs.img>. No mount or device access.
set -euo pipefail
export LC_ALL=C
img=$(realpath "${1:?supply a rootfs image}")
[[ -f "$img" ]] || exit 1
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
release=6.1.172-rk3528-69
uuid=$(blkid -p -s UUID -o value "$img")
[[ $uuid == 12450000-3528-4220-8000-000000002204 ]]
e2fsck -fn "$img"
debugfs -R 'cat /etc/fstab' "$img" 2>/dev/null | grep -F "UUID=$uuid / ext4 "
debugfs -R 'stat /usr/sbin/init' "$img" 2>/dev/null | grep -F '/lib/systemd/systemd'
hostname=$(cat "$root/rootfs/overlay/etc/hostname")
[[ $(debugfs -R 'cat /etc/hostname' "$img" 2>/dev/null) == "$hostname" ]]
debugfs -R 'cat /etc/hosts' "$img" 2>/dev/null | awk -v host="$hostname" '
    $1 == "127.0.1.1" && $2 == host { found = 1 }
    END { exit !found }
'
debugfs -R 'cat /etc/passwd' "$img" 2>/dev/null | awk -F: -v host="$hostname" '
    $1 == "root" && $3 == 0 && $6 == "/root" && $7 == "/bin/bash" { found = 1 }
    $1 == host { unexpected = 1 }
    END { if (!found || unexpected) { print "Unexpected RootFS login account" > "/dev/stderr"; exit 1 } }
'
debugfs -R 'cat /etc/shadow' "$img" 2>/dev/null | awk -F: '
    $1 == "root" && $2 ~ /^\$/ { enabled = 1 }
    END { if (!enabled) { print "Missing or locked root password" > "/dev/stderr"; exit 1 } }
'
for file in /usr/lib/systemd/systemd /usr/sbin/NetworkManager /usr/bin/nmcli \
    /etc/modules-load.d/rk3528.conf /usr/lib/firmware/{regulatory.db,regulatory.db.p7s,uwe5622/{wcnmodem.bin,wifi_board_config.ini}} \
    /usr/lib/modules/$release/{modules.dep,extra/{uwe5622_bsp_sdio,sprdwl_ng,sprdbt_tty}.ko}; do
    debugfs -R "stat $file" "$img" 2>/dev/null | grep 'Type: regular' >/dev/null || {
        echo "Missing or invalid: $file" >&2; exit 1;
    }
done
debugfs -R 'stat /usr/lib/firmware/uwe5622/wifi_56630001_3ant.ini' "$img" 2>/dev/null | grep -F wifi_board_config.ini
# Compare the UUID against the initramfs gate of the actual V11 boot template.
python3 -B - "$root" <<'PY' | cpio -i --quiet --to-stdout 'init' './init' | grep -F "${uuid//-/}"
from pathlib import Path
import gzip, runpy, sys
root = Path(sys.argv[1])
p = runpy.run_path(str(root / "build/pack-fix.py"))
ramdisk = p["parse_boot"]((root / "images/boot.61.img").read_bytes())[1]
sys.stdout.buffer.write(gzip.decompress(ramdisk))
PY
echo "RootFS OK: $img"

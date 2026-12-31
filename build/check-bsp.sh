#!/bin/bash
# Read-only checks for standalone artifacts. No boards or loop devices.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
out=$(realpath -e -- "${1:?provide an output directory}")
for target in uboot wireless; do
    (cd "$out/$target" && sha256sum -c SHA256SUMS)
done
(cd "$out/uboot" && python3 "$root/build/check-fit.py")
for ko in uwe5622_bsp_sdio sprdwl_ng sprdbt_tty; do
    f=$out/wireless/$ko.ko
    [[ $(modinfo -F name "$f") == "$ko" ]]
    [[ $(modinfo -F vermagic "$f") == '6.1.172-rk3528-69 '* ]]
    if [[ "$ko" != uwe5622_bsp_sdio ]]; then
        [[ $(modinfo -F depends "$f") == uwe5622_bsp_sdio ]]
    fi
done
if [[ "$out" == "$root/images/candidates" ]]; then
    echo "Bundled U-Boot and wireless checks passed."
    exit 0
fi
(cd "$out/rootfs" && sha256sum -c SHA256SUMS)
bash "$root/build/check-rootfs.sh" "$out/rootfs/rootfs.img"
# Check bytes inside ext4, independent of whether the stock or source set was chosen.
while read -r digest path; do
    [[ "$path" == usr/lib/modules/6.1.172-rk3528-69/extra/*.ko ]]
    actual=$(debugfs -R "cat /$path" "$out/rootfs/rootfs.img" 2>/dev/null | sha256sum)
    [[ "${actual%% *}" == "$digest" ]] || { echo "Module mismatch: $path" >&2; exit 1; }
done < "$out/rootfs/wireless.sha256"
echo "BSP offline checks passed: $out"

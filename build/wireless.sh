#!/bin/bash
source "$(dirname -- "$0")/common.sh"
bash "$root/build/prepare.sh" "$scratch/work"
cd "$scratch/work"
./km olddefconfig
./km modules_prepare
cmp "$root/kernel/config-$release" obj/.config
cp "$root/kernel/Module.symvers" obj/
./build-wireless
cp unisocwcn/uwe5622_bsp_sdio.ko unisocwifi/sprdwl_ng.ko bt61/sprdbt_tty.ko "$scratch/result/"
mkdir "$scratch/stage"
tar xzf "$root/images/modules61.tar.gz" -C "$scratch/stage"
cp "$scratch/result/"*.ko "$scratch/stage/lib/modules/$release/extra/"
depmod -b "$scratch/stage" -e -F "$root/kernel/System.map" "$release" > "$scratch/deps.log" 2>&1
if [[ -s "$scratch/deps.log" ]]; then cat "$scratch/deps.log"; exit 1; fi
cd "$scratch/result"
sha256sum *.ko > SHA256SUMS
mv -T "$scratch/result" "$out"
echo "Source-built modules (hardware validation pending): $out"

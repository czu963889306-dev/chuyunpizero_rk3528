#!/bin/bash
source "$(dirname -- "$0")/common.sh"
cd "$root/bootloader"
sha256sum --quiet -c rkbin.sha256
cp -a u-boot "$scratch/src"
cp rkbin/rk3528_bl31_v1.21.elf "$scratch/src/bl31.elf"
cp rkbin/rk3528_bl32_v1.08.bin "$scratch/src/tee.bin"
cd "$scratch/src"
export CROSS_COMPILE=${CROSS_COMPILE:-aarch64-linux-gnu-}
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1785221706}
make rk3528_defconfig
make -j"${JOBS:-6}" all
grep -qx 'CONFIG_SPL_FIT_IMAGE_KB=2048' .config
grep -qx 'CONFIG_SPL_FIT_IMAGE_MULTIPLE=2' .config
# V11's original SPL consumes single-cell load addresses below 4 GiB.
srctree=. bash arch/arm/mach-rockchip/make_fit_atf.sh -t 0x08400000 > vendor.its
sed 's|load = /bits/ 64 <|load = <|' vendor.its > uboot.its
tools/mkimage -f uboot.its -E -p 0x1000 uboot.itb -v 0
cp uboot.itb uboot.its u-boot.bin u-boot.dtb "$scratch/result/"
cp .config "$scratch/result/uboot.config"
cd "$scratch/result"
python3 "$root/build/check-fit.py" --pack
dumpimage -l uboot.img > fit.txt
sha256sum uboot.img uboot.itb u-boot.bin u-boot.dtb uboot.config > SHA256SUMS
mv -T "$scratch/result" "$out"
echo "RK3528 EVB candidate only, no loader or flash operations: $out/uboot.img"

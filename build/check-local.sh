#!/bin/bash
# Offline checks only. Run on the ARM64 build host with the full archive.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
cd "$root"
sha256sum -c --quiet SHA256SUMS
test "$(readlink firmware/uwe5622/wifi_56630001_3ant.ini)" = wifi_board_config.ini
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/modules"
tar xzf images/modules61.tar.gz -C "$scratch/modules"
(cd "$scratch/modules" && sha256sum --quiet -c "$root/images/modules.sha256")
diff -qr "$scratch/modules/lib/modules/6.1.172-rk3528-69/extra" prebuilt/modules
cmp kernel/config-6.1.172-rk3528-69 "$scratch/modules/boot/config-6.1.172-rk3528-69"
cp -a drivers/wireless/reference "$scratch/ref"
patch --batch --fuzz=0 -p1 -d "$scratch/ref" < patches/hci61.patch
diff -qr drivers/wireless/bt61 "$scratch/ref/tty-sdio"
bash build/prepare.sh "$scratch/work"
python3 - "$scratch/work/linux6" <<'PY'
from pathlib import Path
import sys, filecmp
src = Path('drivers/linux6')
files = [f for f in src.rglob('*') if f.is_file()]
for f in files:
    if not filecmp.cmp(f, Path(sys.argv[1]) / f.relative_to(src), shallow=False):
        sys.exit(f'Source mismatch: {f}')
print(f'{len(files)} kernel source files matched')
PY
cd "$scratch/work"
./km olddefconfig
cmp obj/.config "$root/kernel/config-6.1.172-rk3528-69"
./km modules_prepare
./build-dtb
cmp v11.dtb "$root/board/v11.dtb"
cp "$root/kernel/Module.symvers" obj/
./build-bt KBUILD_EXTRA_SYMBOLS="$PWD/uwe.symvers" KCFLAGS="-DCONFIG_TTY_OVERY_SDIO_HCI=1 -fmacro-prefix-map=$PWD=/root/rk-up" modules
cmp bt61/sprdbt_tty.ko "$root/prebuilt/modules/sprdbt_tty.ko"
python3 -B - <<'PY'
from pathlib import Path
import runpy
pack = runpy.run_path('pack-fix.py')
kernel, _, resources = pack['parse_boot'](Path('boot-template-6.1.img').read_bytes())
if pack['parse_resources'](resources)[0] != Path('v11.dtb').read_bytes():
    raise ValueError('DTB in the #6 image differs from the rebuilt DTB')
Path('obj/arch/arm64/boot').mkdir(parents=True,exist_ok=True)
Path('obj/arch/arm64/boot/Image').write_bytes(kernel)
PY
python3 pack-fix.py
cmp fix/boot.61.img "$root/images/boot.61.img"
echo 'Offline checks passed for V11 #6.'

#!/bin/bash
# Prepare an independent kernel build tree. No board access or block device writes.
set -euo pipefail
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
work=$(realpath -m "${1:?usage: bash build/prepare.sh NEW_DIRECTORY}")
case "$work" in "$root"|"$root"/*) echo 'Choose a directory outside the archive.' >&2; exit 1;; esac
if [[ -e "$work" || -L "$work" || "$work" =~ [[:space:]] ]]; then echo 'Use a new directory without spaces.' >&2; exit 1; fi
cd "$root"
archive=$(mktemp)
trap 'rm -f -- "$archive"' EXIT
cat kernel/linux-6.1.172-77168c8.tar.gz.part?? > "$archive"
digest=$(cut -d' ' -f1 kernel/SOURCE.sha256)
echo "$digest  $archive" | sha256sum --quiet -c -
mkdir -p "$work"/{linux6,obj,fix,lib/modules/6.1.172-rk3528-69/extra}
tar xzf "$archive" -C "$work/linux6" --strip-components=1
for change in patches/marlin61.patch patches/rk3528-resources.patch; do
  patch --batch --fuzz=0 -p1 -d "$work/linux6" < "$change"
done
cp -a drivers/wireless/{bt61,unisocwcn,unisocwifi} "$work/"
ln -s unisocwcn/include "$work/btinclude"
patch --batch --fuzz=0 -p1 -d "$work" < patches/wifi61.patch
cp build/{km,build-bt,build-wireless,build-dtb,stage-fix,pack-fix.py,uwe.symvers} board/rk3528-v11.dts "$work/"
cp kernel/config-6.1.172-rk3528-69 "$work/obj/.config"
cp prebuilt/modules/{sprdwl_ng,uwe5622_bsp_sdio}.ko "$work/lib/modules/6.1.172-rk3528-69/extra/"
(cd images && sha256sum --quiet -c candidate.sha256)
cp images/boot.61.img "$work/boot-template-6.1.img"
echo "Build tree ready: $work"

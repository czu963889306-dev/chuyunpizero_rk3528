#!/bin/bash
# Build a fresh Jammy userland in a private tree. No mounts or block devices.
source "$(dirname -- "$0")/common.sh"
[[ $EUID == 0 && $(uname -m) == aarch64 ]] || {
    echo "RootFS requires a native ARM64 host and root for chroot and file ownership." >&2
    exit 1
}
umask 022
modules=$(realpath -e "${MODULES_DIR:-$root/images}")
if [[ -n "${WIFI_DIR:-}" ]]; then wifi=$(realpath -e "$WIFI_DIR"); fi
if [[ -n "${DEBS_DIR:-}" ]]; then
    debs=$(realpath -e "$DEBS_DIR")
    (cd "$debs" && sha256sum --quiet -c SHA256SUMS)
    cmp "$debs/packages" "$root/rootfs/packages"
    cmp "$debs/sources.list" "$root/rootfs/sources.list"
    archive=$debs/jammy-arm64-debs.tar
    lock=$debs/packages.lock
else
    archive=inputs/jammy-arm64-debs.tar
    lock=packages.lock
fi
cd "$root/rootfs"
sha256sum -c --quiet inputs.sha256
gpgv --keyring /usr/share/keyrings/ubuntu-archive-keyring.gpg inputs/SHA256SUMS.gpg inputs/SHA256SUMS
base=ubuntu-base-22.04.5-base-arm64.tar.gz
(cd inputs && grep -F " *$base" SHA256SUMS | sha256sum -c -)
(cd "$modules" && sha256sum -c candidate.sha256)
tree=$scratch/tree
mkdir "$tree" "$scratch/modules"
tar --numeric-owner -xpf "inputs/$base" -C "$tree"
tar xf "$archive" -C "$tree/tmp"
awk '{n=split($2,a,"/"); print $1"  debs/"a[n]}' "$lock" > "$scratch/deb.sha256"
(cd "$tree/tmp" && sha256sum -c --quiet "$scratch/deb.sha256")
cp sources.list "$tree/etc/apt/sources.list"
cp -a overlay/. "$tree/"
# Prevent package scripts from starting services during the build.
printf '#!/bin/sh\nexit 101\n' > "$tree/usr/sbin/policy-rc.d"
chmod 755 "$tree/usr/sbin/policy-rc.d"
for spec in null:3 zero:5 random:8 urandom:9; do
    mknod -m 666 "$tree/dev/${spec%:*}" c 1 "${spec#*:}"
done
target() {
    chroot "$tree" /usr/bin/env -i DEBIAN_FRONTEND=noninteractive LC_ALL=C \
        PATH=/usr/sbin:/usr/bin:/sbin:/bin "$@"
}
target /bin/sh -ec 'apt-get -o Dpkg::Use-Pty=0 -o Dpkg::Options::=--force-unsafe-io --no-install-recommends -y install /tmp/debs/*.deb'
target dpkg --audit > "$scratch/audit"
if [[ -s "$scratch/audit" ]]; then cat "$scratch/audit"; exit 1; fi
target apt-get check
target dpkg-query -W > "$scratch/result/packages.tsv"
for pkg in $(cat packages); do
    [[ $(target dpkg-query -W -f='${Status}' "$pkg") == "install ok installed" ]]
done
target test -x /sbin/init
mv "$tree/tmp/debs" "$scratch/debs"
unlink "$tree/usr/sbin/policy-rc.d"
: > "$tree/etc/machine-id"
ln -sfn /etc/machine-id "$tree/var/lib/dbus/machine-id"
# Provision only the target root account. Keep the local hash out of the overlay.
if [[ "${SETUP_USER:-0}" == 1 || ! -f "$root/rootfs/local-root.hash" ]]; then
    target passwd root
else
    hash=$(<"$root/rootfs/local-root.hash")
    [[ "$hash" == '$6$'* && "$hash" != *:* && "$hash" != *$'\n'* ]] || {
        echo "Invalid local-root.hash. Use SETUP_USER=1 to enter a password." >&2
        exit 1
    }
    printf 'root:%s\n' "$hash" | target chpasswd -e
    unset hash
fi
tar xzf "$modules/modules61.tar.gz" -C "$scratch/modules"
if [[ "$modules" == "$root/images" ]]; then
    (cd "$scratch/modules" && sha256sum --quiet -c "$root/images/modules.sha256")
fi
cp -a "$scratch/modules/boot/config-$release" "$tree/boot/"
mkdir -p "$tree/usr/lib/modules" "$tree/usr/lib/firmware"
cp -a "$scratch/modules/lib/modules/$release" "$tree/usr/lib/modules/"
if [[ -n "${wifi:-}" ]]; then
    (cd "$wifi" && sha256sum --quiet -c SHA256SUMS)
    cp "$wifi"/{uwe5622_bsp_sdio,sprdwl_ng,sprdbt_tty}.ko "$tree/usr/lib/modules/$release/extra/"
fi
cp -a "$root/firmware/uwe5622" "$tree/usr/lib/firmware/"
cp "$root/firmware/wireless-regdb"/regulatory.db{,.p7s} "$tree/usr/lib/firmware/"
depmod -b "$tree" -a "$release"
for ko in uwe5622_bsp_sdio sprdwl_ng sprdbt_tty; do
    [[ $(modinfo -b "$tree" -k "$release" -F vermagic "$ko") == "$release "* ]]
    modprobe -d "$tree" -S "$release" --show-depends "$ko"
done
(cd "$tree" && sha256sum usr/lib/modules/"$release"/extra/*.ko) > "$scratch/result/wireless.sha256"
# The initramfs tests the raw ext4 UUID at offset 1128 before mounting.
uuid=$(sed -n 's/^UUID=\([^ ]*\) \/ ext4 .*/\1/p' overlay/etc/fstab)
img=$scratch/result/rootfs.img
truncate -s 1G "$img"
mkfs.ext4 -q -L rootfs -U "$uuid" -m 1 -d "$tree" "$img"
bash "$root/build/check-rootfs.sh" "$img"
(cd "$scratch/result" && sha256sum rootfs.img packages.tsv wireless.sha256 > SHA256SUMS)
mv -T "$scratch/result" "$out"
echo "Jammy ARM64 rootfs: $out/rootfs.img"

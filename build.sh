#!/usr/bin/env bash
# NightOS ISO builder.
# Run as root on Arch Linux (real install, WSL Arch, or the archlinux Docker image).
# It takes the official archiso "releng" profile as a base and layers NightOS on top,
# so the boot loader configs always match the installed archiso version.
set -euo pipefail

SRC="${NIGHTOS_SRC:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
OUT="${NIGHTOS_OUT:-$SRC/out}"
WORK="${NIGHTOS_WORK:-/tmp/nightos-work}"
PROFILE="$WORK/profile"
KERNEL="linux-nightos"
# Installed by the installer (not on the live system): their pacman hooks expect an installed, bootable system
POSTINSTALL_PKGS=(limine-mkinitcpio-hook limine-snapper-sync snap-pac)
CMDLINE_EXTRA="nowatchdog split_lock_detect=off zswap.enabled=0"

say() { printf '\e[1;35m==> NightOS:\e[0m %s\n' "$*"; }
die() { printf '\e[1;31m==> ERROR:\e[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "run this as root (sudo bash build.sh)"
command -v pacman >/dev/null || die "this must run on Arch Linux (or the archlinux Docker image)"

say "Installing build tools"
pacman-key --init >/dev/null 2>&1 || true
pacman-key --populate archlinux >/dev/null 2>&1 || true
pacman -Syu --noconfirm --needed archiso
say "Adding the CachyOS repo (Proton-CachyOS, ananicy rules, limine tools)"
tr -d '\r' < "$SRC/setup-cachyos-repo.sh" | bash

say "Preparing profile in $WORK"
rm -rf "$WORK"
mkdir -p "$WORK" "$OUT"
cp -r /usr/share/archiso/configs/releng "$PROFILE"

# Our kernel (linux-nightos) and Calamares (graphical installer) go into a local repo
say "Building the NightOS kernel"
tr -d '\r' < "$SRC/build-kernel.sh" > "$WORK/build-kernel.sh"
NIGHTOS_SRC="$SRC" bash "$WORK/build-kernel.sh" "$WORK/repo"
say "Building the Calamares installer"
tr -d '\r' < "$SRC/build-aur.sh" > "$WORK/build-aur.sh"
NIGHTOS_SRC="$SRC" bash "$WORK/build-aur.sh" "$WORK/repo"

# Remember which files are live-ISO-only releng files, so the installer can remove them from installed systems
( cd "$PROFILE/airootfs" && find . \( -type f -o -type l \) | sed 's#^\.##' | sort ) > "$WORK/releng-files.txt"

# Copy our sources to a temp dir and strip Windows line endings (files may come from a Windows checkout).
cp -r "$SRC/airootfs" "$WORK/overlay"
cp -r "$SRC/packages" "$WORK/packages"
{ grep -rIl $'\r' "$WORK/overlay" "$WORK/packages" || true; } | xargs -r sed -i 's/\r$//'

# ---------------------------------------------------------------- airootfs
A="$PROFILE/airootfs"
SYS="$A/etc/systemd/system"

# releng networking (systemd-networkd + iwd) and root autologin on tty1 -> replaced by NetworkManager + SDDM
rm -f "$SYS/multi-user.target.wants/iwd.service" \
      "$SYS/multi-user.target.wants/systemd-networkd.service" \
      "$SYS/sockets.target.wants/systemd-networkd.socket" \
      "$SYS/network-online.target.wants/systemd-networkd-wait-online.service" \
      "$SYS/systemd-networkd-wait-online.service"
rm -rf "$SYS/getty@tty1.service.d"

cp -r "$WORK/overlay/." "$A/"
# Normal permissions for our files (Windows/WSL checkouts often show everything as 0777),
# and executable scripts right away: the branding pacman hook runs during the package install.
( cd "$WORK/overlay" && find . -type f ) | while read -r f; do chmod 644 "$A/$f"; done
chmod 755 "$A"/usr/local/bin/nightos-* "$A/usr/share/nightos/live-desktop/nightos-install.desktop"
chmod 440 "$A/etc/sudoers.d/nightos-live"

# Packages the installer adds to the installed system (offline copies)
mkdir -p "$A/usr/share/nightos/pkgs"
pacman -Sddw --noconfirm --cachedir "$A/usr/share/nightos/pkgs" "${POSTINSTALL_PKGS[@]}"
rm -f "$A"/usr/share/nightos/pkgs/*.sig

# Package lists for the installer, and the list of live-only files to clean up after installing
mkdir -p "$A/usr/share/nightos/packages"
cp "$WORK/packages/desktop.txt" "$WORK/packages/nvidia.txt" "$A/usr/share/nightos/packages/"
cp "$WORK/releng-files.txt" "$A/usr/share/nightos/releng-files.txt"

# Kernel: linux -> linux-zen (low-latency, gaming-friendly, supports sched_ext)
if [[ -f "$A/etc/mkinitcpio.d/linux.preset" ]]; then
    sed -e "s#vmlinuz-linux\b#vmlinuz-$KERNEL#g" -e "s#initramfs-linux\.img#initramfs-$KERNEL.img#g" \
        "$A/etc/mkinitcpio.d/linux.preset" > "$A/etc/mkinitcpio.d/$KERNEL.preset"
    rm "$A/etc/mkinitcpio.d/linux.preset"
fi

# Services (symlinks made here, not shipped, so they survive Windows checkouts)
svc_enable() { mkdir -p "$SYS/$2"; ln -sf "/usr/lib/systemd/system/$1" "$SYS/$2/$1"; }
svc_enable NetworkManager.service multi-user.target.wants
svc_enable bluetooth.service bluetooth.target.wants
ln -sf /usr/lib/systemd/system/NetworkManager.service "$SYS/dbus-org.freedesktop.NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service "$SYS/dbus-org.bluez.service"
ln -sf /usr/lib/systemd/system/sddm.service "$SYS/display-manager.service"
ln -sf /usr/lib/systemd/system/graphical.target "$SYS/default.target"
mkdir -p "$SYS/multi-user.target.wants"
ln -sf /etc/systemd/system/nightos-live-setup.service "$SYS/multi-user.target.wants/nightos-live-setup.service"
svc_enable ananicy-cpp.service multi-user.target.wants

echo nightos > "$A/etc/hostname"

# ---------------------------------------------------------------- packages
say "Writing package list"
{
    # releng's kernel is replaced by ours; the full VirtualBox guest tools replace the -nox ones
    grep -vxE 'linux|linux-headers|virtualbox-guest-utils-nox' "$PROFILE/packages.x86_64"
    echo virtualbox-guest-utils
    cat "$WORK/packages/desktop.txt" "$WORK/packages/nvidia.txt" "$WORK/packages/live.txt"
} | sed 's/#.*//; s/[[:space:]]//g' | awk NF | sort -u > "$WORK/packages.new"
mv "$WORK/packages.new" "$PROFILE/packages.x86_64"

# ---------------------------------------------------------------- pacman.conf (build)
P="$PROFILE/pacman.conf"
sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 10/' "$P"
if ! grep -q '^\[multilib\]' "$P"; then
    printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$P"
fi
# Local repo with our kernel + Calamares, placed before [core]
sed -i "0,/^\[core\]/s##[nightos]\nSigLevel = Optional TrustAll\nServer = file://$WORK/repo\n\n[core]#" "$P"
# CachyOS extras, after Arch's repos
grep -q '^\[cachyos\]' "$P" || printf '\n[cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n' >> "$P"

# ---------------------------------------------------------------- boot menus
say "Branding boot menus"
for dir in efiboot syslinux grub; do
    [[ -d "$PROFILE/$dir" ]] || continue
    find "$PROFILE/$dir" -type f \( -name '*.conf' -o -name '*.cfg' \) -print0 |
    xargs -0 -r sed -i \
        -e "s#vmlinuz-linux\b#vmlinuz-$KERNEL#g" \
        -e "s#initramfs-linux\.img#initramfs-$KERNEL.img#g" \
        -e "s#\(archisobasedir=.*\)\$#\1 $CMDLINE_EXTRA#" \
        -e 's/Arch Linux install medium/NightOS live/g' \
        -e 's/Arch Linux/NightOS/g'
done

# ---------------------------------------------------------------- profiledef
D="$PROFILE/profiledef.sh"
sed -i \
    -e 's/^iso_name=.*/iso_name="nightos"/' \
    -e 's/ARCH_/NIGHTOS_/' \
    -e 's/^iso_publisher=.*/iso_publisher="NightOS"/' \
    -e 's/^iso_application=.*/iso_application="NightOS Live"/' \
    -e "s/^airootfs_image_tool_options=.*/airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')/" \
    "$D"
perms='  ["/etc/sudoers.d/nightos-live"]="0:0:440"\n  ["/usr/share/nightos/live-desktop/nightos-install.desktop"]="0:0:755"'
for f in "$A"/usr/local/bin/nightos-*; do perms+="\n  [\"/usr/local/bin/${f##*/}\"]=\"0:0:755\""; done
sed -i "/^file_permissions=(/a\\
$perms" "$D"

# ---------------------------------------------------------------- build
say "Building ISO (this takes a while and downloads a few GB)"
mkarchiso -v -w "$WORK/build" -o "$OUT" "$PROFILE"
say "Done! ISO is in $OUT"
ls -lh "$OUT"/*.iso

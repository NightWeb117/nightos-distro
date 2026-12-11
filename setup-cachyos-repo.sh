#!/usr/bin/env bash
# Adds CachyOS's signing key, mirror lists and the generic [cachyos] repo to the build machine/container.
# [cachyos] goes *below* Arch's repos, so it only supplies packages Arch doesn't have.
set -euo pipefail
KEY=F3B607488DB35A47
MIRROR=https://mirror.cachyos.org/repo/x86_64/cachyos

if grep -q '^\[cachyos\]' /etc/pacman.conf; then exit 0; fi
pacman -S --noconfirm --needed curl >/dev/null
pacman-key --init >/dev/null 2>&1 || true
pacman-key --populate archlinux >/dev/null 2>&1 || true
pacman-key --recv-keys "$KEY" --keyserver keyserver.ubuntu.com >/dev/null 2>&1 ||
    pacman-key --recv-keys "$KEY" --keyserver hkps://keys.openpgp.org >/dev/null
pacman-key --lsign-key "$KEY" >/dev/null

index=$(curl -fsSL "$MIRROR/")
tmp=$(mktemp -d)
for p in cachyos-keyring cachyos-mirrorlist cachyos-v3-mirrorlist; do
    f=$(grep -oE "\"$p-[0-9][^\"]*-any\.pkg\.tar\.zst\"" <<<"$index" | tr -d '"' | sort -V | tail -1)
    [[ -n $f ]] || { echo "can't find $p on the CachyOS mirror" >&2; exit 1; }
    curl -fsSL "$MIRROR/$f" -o "$tmp/$f"
    curl -fsSL "$MIRROR/$f.sig" -o "$tmp/$f.sig"
done
pacman -U --noconfirm "$tmp"/*.pkg.tar.zst >/dev/null     # signatures are checked against the key above
rm -rf "$tmp"
grep -q '^\[multilib\]' /etc/pacman.conf || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
printf '\n[cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n' >> /etc/pacman.conf
pacman -Sy >/dev/null
echo "CachyOS repo ready"

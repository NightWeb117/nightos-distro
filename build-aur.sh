#!/usr/bin/env bash
# Builds the AUR packages NightOS needs (the Calamares installer) into a local pacman repo.
# Usage: build-aur.sh <repo-dir>      (run as root on Arch / in the archlinux Docker image)
# Built packages are cached in .cache/aur so later builds skip the compile.
set -euo pipefail

SRC="${NIGHTOS_SRC:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
REPO="${1:?usage: build-aur.sh <repo-dir>}"
CACHE="$SRC/.cache/aur"
AUR_PKGS=(ckbcomp calamares)          # build order: dependencies first
EXTRA_MAKEDEPS=(python)               # needed so Calamares builds its Python modules (unpackfs, mount, users, ...)

say() { printf '\e[1;35m==> NightOS AUR:\e[0m %s\n' "$*"; }

pacman -S --noconfirm --needed base-devel git "${EXTRA_MAKEDEPS[@]}"
id builder >/dev/null 2>&1 || useradd -m builder
mkdir -p "$REPO" "$CACHE"
rm -rf /tmp/aur && install -d -o builder /tmp/aur /tmp/aur/out

for p in "${AUR_PKGS[@]}"; do
    dir="/tmp/aur/$p"
    runuser -u builder -- git clone -q --depth 1 "https://aur.archlinux.org/$p.git" "$dir"
    srcinfo=$(cd "$dir" && runuser -u builder -- makepkg --printsrcinfo)
    ver=$(awk -F' = ' '$1=="\tpkgver"{v=$2} $1=="\tpkgrel"{r=$2} END{print v"-"r}' <<<"$srcinfo")

    cached=$(ls "$CACHE/$p-$ver-"*.pkg.tar.zst 2>/dev/null | head -1 || true)
    if [[ -z $cached ]]; then
        say "Building $p $ver"
        mapfile -t deps < <(awk -F' = ' '$1=="\tdepends" || $1=="\tmakedepends"{print $2}' <<<"$srcinfo" | sed 's/[<>=].*//')
        ((${#deps[@]})) && pacman -S --noconfirm --needed --asdeps "${deps[@]}"
        (cd "$dir" && runuser -u builder -- env PKGDEST=/tmp/aur/out makepkg --noconfirm --nocheck)
        cp /tmp/aur/out/"$p-$ver-"*.pkg.tar.zst "$CACHE/"
        cached=$(ls "$CACHE/$p-$ver-"*.pkg.tar.zst | head -1)
    else
        say "Using cached $p $ver"
    fi
    pacman -U --noconfirm --needed "$cached"     # so later AUR packages can depend on it
    cp "$cached" "$REPO/"
done

repo-add -q "$REPO/nightos.db.tar.gz" "$REPO"/*.pkg.tar.zst
say "Local repo ready in $REPO"

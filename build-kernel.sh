#!/usr/bin/env bash
# Builds linux-nightos: CachyOS's BORE kernel recipe (linux-cachyos-bore), renamed to linux-nightos and built
#   - with the BORE scheduler (snappier desktop/games under load)
#   - with Clang + ThinLTO and -O3
#   - for generic x86-64, so the same kernel boots on every 64-bit PC
# Usage: build-kernel.sh <repo-dir>      (run as root on Arch / in the archlinux Docker image)
# Built packages are cached in .cache/kernel; a rebuild only happens when CachyOS bumps the recipe.
set -euo pipefail

SRC="${NIGHTOS_SRC:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
REPO="${1:?usage: build-kernel.sh <repo-dir>}"
CACHE="$SRC/.cache/kernel"
RECIPE_REPO="https://github.com/CachyOS/linux-cachyos.git"
RECIPE_DIR="linux-cachyos-bore"
OPTS=(
    _cpusched=bore          # BORE scheduler
    _use_llvm_lto=thin      # Clang ThinLTO
    _use_lto_suffix=no
    _cc_harder=yes          # -O3
    _processor_opt=generic  # must stay generic: the ISO has to boot on any x86-64 CPU
    _build_debug=no
)

say() { printf '\e[1;35m==> NightOS kernel:\e[0m %s\n' "$*"; }
die() { printf '\e[1;31m==> ERROR:\e[0m %s\n' "$*" >&2; exit 1; }

pacman -S --noconfirm --needed base-devel git
tr -d '\r' < "$SRC/setup-cachyos-repo.sh" | bash      # the recipe needs a newer pahole than Arch ships
id builder >/dev/null 2>&1 || useradd -m builder
mkdir -p "$REPO" "$CACHE"
rm -rf /tmp/kernel && install -d -o builder /tmp/kernel /tmp/kernel/out
runuser -u builder -- git clone -q --depth 1 "$RECIPE_REPO" /tmp/kernel/src
dir="/tmp/kernel/src/$RECIPE_DIR"

# Rename the package: linux-cachyos-bore -> linux-nightos (kernel release becomes e.g. 7.3.8-nightos)
sed -i 's/^pkgbase="linux-\$_pkgsuffix"$/_pkgsuffix=nightos\npkgbase="linux-$_pkgsuffix"/' "$dir/PKGBUILD"
grep -q '^_pkgsuffix=nightos$' "$dir/PKGBUILD" || die "couldn't rename the kernel package (CachyOS changed their PKGBUILD?)"
# The recipe's checksum list has no entry for the LTO-only dkms-clang.patch, so insert a SKIP at its position
# (everything else - kernel tarball, config, BORE patch - stays verified).
cat >> "$dir/PKGBUILD" <<'EOF'

# NightOS: align b2sums with the LTO-only source entry
if (( ${#b2sums[@]} < ${#source[@]} )); then
    for _i in "${!source[@]}"; do
        if [[ ${source[$_i]} == *dkms-clang.patch ]]; then b2sums=("${b2sums[@]:0:$_i}" SKIP "${b2sums[@]:$_i}"); fi
    done
fi
true
EOF

srcinfo=$(cd "$dir" && runuser -u builder -- env "${OPTS[@]}" makepkg --printsrcinfo)
ver=$(awk -F' = ' '$1=="\tpkgver"{v=$2} $1=="\tpkgrel"{r=$2} END{print v"-"r}' <<<"$srcinfo")
[[ $(awk -F' = ' '$1=="pkgbase"{print $2}' <<<"$srcinfo") == linux-nightos ]] || die "unexpected pkgbase"

if ls "$CACHE/linux-nightos-$ver-"*.pkg.tar.zst "$CACHE/linux-nightos-headers-$ver-"*.pkg.tar.zst >/dev/null 2>&1; then
    say "Using cached linux-nightos $ver"
else
    say "Building linux-nightos $ver (BORE + Clang ThinLTO, takes 20-60 minutes)"
    mapfile -t deps < <(awk -F' = ' '$1=="\tmakedepends"{print $2}' <<<"$srcinfo" | sed 's/[<>=].*//' | grep -v '^linux-nightos' | sort -u)
    ((${#deps[@]})) && pacman -S --noconfirm --needed --asdeps "${deps[@]}"
    # Versioned build deps Arch doesn't satisfy yet (e.g. pahole) come from [cachyos]
    for d in $(awk -F' = ' '$1=="\tmakedepends" && $2 ~ /[<>=]/ {print $2}' <<<"$srcinfo"); do
        pacman -T "$d" >/dev/null || pacman -S --noconfirm --asdeps "cachyos/${d%%[<>=]*}"
    done
    (cd "$dir" && runuser -u builder -- env "${OPTS[@]}" PKGDEST=/tmp/kernel/out MAKEFLAGS="-j$(nproc)" \
        makepkg --noconfirm --nocheck --skippgpcheck)
    rm -f "$CACHE"/linux-nightos-*.pkg.tar.zst
    cp /tmp/kernel/out/linux-nightos-*"$ver"-*.pkg.tar.zst "$CACHE/"
fi

cp "$CACHE/linux-nightos-$ver-"*.pkg.tar.zst "$CACHE/linux-nightos-headers-$ver-"*.pkg.tar.zst "$REPO/"
say "linux-nightos $ver is in $REPO"

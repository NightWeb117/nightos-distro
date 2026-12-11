# NightOS

An Arch-based Linux distro focused on **speed** and **gaming**, with **KDE Plasma**.

## What's inside

| Area | What NightOS does |
|---|---|
| Kernel | **`linux-nightos`**: CachyOS's BORE kernel recipe, built by NightOS with Clang ThinLTO and `-O3` (BORE scheduler = snappier under load). Supports sched_ext schedulers via `scx-scheds`. |
| CPU-optimized packages | On CPUs with AVX2 (Intel 2013+, AMD Ryzen) the installer, or **NightOS Hello → Optimize for my CPU**, switches to CachyOS's x86-64-v3 package builds (`nightos-optimize`). |
| Proton | **Proton-CachyOS** preinstalled; **Hello → Proton-CachyOS default** makes it Steam's default. NTSYNC kernel driver loaded and usable by Wine/Proton. |
| Process priorities | `ananicy-cpp` with CachyOS's rules (games and audio up, background jobs down) |
| Boot options | `nowatchdog split_lock_detect=off zswap.enabled=0` |
| Memory | zram swap (zstd, size = RAM), tuned swappiness / dirty-page writeback, huge `vm.max_map_count` for Proton games |
| Disks | Btrfs with zstd compression + `noatime`; best I/O scheduler per drive (NVMe/SSD/HDD) |
| Snapshots | Snapper snapshot before/after every update (`snap-pac`), shown in the **Limine** boot menu under *Snapshots* so you can boot back to before a bad update. Browse/restore with Btrfs Assistant. |
| Hardware | `nightos-hwdetect`: NVIDIA open driver for RTX/GTX 16xx, legacy 580xx driver for older NVIDIA cards, PRIME for hybrid laptops, removes unused GPU drivers, installs VirtualBox/QEMU/VMware/Hyper-V guest tools in VMs |
| Mirrors | Fastest Arch + CachyOS mirrors ranked on install / first boot (`nightos-rate-mirrors`, uses `rate-mirrors`) |
| Network | BBR congestion control, TCP Fast Open |
| CPU | `power-profiles-daemon`, `gamemode` |
| Desktop | KDE Plasma 6, Breeze Dark, faster animations, file indexing (Baloo) off |
| Gaming | Steam, Lutris, Wine-Staging, Proton-CachyOS, Protontricks, Winetricks, Gamescope, MangoHud, GameMode, full 32-bit Vulkan drivers |
| Apps | **NightOS Hello** (welcome / tools) and **NightOS Kernel Manager** |
| Building software | `makepkg` uses `-march=native` and all CPU cores |
| Shutdown | 10 s stop timeout instead of 90 s |

## Getting the ISO

The ready-built ISO is in this repo's **Releases** page. GitHub limits release files to 2 GB, so the 4.5 GB ISO is split into parts. Download all `nightos-*.iso.part*` files plus `SHA256SUMS`, then join them:

```bash
# Linux / CachyOS
cat nightos-2026.12.11-x86_64.iso.part* > nightos-2026.12.11-x86_64.iso
sha256sum -c SHA256SUMS --ignore-missing
```

```powershell
# Windows (Command Prompt): copy /b nightos-2026.12.11-x86_64.iso.part1 + nightos-2026.12.11-x86_64.iso.part2 + nightos-2026.12.11-x86_64.iso.part3 nightos-2026.12.11-x86_64.iso
```

The same release has the prebuilt `linux-nightos` kernel and Calamares packages. Put them in `.cache/kernel/` and `.cache/aur/` to skip the long kernel compile on your first build.

## Building the ISO

**On Arch, CachyOS or any Arch-based distro** (no Docker needed):

```bash
sudo pacman -S --needed archiso git
sudo bash build.sh
```

**On Windows**, use Docker:

1. Install **Docker Desktop** and start it.
2. In this folder, run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\build.ps1
   ```

3. The ISO appears in `out\nightos-YYYY.MM.DD-x86_64.iso` (~4 GB).

The first build compiles the kernel (`build-kernel.sh`, 20–60 min) and Calamares (`build-aur.sh`); both are cached in `.cache/`, so later builds only take the ~15 min ISO step unless CachyOS updates the kernel recipe.

Note: `build.sh` adds the CachyOS repo and a `builder` user to the machine it runs on and builds in `/tmp/nightos-work`. On a daily-driver CachyOS install that's harmless (CachyOS already has those repos), but you can also run it in a container: `docker run --rm --privileged -v "$PWD:/src" -e NIGHTOS_SRC=/src -e NIGHTOS_OUT=/src/out archlinux:latest bash /src/build.sh`.

Flash the ISO to a USB stick with Rufus (DD mode) or Ventoy.

## Installing

Boot the USB stick (UEFI mode). It logs straight into a KDE live desktop with **NightOS Hello** open. Click **Install NightOS** (or the desktop icon) to start the graphical installer (Calamares, the same installer CachyOS uses):

1. Language, time zone, keyboard
2. **Software** (online install): update to the latest packages, switch to CPU-optimized packages, add desktops (GNOME, Hyprland, COSMIC, Cinnamon, Xfce) and apps. Needs internet; without internet these are skipped and the ready-made KDE system from the ISO is installed.
3. Disk (erase or manual, Btrfs by default), user account

Behind the scenes `nightos-postinstall` turns the copied live system into a normal install: removes live-only files, locks root, sets up a fresh keyring (Arch + CachyOS), runs hardware detection, does the online steps, sets up Snapper, and installs **Limine** with automatic kernel and snapshot entries (falling back to systemd-boot if Limine setup fails).

Gaming tips after install:
- Hello → **Proton-CachyOS default** (after starting Steam once), or pick it per game: right-click → Properties → Compatibility.
- Launch options: `gamemoderun mangohud %command%` for performance mode + FPS overlay.
- For a sched_ext scheduler, try `sudo scx_lavd` while gaming.

## NightOS vs CachyOS (honest version)

NightOS now has most of what makes CachyOS fast: a BORE kernel built with Clang LTO, x86-64-v3 packages (from CachyOS's repo), Proton-CachyOS, ananicy-cpp rules, NTSYNC, snapshots in the boot menu, hardware detection and mirror ranking. What's still missing to really beat it:

1. **A package server for NightOS.** `linux-nightos` is built locally and has no update channel yet; until NightOS has its own repo, kernel updates come with new ISOs (or switch to `linux-cachyos-bore` in the Kernel Manager, which is the same recipe and updated through CachyOS's repo).
2. **x86-64-v4 / Zen 4 builds** for the newest CPUs.
3. Auto-start a sched_ext scheduler (CachyOS has a GUI for this).
4. Benchmarks (e.g. `phoronix-test-suite`, game FPS) against CachyOS on the same machine.

## Layout

```
build.sh / build.ps1          build the ISO (Linux / Windows+Docker)
build-kernel.sh               builds linux-nightos from CachyOS's kernel recipe into a local repo
build-aur.sh                  builds Calamares from the AUR into a local repo
setup-cachyos-repo.sh         adds CachyOS's key + [cachyos] repo to the build container
airootfs/etc/calamares/       installer settings + Software page (netinstall.yaml)
airootfs/usr/local/bin/       nightos-hello, -kernel-manager, -optimize, -hwdetect, -rate-mirrors, -postinstall
packages/desktop.txt          packages on every NightOS system
packages/nvidia.txt           NVIDIA driver (kept only when needed)
packages/live.txt             extra live-ISO-only tools
airootfs/                     files added to the system (tweaks, installer, branding)
```

The build starts from the official archiso `releng` profile and layers NightOS on top, so boot loader files stay compatible with new archiso releases.

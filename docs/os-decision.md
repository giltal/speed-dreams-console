# Base OS for the Pi 5 race simulator

**Decision: a Buildroot-built system, the same architecture as RetroArch-PI's
Raspberry Pi 4 image, adapted to the BCM2712 and trimmed to a single game.**
No Raspberry Pi OS, no Debian, no X11/Wayland, no systemd.

## What RetroArch-PI does (and why it carries over)

RetroArch-PI (`C:\RetroArch_PI`, github.com/giltal/RetroArch-PI) builds a
console image for the Pi 4 with:

| Layer | RetroArch-PI (Pi 4) | This project (Pi 5) |
|---|---|---|
| Build system | Buildroot 2026.02.3, `BR2_EXTERNAL` tree | same, own external tree `RACESIM` |
| Boot | EEPROM bootloader → `start4.elf` → kernel, no U-Boot, no initramfs | EEPROM bootloader → kernel directly (the Pi 5 has no `start*.elf`) |
| Kernel | `raspberrypi/linux` rpi-6.18.y @ 2341883 (6.18.57), `bcm2711_defconfig` + fragment | same commit, `bcm2712_defconfig` + fragment |
| Display/GPU | vc4 (KMS) + v3d, Mesa, GBM/EGL/GLES | vc4 + v3d (V3D 7.1), Mesa, GBM/EGL **+ desktop OpenGL** via libglvnd |
| Init | BusyBox init, rcS with per-script timing, launcher at S12 | BusyBox init, three init scripts, game from inittab on tty1 |
| Devices | eudev, settle-free | **no udev**: devtmpfs + built-in drivers; mdev only as hotplug helper |
| Root FS | ext4 (read-only planned) | ext4, **read-only**, writable `/data` partition |
| Measured boot | ~9.5 s to menu (Pi 4; ~7 s of it before Linux) | target: Linux userspace in < 2 s after the bootloader |

Everything that cost RetroArch-PI a debugging session is applied from the
start: built-in `I2C_BRCMSTB` (vc4 never binds without it), uncompressed
modules (BusyBox modprobe cannot read xz), tracing off (393 ms of boot), the
Mesa `dril` patch (no GBM device without it), kernel/defconfig "did my line
survive" checks, `rpi-firmware-dirclean` before every build (stale
`config.txt`), the WSL `timesyncd` clock issue, LF line endings.

## Why not Raspberry Pi OS Lite

It would run Speed Dreams with almost no work, but:

- **Boot time**: systemd, udev coldplug, networking, journald etc. put RPi OS
  Lite at ~10-15 s on a Pi 5 before anything is on screen; trimming it fights
  the distribution at every update.
- **Size and RAM**: a 2 GB board. RPi OS Lite idles at ~150-200 MB used and
  runs dozens of services. This image runs init, a power-button daemon and the
  game.
- **Power-cut safety**: a sim rig is switched off at the wall. A read-only
  root is natural in Buildroot and awkward on a package-managed distribution.
- **Reproducibility**: one `build.sh` produces the exact same image every time.

## Why not DietPi / Alpine / a Yocto image

DietPi and Alpine are smaller Debian/musl distributions but keep the
package-manager model (and Alpine's musl adds porting risk for a large C++
game). Yocto would work but is heavier to maintain than Buildroot and the
RetroArch-PI tree, scripts and lessons are all Buildroot.

## The one real difference from RetroArch-PI: desktop OpenGL without X11

RetroArch uses OpenGL ES. Speed Dreams renders with **desktop OpenGL** (legacy
fixed-function/compatibility profile). Mesa's v3d driver supports it on the
Pi 5 (OpenGL 3.1 core / 2.1 compatibility), but Buildroot ties desktop GL to
GLX and X.org. The image instead uses:

```
Speed Dreams ── SDL2 (KMSDRM video driver)
                 └─ EGL on a GBM surface, eglBindAPI(EGL_OPENGL_API)
                     ├─ libEGL.so.1  (libglvnd) → libEGL_mesa.so.0
                     └─ libOpenGL.so.0 (libglvnd, built without GLX)
                          └─ Mesa gallium: v3d renders, vc4 scans out (kmsro)
```

Two Buildroot assumptions are corrected in `buildroot-external/external.mk`:
Mesa's staging hook deletes the GL headers libglvnd installed, and SDL2's
OpenGL option requires X11. Both are worked around without patching Buildroot.

## Boot-time plan (what each stage costs, and what is done about it)

| Stage | Expected | Done |
|---|---|---|
| EEPROM bootloader | ~1 s | `BOOT_ORDER=0xf1` (SD only), `DISABLE_HDMI=1`, `NET_INSTALL_AT_POWER_ON=0` (`board/rpi5/eeprom-bootconf.txt`, applied once by hand) |
| Kernel load | ~0.2 s | `Image.gz` (~1/3 of the bytes off the card), no initramfs |
| Kernel init | ~1 s | everything on the boot path built in, tracing off, no camera/codec/Wi-Fi/BT probing, `quiet` |
| Mounting `/data` | ~0.15 s | clean, because `rcK` stops the game (it ignores SIGTERM and keeps Mesa's cache mapped) and makes `/data` read-only at shutdown; before that, every boot replayed the journal: 5-7 s. A power cut still costs that replay once |
| Userspace | ~0.4 s | no udev coldplug; network (DHCP) and NTP in the background (`S40network` waited ~3 s for the lease) (`cat /run/boottiming`) |
| Speed Dreams start | ~2.4 s to the menu, all cars installed | the AI drivers keep their indexes (upstream shuffled them at each start: renamed all their directories and rewrote the robots' settings, seconds of SD writes); settings files are not rewritten unchanged; Mesa shader cache on `/data` |

Measured 2026-12-09 on the 16 GB card with every car and track installed:
the game starts 1.2-2.1 s after the kernel, the menu is up about 2.4 s
later. Before: 9-16 s, then 4.3-5.1 s.

Measure on the board with the serial console (`uart_2ndstage=1` in
`config.txt`, `BOOT_UART=1` in the EEPROM) and `/run/boottiming`.

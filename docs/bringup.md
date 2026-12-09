# Bring-up: first boot on the Raspberry Pi 5

## What you need

- The Pi 5 (2 GB), its power supply (the official 27 W one if a wheel and
  pedals draw from USB), a microSD card (8 GB or more; A2/UHS-I is faster).
- An HDMI display on **HDMI0** (the port next to the USB-C power socket);
  HDMI1 works too.
- A USB keyboard (menus) and the wheel or gamepad.
- Strongly recommended for the first boot: a **3.3 V USB-serial adapter** on
  the Pi 5's 3-pin debug UART (the small JST-SH connector between the two HDMI
  ports; the official Raspberry Pi Debug Probe fits directly), 115200 8N1.
  The image prints the kernel log and a login prompt there (user `root`,
  development password in the defconfig). Without it, a failure before the
  game draws anything shows nothing at all.

## Flash

`firmware/rpi5/sdcard.img.xz` with Raspberry Pi Imager ("Use custom"; do not
let it apply OS customisation), balenaEtcher or Rufus.

## EEPROM bootloader (once per board, optional, for boot time)

The image boots with the bootloader's defaults. For the fastest boot, apply
`buildroot-external/board/rpi5/eeprom-bootconf.txt` once from Raspberry Pi OS:

```bash
sudo rpi-eeprom-update -a            # latest stable bootloader first
sudo rpi-eeprom-config --apply eeprom-bootconf.txt
```

This changes the board, not the card. Undo with
`sudo rpi-eeprom-config --apply` of the default config.

## First boot checklist

Watch the serial console. Each step names what proves it worked.

1. **Bootloader → kernel**: the kernel log starts on serial
   (`Booting Linux on physical CPU 0x0`). Nothing at all: check the card was
   flashed; with `BOOT_UART=1` in the EEPROM the bootloader logs too.
2. **Display**: kernel text appears on HDMI (fbcon) a second or so later.
   No picture but a running kernel: `dmesg | grep -i -E 'vc4|hdmi|drm'`.
3. **Userspace**: `cat /run/boottiming` shows each init script, each in a
   few milliseconds (S40network and S41time only start their work in the
   background). `/data` should mount without "recovery complete" in `dmesg`
   unless the power was cut: `rcK` unmounts it cleanly at shutdown.
4. **The game**: Speed Dreams' menu fullscreen. If it does not come up, its log
   is `/data/log/speed-dreams.log`. Things to look for:
   - `KMSDRM: full screen WxH` (patch 0002 active),
   - the GL renderer string: it must name `V3D 7.1`, not `llvmpipe`/`softpipe`,
   - `SDL_GL_CreateContext failed`: desktop GL context not available; check
     `ls /usr/lib/libOpenGL.so.0 /usr/share/glvnd/egl_vendor.d/`.
   - `glarb: <name> not resolved`: an ARB extension function the game
     calls was not found through EGL (tools/glarb-stubs.S); calls to it do
     nothing, so effects that need it may be missing.
   - `kmstest` / `modetest` (libdrm tests are installed) test the display
     path without the game.
5. **Sound**: `cat /run/asound.conf` names the chosen card; `speaker-test -c2
   -twav -l1` plays through it. Force a card: `echo vc4hdmi1 > /data/audio_card`.
6. **Input**: `evtest` lists the wheel/pad; force feedback devices show
   `Force feedback` event types. In the game: Options → Controls.
7. **Fan**: `cat /sys/class/hwmon/hwmon*/fan1_input` under load;
   `vcgencmd` is not on the image, use
   `cat /sys/class/thermal/thermal_zone0/temp`.
8. **Power button**: a short press shuts down cleanly; press again to start.

## Development image

`DEV=1 scripts/build.sh` adds Ethernet (DHCP on eth0) and SSH (dropbear),
started after the game. SSH host keys are kept on `/data`.

## Known unknowns (to measure on the board)

- Frame rate of ssggraph at 1080p on V3D 7.1 (no published Pi 5 numbers).
  If it is low, lower the resolution in Options → Display: the KMSDRM patch
  keeps any mode the display offers.
- Boot time per stage (see docs/os-decision.md); `uart_2ndstage=1` in
  config.txt plus `BOOT_UART=1` in the EEPROM time the bootloader.
- Mesa issue 10349 (garbled SDL2 KMSDRM desktop-GL output on a Pi 5, closed
  Jan 2024) should be fixed in Mesa 26; watch for it.

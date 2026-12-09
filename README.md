<h1 align="center">🏁 Speed Dreams Console</h1>

<p align="center">
  <b>Plug in. Power on. Race.</b><br>
  A full open-source racing sim that boots like a console on a <b>Raspberry Pi 5</b>.
</p>

<p align="center">
  <img src="hardware/racer_v2_3.png" alt="The 3D-printed open-wheel racer case for the Raspberry Pi 5" width="720">
  <br><sub>The Pi 5 lives inside a 3D-printed open-wheeler, printed in four colours (<a href="hardware/">STEP / 3MF files</a>)</sub>
</p>

<p align="center">
  <img src="docs/images/race-chase.jpg" alt="Racing at Espie International Circuit, chase view, on the Pi 5" width="720">
  <br><sub>Live on the Pi 5: 1080p, racing three AI opponents at Espie</sub>
</p>

<table align="center">
  <tr>
    <td><img src="docs/images/race-incar.jpg" alt="In-car view" width="356"></td>
    <td><img src="docs/images/main-menu.jpg" alt="The console's main menu" width="356"></td>
  </tr>
  <tr>
    <td align="center"><sub>In the cockpit: Back on the pad switches views</sub></td>
    <td align="center"><sub>A main menu made for a game pad</sub></td>
  </tr>
</table>

[Speed Dreams](https://www.speed-dreams.net/), the open-source motorsport
simulator, turned into a game console. Power on, and the game comes up
fullscreen on your TV, waiting for a pad or a wheel. No desktop, no
keyboard, no mouse, no fiddling: just the race.

## 🚀 Not just a port

Running a PC sim on a credit-card computer is half the job. The other half is
making it **feel like a console**, and that meant real changes to the game
itself:

- 🎮 **Pad-first menus, rebuilt.** Track, car, laps, opponents, weather and
  time of day on one Race screen; press **Start** and you're on the grid.
- 👤 **Player profiles.** Everyone gets their own driver, controls,
  settings, best laps and prize money, switched from the main menu; the
  console starts as the profile played last.
- ⌨️ **On-screen keyboard** for names and text, driven entirely by the pad.
- 🎥 **Console controls in the race:** Back flips between the cockpit and the
  chase cam, Start pauses.
- 🛞 **Wheels with force feedback** out of the box: Logitech, Thrustmaster and
  direct-drive bases.
- 🔌 **Appliance behaviour:** the Pi's power button shuts down cleanly, the
  system is read-only so pulling the plug can't hurt it, and the game's
  **Downloads** screen fetches any of its **75 tracks and 93 cars** over
  Ethernet, or all of them in one press (**Download all**, about 5 GB
  installed).

**And this is only the start.** Many more features and improvements are on
the way, along with more cheap single-board computers beyond the Pi 5. ⭐ Star
the repo to follow along.

> **Unofficial.** This project is not affiliated with, endorsed by, or
> supported by the Speed Dreams project. The game runs from a fork with
> the console's changes, [giltal/speed-dreams](https://github.com/giltal/speed-dreams)
> (branch `racesim`), written with the help of an AI assistant (Claude).
> Speed Dreams does not accept AI-assisted contributions, so please report
> problems here, not to Speed Dreams.

## 🔧 Under the hood

The OS is a minimal [Buildroot](https://buildroot.org/) image modelled on
[RetroArch-PI](https://github.com/giltal/RetroArch-PI)'s Raspberry Pi 4 build:
Raspberry Pi kernel, firmware boot straight into Linux, Mesa on KMS/GBM,
BusyBox init. Why this and not Raspberry Pi OS: [docs/os-decision.md](docs/os-decision.md).

| | |
|---|---|
| **Board** | Raspberry Pi 5, 2 GB (any Pi 5 works: both BCM2712 steppings' DTBs are on the card) |
| **Display** | HDMI (either port), resolution chosen in the game's options |
| **Graphics** | V3D 7.1 through Mesa; desktop OpenGL over EGL, no X11/Wayland |
| **Sound** | HDMI audio, or a USB sound card if one is plugged in (OpenAL Soft → ALSA) |
| **Controls** | USB keyboard, gamepads (Xbox, PS3/4/5), wheels with force feedback: Logitech G25/G27/G29/G920/G923, Thrustmaster, and generic USB-PID wheels and direct-drive bases (Moza, Simagic, Cammus, ...) |
| **Power** | The Pi 5's power button: press to shut down cleanly, press again to start |
| **Storage** | One microSD card, 8 GB or more (16 GB recommended; the image is about 1.6 GB, 140 MB compressed). The root filesystem is **read-only**: pulling the plug cannot damage it. Settings and downloaded cars and tracks live on `/data`, which grows into the rest of the card on the first boot |
| **Network** | Ethernet (DHCP), for the game's Downloads screen; the clock is set over the network (NTP). No Wi-Fi yet, and no remote login |

## Menus

Made for a game pad (no keyboard or mouse needed):

- **Profile** (main menu): the Guest (the default) or a player profile. Each
  profile has its own settings, controls, best laps per track, last races
  and prize money. Switching profile restarts the game (a few seconds).
- **Race**: mode (Quick Race / Practice), track, car, laps, opponents, AI
  skill, grid place, time of day and weather on one screen, then Start.
  Championships and the other modes: the "All modes" button.
  X on a row customizes it: the car's set-up, or the race options. The
  pad's Start starts the race from any row.
- **In a race**: Back / Select (Xbox "View", PlayStation Share) switches
  between the in-car and chase views; Start opens the race menu.
- **Shut Down** (main menu): switches the Pi off, after a yes / no.
- **On-screen keyboard**: A on any text box opens it (D-pad to a key, A to
  type, X to delete, B to cancel).

Details: [docs/menus.md](docs/menus.md).

## Card layout

| Partition | Type | Contents |
|---|---|---|
| p1 | FAT32, 64 MiB | `config.txt`, `cmdline.txt`, kernel, DTBs, overlays |
| p2 | ext4, read-only, 1 GiB | the system and Speed Dreams, with its base car and track (Jarama) |
| p3 | ext4, 512 MiB, then the rest of the card | `/data`: game settings and results, downloaded cars and tracks, Mesa shader cache, logs |

## Building

WSL2 (Ubuntu) on Windows, as for RetroArch-PI; it shares the download cache
`~/bpi/dl`. First build: a few hours.

```bash
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh            # full image
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh defconfig  # re-apply defconfig
DEV=1 wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh      # + SSH
FULL=1 wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh     # + every car and track built in (6 GiB root)
```

Boards: `BOARD=rpi5` is the default and the only one so far. A new board
needs `buildroot-external/configs/<board>_racesim_defconfig` and
`buildroot-external/board/<board>/`; then `BOARD=<board> build.sh` builds it
in its own output directory and puts the image in `firmware/<board>/`.

The image lands in `firmware/rpi5/sdcard.img.xz`. Flash it with Raspberry Pi
Imager ("Use custom"), Etcher or Rufus. Details and bring-up steps:
[docs/bringup.md](docs/bringup.md). Before an image is released:
[docs/release-test.md](docs/release-test.md).

## Changing the game

The game's code lives in the fork, not here:
[giltal/speed-dreams](https://github.com/giltal/speed-dreams), branch
`racesim` = upstream tag `v2.4.2` plus one commit per change
(`git log v2.4.2..racesim`), and the console's menu screens in
`racesim/data/menu/`. The image builds the commit pinned in
`buildroot-external/package/speed-dreams/speed-dreams.mk`.

1. Clone the fork next to this project (`../speed-dreams`) and copy
   `local.mk.example` to `local.mk`: the build now takes the game from that
   checkout.
2. Edit there, then `wsl bash scripts/build.sh speed-dreams-rebuild` (the
   game alone) and `scripts/push-to-pi.sh` to try it on a DEV board, or a
   full `build.sh` for a new image.
3. When it works: commit and push in the fork, set `SPEED_DREAMS_VERSION`
   in `speed-dreams.mk` to the new commit, replace the tarball's line in
   `speed-dreams.hash`, and delete `local.mk` (then
   `build.sh speed-dreams-dirclean` once, to switch sources).

## Layout

```
buildroot-external/
  configs/rpi5_racesim_defconfig   the image
  external.mk                      desktop GL without X11 (two Buildroot adjustments)
  package/speed-dreams/            the game from the fork (pinned commit; see "Changing the
                                   game") + the official 2.4.2 base data, with the fork's menu
                                   screens installed over the data's; FreeSOLID build; player 1
                                   defaults to a pad, force feedback at 250 %
                                   (human-gamepad-defaults.sed)
  package/speed-dreams-assets/     every extra car and track (the catalogue of the game's
                                   Downloads screen, about 3.4 GB), FULL=1 images only
                                   (board/rpi5/full.fragment); assets.list and the .hash
                                   are generated by scripts/update-sd-assets.py; the zips are
                                   kept in assets/speed-dreams-assets/ (not in git), which
                                   ~/bpi/dl/speed-dreams-assets links to
  package/plib/                    plib 1.8.5, static, no X11 (patches 0001, 0002)
  package/glu/                     Mesa GLU over libglvnd's libOpenGL
  package/racesim-tools/           powerkeyd, libglarb (built from tools/)
  board/rpi5/                      config.txt, cmdline.txt, EEPROM config, kernel fragment,
                                   genimage.cfg, post-build checks, rootfs overlay, dev.fragment;
                                   patches/: mesa3d (headless GBM), sdl2 0001 (keyboards and
                                   mice found and hot-plugged without udev)
tools/                             powerkeyd.c; glarb.c + glarb-stubs.S: the ARB/NV GL
                                   extension functions libOpenGL does not export; vpad.c: a
                                   virtual Xbox pad (uinput) for testing the menus over SSH
                                   on a DEV image (not in the image: build it with the
                                   toolchain, copy it to /data, modprobe uinput)
tools/bench/                       graphics benchmarks on a DEV image: a real 8-car race, a per-frame
                                   log from the game, CPU/GPU load (results: docs/performance.md)
scripts/build.sh                   build in WSL; awake-build.ps1 [-Dev] [-Clean] keeps Windows awake meanwhile;
                                   push-to-pi.sh copies rebuilt files to a running DEV image over SSH;
                                   copy-card-data.ps1 reads a card's /data partition on Windows;
                                   update-sd-assets.py refreshes the cars and tracks list;
                                   check-image.sh and release-test.sh: the release test
                                   (docs/release-test.md)
docs/                              os-decision.md, bringup.md, menus.md (profiles, Race menu,
                                   on-screen keyboard), menu-redesign-analysis.md,
                                   performance.md (what each graphics option costs on the Pi),
                                   release-test.md (before publishing an image)
hardware/                          3D-printable cases (STEP, 3MF) and renders
local.mk.example                   build the game from a local checkout of the fork
```

Not in git: `firmware/` (built images; releases carry them) and `assets/`
(the downloaded cars and tracks, fetched again by the build).

## Licence

The build files here: GPL-2.0-or-later (see LICENSE). The game fork:
GPL-2.0-or-later, as Speed Dreams. Speed Dreams, Linux, Mesa, SDL2,
OpenAL Soft and the other packages are fetched from their upstreams and keep
their own licences (Speed Dreams' cars and tracks carry their own, mostly
Free Art / GPL / CC licences).

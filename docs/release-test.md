# Release test

What to check before an image is published as a GitHub release: the image
file itself, then a freshly flashed card on the Pi, from the first boot to
the whole catalogue downloaded and a race.

The release image has no SSH, so the card test runs on the **DEV image**
built from the same commits: it is the release image plus dropbear, strace
and this PC's SSH key, nothing else (`board/rpi5/dev.fragment`). The release
image itself is checked as a file (step 1).

Two scripts, both run in WSL:

- `scripts/check-image.sh`: what a built image carries, read from its root
  file system (no card).
- `scripts/release-test.sh <pi-address> fresh|full`: checks a running card
  over SSH. It compares what is installed with the server's catalogue
  (`https://www.speed-dreams.net/assets.json`, the game's default), so it
  needs the PC on the internet too.

Each prints one line per check (PASS / WARN / FAIL / INFO) and exits 1 if
any check failed.

## 1. Build and check both images

The release and DEV images share one output dir, so check each right after
its build:

```bash
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/check-image.sh
DEV=1 wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/build.sh
DEV=1 wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/check-image.sh
```

`check-image.sh` checks:

- HTTPS (OpenSSL, CA certificates), NTP, DHCP on Ethernet, and the tools
  that grow `/data` on the first boot;
- the game is v2.4.2-racesim.5 or later;
- no SSH or strace in a release (and SSH in a DEV image);
- one car and one track built in (every one with `FULL=1`).

## 2. Flash and first boot

1. Flash `firmware/rpi5/sdcard-dev.img.xz` to a card of 8 GB or more (16 GB
   recommended), with Raspberry Pi Imager or balenaEtcher. Use a card
   without the old `/data` on it: the test is of a first boot.
2. Plug in Ethernet, a game pad (or the wheel) and the TV, then power on.
3. On the TV:
   - it boots straight into the game's main menu;
   - the main menu shows Race, Profile: Guest, Options, Credits,
     Downloads, Shut Down.
4. Find the Pi's address on the router (DHCP leases), then:

```bash
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/release-test.sh <pi-address> fresh
```

Expect it to show:

- `/data` grown to the end of the card, with the file system filling it;
- no storage errors and no under-voltage in the kernel log;
- Ethernet, DNS, the clock (NTP) and the CA certificates;
- the game running, with no error exits and no crash in its log;
- one car and one track built in.

## 3. Download everything

On the TV:

1. Downloads → All types, All categories → **Download all**.
2. The status line above the buttons counts up: "Downloading N of M: name
   %". It takes a while (about 3.4 GB at the network's speed).
3. At the end it says "Downloads finished (M)", or how many failed.
4. If some failed, press **Download all** again: it retries only those.
5. Leave the Downloads screen with Back.

Then:

```bash
wsl bash /mnt/c/RaspberryPI_Projects/RPI5_RaceSimulator/scripts/release-test.sh <pi-address> full
```

On top of the `fresh` checks, expect:

- every car and track of the catalogue installed, at its revision;
- every profile linked to the shared downloads;
- no zips left in `tmp/`, and room left on `/data`;
- no install errors in the game log. Failed transfers are only a warning:
  they are the network, and a second press retries them.

## 4. Play (on the TV)

- **Race:** a downloaded track with a downloaded car, a few laps; the pad
  drives, Start pauses, Back changes the view.
- **Profile:**
  - create a profile (on-screen keyboard), which restarts the game into it;
  - Driver & controls: change a row, open Controls, come back, Back.
    Reopen it: the changes are kept;
  - its Records show the race just driven (a race in the profile);
  - create a second profile: it has every downloaded car and track too
    (downloads are shared). Delete it: the `full` test must still find the
    whole catalogue.
- **Power cycle** (Shut Down from the main menu, then the power button):
  - the Pi powers off cleanly;
  - it boots again into the same profile.

After the power cycle, run the `full` test once more: the downloads, the
profile and the logs must have survived it.

## 5. Publish

Only when steps 1 to 4 pass:

1. Push the fork and its tag.
2. Pin the fork commit in `package/speed-dreams/speed-dreams.mk` and
   `speed-dreams.hash`.
3. Push this repo.
4. Publish `firmware/rpi5/sdcard.img.xz` with its `.md5` as a GitHub
   release.

## Last run

| Date | Images | Result |
|---|---|---|
| 2026-12-09 | DEV image of fork v2.4.2-racesim.5, 16 GB card | `fresh`: pass. `full`: found the downloads installed per profile (the Guest and other profiles could not see them). Fixed in v2.4.2-racesim.6 (shared downloads), applied over SSH: `full` 0 failed, 1 warning (one transfer failed and was retried); a new profile saw everything, and deleting it kept it all. |

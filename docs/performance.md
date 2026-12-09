# Graphics options: performance on the Pi 5

Measured on the night of 8–9 December 2026. Hardware: a Raspberry Pi 5 (2 GB) on the
DEV image, game built from the fork with the benchmark hooks (see "How it
was measured"). Output: 1080p on HDMI at **50 Hz**, the TV's preferred mode.
The SoC stayed at 2.4 GHz and peaked at 54 °C, so there was no throttling.

## The short version

- **Racing in the pack was limited by the CPU, not by graphics, and that is
  now fixed.** With all eight cars together (the first ~30 s), the game's
  main thread was at 100 % of one core: about 40 ms per frame, so
  **~25 FPS**. Profiling showed the AI drivers and the physics take only
  ~1 ms of that (so spreading them over the other cores would not help).
  The rest was the cost of draw calls: the track and cars went to the
  driver one vertex at a time, and each car was ~900 separate pieces. The
  fork now compiles the models into display lists and merges each car's
  pieces: **the pack runs at a steady 50 FPS (the display's cap) with the
  main thread at ~6 ms per frame, in the chase and in the in-car view, the
  picture unchanged** (see "Where the pack's frame time went" below).
- **Once the cars spread out, the game holds 50 FPS** (the display's
  refresh rate; vsync can't be turned off on this display path), with spare
  room on both the CPU (~12 ms) and the GPU (~6 ms).
- **Free upgrades:** smoke, skid marks, anisotropic filtering, larger
  textures. None of them costs a measurable frame.
- **The sky dome and the in-car mirror are affordable now.** Before the
  draw-call fixes the mirror cost ~10 FPS and the sky dome half the in-car
  frame rate; now both hold 50 FPS, even together in the pack (see
  "The sky dome after the fixes").
- **Avoid:** multi-texturing (5 FPS at the start: something in it is broken here),
  and **MSAA, which stops the game from starting a race at all** on this
  display path.

## Recommendations

| Option (menu) | Now | Recommend | Why |
|---|---|---|---|
| Smoke (Graphics) | 0 | **300** (the game's default) | No measurable cost |
| Skid marks (Graphics) | 0 | **20** (the game's default) | No measurable cost |
| Anisotropic filtering (OpenGL) | 0 | **2** | Sharper road far ahead; +2.5 ms GPU, but the GPU has room |
| Max texture size (OpenGL) | 1024 | 2048 or 4096 | No cost measured; memory use not measured (2 GB board) |
| Rear-view mirror, in-car | on | on | Cost ~10 FPS before the draw-call fixes; with them the in-car view holds 50 FPS with the mirror |
| Sky dome distance (Graphics) | 0 | **20000** (a real sky with sun and clouds) | Since the draw-call fixes: 50 FPS chase and in-car; +3.5 ms GPU chase, +5 ms in-car (16 of 20 ms) |
| Multi-texturing (OpenGL) | off | **keep off** | ~190 ms CPU per frame at the start: needs investigating |
| Multi-sampling / MSAA (OpenGL) | off | **keep off; hide it** | The game can't create its display with MSAA (2 or 4×) and crashes at race start |
| Car LOD factor, visibility, background landscape, cloud layers | as is | as is | No measurable difference |
| Texture compression | on | keep on | Off costs +2.8 ms GPU with nothing to show for it |

Before the draw-call fixes, the first recommended set together (smoke 300,
skid 20, anisotropic 2, mirror off) measured the same as the baseline: 50 FPS chase and in-car once
spread out, ~25 FPS in the pack (table below).

**Applied:** smoke 300, skid marks 20, anisotropic filtering 2 and the sky
dome at 20 km are the image's defaults ("Now" is what the data package
ships). They are listed in
`buildroot-external/package/speed-dreams/graphics-defaults.list`, which
`racesim-defaults` reads:
- **At build time** it sets them in the game's installed defaults. The Guest
  copies those on its first start, and a new profile copies the Guest.
- **At every start** (`racesim-session`, before the game) it applies each
  default once to the settings already on `/data`, the Guest's and every
  profile's. A setting is changed only if it still has the value the
  default replaces, so a value the player chose stays. What has been
  applied is recorded in `/data/home/.speed-dreams-2/racesim-defaults.done`,
  so a player who turns an option back off keeps it off. A card updated
  to a new image gets the new defaults this way. To change a default
  later, add a line with the new value and the value it replaces.

## Results

Two phases of the same race, measured separately:
- **Start:** simulation time 0–30 s, the pack together.
- **Open:** 35–100 s, the cars spread out.

Columns:
- **FPS:** average frames per second.
- **1% low:** the frame rate of the slowest 1 % of frames (stutter).
- **main ms:** CPU time of the game's main thread per frame.
- **GPU ms:** GPU render time per frame.

With vsync capping the open phase at 50 FPS, the per-frame times are
what show the cost of an option. Chase camera unless stated.

| Setting | Start: FPS | Start: main ms | Start: GPU ms | Open: FPS | Open: 1% low | Open: main ms | Open: GPU ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Baseline (6 runs, mean) | 25.1 | 39.6 | 8.9 | 51.0 | 43.3 | 12.0 | 5.7 |
| Smoke 300 (default 0) | 25.0 | 39.8 | 9.3 | 50.8 | 41.1 | 12.2 | 5.9 |
| Skid marks 20 (default 0) | 24.9 | 40.0 | 9.1 | 50.9 | 40.9 | 12.2 | 5.8 |
| Sky dome 12 km | 24.6 | 39.8 | 12.6 | 44.6 | 24.9 | 20.2 | 9.8 |
| Sky dome 20 km | 23.3 | 42.6 | 12.7 | 43.6 | 24.5 | 20.9 | 9.8 |
| Sky dome 20 km, 3 cloud layers | 22.8 | 43.3 | 12.3 | 42.5 | 23.8 | 21.9 | 9.6 |
| Sky dome 20 km, static time of day | 24.0 | 41.0 | 12.3 | 43.1 | 24.9 | 21.1 | 9.6 |
| Background landscape off | 24.7 | 40.3 | 9.1 | 50.9 | 41.8 | 12.5 | 5.9 |
| Visibility 4000 | 25.1 | 39.8 | 9.0 | 50.9 | 41.6 | 12.4 | 5.8 |
| Visibility 12000 | 23.6 | 42.4 | 9.0 | 50.8 | 39.6 | 12.8 | 5.8 |
| Car LOD factor 0.5 | 25.4 | 39.4 | 8.6 | 51.1 | 46.6 | 11.1 | 5.5 |
| Car LOD factor 2 | 25.5 | 38.9 | 8.8 | 51.1 | 47.9 | 11.2 | 5.5 |
| Max texture size 2048 | 24.5 | 40.6 | 9.0 | 50.9 | 41.0 | 12.3 | 5.8 |
| Max texture size 4096 | 25.1 | 39.7 | 8.9 | 51.0 | 42.4 | 12.1 | 5.8 |
| Texture compression off | 24.9 | 39.7 | 11.7 | 50.9 | 41.6 | 12.2 | 7.1 |
| Anisotropic filtering 2 | 23.3 | 42.8 | 12.1 | 51.0 | 46.4 | 12.5 | 8.3 |
| Anisotropic filtering 2 (repeat) | 25.0 | 39.5 | 12.0 | 51.1 | 45.7 | 11.7 | 8.2 |
| Multi-texturing on | 5.5 | 177.1 | 12.6 | 47.1 | 23.6 | 18.3 | 7.1 |
| Multi-texturing on (repeat) | 5.0 | 192.6 | 12.9 | 44.4 | 14.1 | 19.1 | 7.1 |
| In-car view, mirror on | 22.9 | 43.1 | 13.4 | 42.4 | 25.9 | 20.7 | 10.5 |
| In-car view, mirror on (repeat) | 24.7 | 39.8 | 13.2 | 37.4 | 25.8 | 24.2 | 10.8 |
| In-car view, mirror off | 26.3 | 37.3 | 12.6 | 51.1 | 47.1 | 10.7 | 9.4 |
| In-car view, sky dome 20 km | 20.6 | 47.0 | 18.7 | 26.2 | 16.5 | 37.7 | 16.2 |
| Rain heavy, density 20 | 25.7 | 38.7 | 8.6 | 37.1 | 28.1 | 26.9 | 6.9 |
| Rain heavy, density 60 | 24.8 | 39.9 | 8.6 | 36.0 | 26.2 | 27.9 | 7.0 |
| Rain heavy, density 100 | 25.5 | 38.9 | 8.5 | 37.1 | 28.0 | 27.0 | 6.9 |
| Night | 28.0 | 35.0 | 9.0 | 28.4 | 25.9 | 35.2 | 9.1 |
| Recommended set, chase | 24.4 | 40.3 | 12.0 | 51.1 | 48.2 | 12.0 | 8.2 |
| Recommended set, in-car (no mirror) | 25.8 | 38.1 | 15.1 | 51.1 | 46.5 | 10.9 | 11.3 |

Run-to-run noise (6 baseline runs, spread over the night): start FPS ±0.7,
main ms ±0.9; open FPS ±0.1, main ms ±0.5, GPU ms ±0.1. Differences smaller
than about 1 FPS / 1 ms are noise.

Rain and night are race conditions chosen in the Race menu, not options,
but they are expensive:
- **Rain:** ~37 FPS once the cars spread out, whatever the precipitation
  density. The cost is on the CPU, not in drawing the drops.
- **Night:** ~28 FPS throughout, also on the CPU.

## What the options look like

Screenshots taken at about the same moment of the race. The cars are not
in exactly the same place each time.

| Baseline | Sky dome 20 km |
|---|---|
| ![baseline](images/perf/base.jpg) | ![sky dome](images/perf/skydome20k.jpg) |
| **Anisotropic filtering 2** (road markings stay sharp far ahead) | |
| ![anisotropic](images/perf/aniso2.jpg) | |
| **In-car, mirror on** (the strip at the top) | **In-car, mirror off** |
| ![in-car](images/perf/incar.jpg) | ![in-car, no mirror](images/perf/incar-nomirror.jpg) |

## Problems found

1. **MSAA crashes the game.** With "multi-sampling" on, at 2, 4 or 8
   samples, the window has no OpenGL context. The game dies at race start
   ("ssgInit called without a valid OpenGL context"). The KMS/GBM display
   path offers no multisampled framebuffer. Also, `screen.xml` stores
   "multi-sampling samples" as a string, so the game always asks for 8.
   Turning this on from the Options menu would leave the console unable to
   race until `/data` is reset. The fork should ignore MSAA on KMSDRM or
   hide the option. Antialiasing could come back later through an
   offscreen multisampled buffer.
2. **Multi-texturing costs ~190 ms of main-thread CPU per frame** with the
   pack in view (5 FPS), and ~18 ms once spread out. It is not a one-off
   shader compile: a second run with a warm cache is as slow. Worth a
   profile: it is what turns on the cars' reflections.
3. **The pack was CPU-bound** at ~40 ms per frame on one core: fixed by
   display lists and merging the cars' parts, now ~6 ms. Speed Dreams 2.4
   runs the simulation, the AI drivers and the renderer on one thread, but
   moving the AI to other cores would not have helped: see the profile
   below.
4. **The display runs at 50 Hz.** HDMI picked 1920×1080 at 50 Hz. A 60 Hz
   mode would raise the cap once the cars spread out (there is headroom),
   but not in the pack.

5. **A kernel oops once, as the game exited** (in-car run without display
   lists): a NULL dereference in `drm_atomic_helper_cleanup_planes`, called
   from `vc4_atomic_commit_tail`, while the framebuffer was removed. The
   game process hung and only a sysrq reboot cleared it. It happened once
   in ~40 runs; the log is in `/data/bench/oops-*.txt` on the DEV Pi.

## Where the pack's frame time went

Profile of one frame with the pack in view (sim 0–30 s, chase camera,
timers in the fork, each a mean per frame):

| Part of the frame | ms |
|---|---:|
| AI drivers (all 8 cars, run at 50 Hz) | 0.4 |
| Physics (500 Hz, all cars) | 0.6 |
| Sound, menus | 0.0 |
| Buffer swap | 0.8 |
| 3D view: car updates | 0.2 |
| 3D view: sky | 0.0 |
| **3D view: scene cull and draw (`ssgCullAndDraw`)** | **38.3** |
| 3D view: dashboard and board | 0.4 |

So moving the opponents to other cores could save ~1 ms out of 41. The
cost was drawing: the AC models' parts (`cgrVtxTable`) were sent to the
driver one vertex at a time with `glBegin`/`glVertex` every frame, and
Mesa's per-call overhead on the Cortex-A76 is what took 38 ms.

The fork now compiles every model part whose geometry never changes into
an OpenGL display list right after the cars load
(`grMakeDisplayLists`, `cgrVtxTable::makeDisplayList`): 3347 parts in
0.07 s at Espie. Mesa turns each list into buffer objects, so a part is
then one draw call. Left out: car parts with several texture maps
(their reflections move each frame) and everything the renderer builds
itself (sky, brake discs, smoke, skid marks). `RACESIM_NO_DLIST=1` turns
it off for comparison.

| Run | Start: FPS | Start: 1% low | Start: main ms | Start: GPU ms | Open: FPS | Open: 1% low | Open: main ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| Chase, without (2 runs) | 24.2 | 19.2 | 41.3 | 9.0 | 50.9 | 43.6 | 12.4 |
| **Chase, with display lists (2 runs)** | **38.2** | **29.9** | **26.2** | 7.7 | **51.2** | **48.1** | **4.3** |
| In-car (mirror on), without | 23.8 | 18.4 | 41.3 | 13.5 | 43.6 | 26.6 | 19.8 |
| **In-car (mirror on), with display lists** | **35.4** | **27.1** | **28.0** | 12.4 | **48.3** | **38.8** | **14.4** |

Screenshots with and without match. In the pack ~25 ms was still spent on
the main thread, so it was profiled further.

### Mesa's GL thread: no gain

Mesa can move its own work to a second thread (`mesa_glthread=true`). It
was accepted (Mesa logs the override) but changed nothing: 39–41 FPS in
the pack, main thread ~24 ms, both with and without. Its thread used
almost no CPU: the work stayed on the main thread.

### Profile of the remaining 25 ms

`perf` (built from Buildroot for this, copied to `/data/bench`, not in the
image) sampled the main thread for 20 s with the pack in view:

| Where | Share |
|---|---:|
| Mesa (`libgallium`): per draw call (`v3d_write_uniforms` 15 %, `v3d_draw_vbo` 9 %, fixed-function program lookups ~8 %, vertex upload, state validation) | 67 % |
| The renderer and plib (scene culling ~6 %, drawing ~5 %) | 14 % |
| libc (mostly `memcpy` of vertex data) | 9 % |
| Kernel, GL dispatch | 5 % |
| Physics, AI drivers | 2 % |

So the cost was the **number of draw calls**, not the vertices. Hardware
breakpoints on Mesa's draw function counted **~4100 draw calls per frame**,
and a census of the scene found where they came from: each car had ~1100
leaves, ~900 of them plain triangle strips (~7300 for the field, never
compiled into display lists). The car loader runs plib's `ssgStripify`,
which first merges a car's ~3500 small parts and then cuts the result into
many short strips, each its own leaf.

### Merging the cars' parts

Simply not stripifying made it worse (17 FPS: ~3500 parts a car). Instead
the loader now merges the parts under each branch that look the same
(same state, culling and arrays) into one triangle list
(`grMergeParts` in `ssggraph/grloadac.cpp`), and drops the stripifier.
Branches stay, so the selectors and named parts (DRIVER, REARWING) work
as before. Each car goes from ~1100 leaves to ~230, all compiled into
display lists. `RACESIM_STRIPIFY=1` brings back the old loading.

| Run | Start: FPS | Start: 1% low | Start: main ms | Start: GPU ms | Open: FPS | Open: main ms |
|---|---:|---:|---:|---:|---:|---:|
| Chase, display lists, stripified (2 runs) | 37.1 | 17.1 | 25.3 | 7.6 | 51.2 | 3.9 |
| **Chase, display lists, merged (4 runs)** | **50.9** | **42.9** | **5.7** | 6.1 | **51.2** | **3.5** |
| In-car (mirror on), display lists, stripified | 35.4 | 27.1 | 28.0 | 12.4 | 48.3 | 14.4 |
| **In-car (mirror on), display lists, merged** | **51.0** | **49.3** | **6.3** | 10.8 | **51.1** | **4.4** |

The cars look the same (checked side by side). The main thread now needs
~6 ms of each 20 ms frame with the pack in view, and the GPU ~6 ms
(in-car ~11 ms). That leaves room for 60 Hz and for the options that were
too expensive before (the sky dome, measured below). One run
had a single 363 ms stall at sim 20 s; an earlier build had one too
(268 ms), so it is not from these changes.

## The sky dome after the fixes

Measured again on the fork with merged car parts (v2.4.2-racesim.4), same
race; the original results are in the main table above.

| Run | Start: FPS | Start: 1% low | Start: main ms | Start: GPU ms | Open: FPS | Open: 1% low | Open: main ms | Open: GPU ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Baseline (no sky dome) | 51.1 | 49.4 | 5.8 | 6.3 | 51.2 | 48.5 | 3.6 | 5.1 |
| Sky dome 12 km | 51.1 | 49.3 | 6.4 | 9.7 | 51.1 | 48.2 | 6.8 | 8.6 |
| Sky dome 20 km (2 runs) | 51.1 | 49.3 | 6.5 | 9.6 | 50.9 | 36.7 | 7.0 | 8.6 |
| Sky dome 20 km, 3 cloud layers | 51.0 | 49.4 | 6.8 | 9.5 | 51.1 | 48.4 | 7.0 | 8.4 |
| Sky dome 20 km, static time of day | 51.1 | 49.2 | 6.7 | 9.6 | 51.1 | 47.3 | 7.1 | 8.4 |
| In-car, mirror on, no sky dome | 51.0 | 49.4 | 6.3 | 10.9 | 51.1 | 48.0 | 4.6 | 9.5 |
| In-car, mirror on, sky dome 20 km | 51.0 | 47.0 | 10.5 | 16.2 | 51.0 | 48.3 | 10.4 | 14.7 |

- **Every sky dome setting holds 50 FPS now**, in the chase and in-car
  view, with the pack in view and spread out. Before the fixes it cost
  ~7 FPS in the chase view and half the in-car frame rate.
- It costs **~3.5 ms of GPU per frame** in the chase view (6 → 9.6 ms of
  20) and ~1–3 ms of main thread. Cloud layers and the static time of day
  make no difference.
- **In-car with the mirror is the tightest case:** the GPU at ~16 ms of
  the 20 ms a frame has at 50 Hz, and the 1% low dips to 47 FPS. A 60 Hz
  mode would not hold there (16.7 ms a frame).
- One of the two 20 km runs had a single 416 ms stall once the cars had
  spread out (hence its 1% low); the same kind of stall shows up now and
  then without the sky dome too.

## How it was measured

- **The race:** a real race, not a demo. Eight AI cars (simplix, dandroid
  and shadow drivers) at Espie, 10 laps, in the afternoon with scarce
  clouds, with the normal display. The camera is on Giulia Fontana, last
  on the grid, so the pack is in view. It's the game's own Quick Race,
  started with `speed-dreams-2 -s quickrace`. Each run quits by itself at
  100 s of simulation time.
- **The frame log:** the fork's renderer writes one line per frame when
  `RACESIM_FPSLOG` is set (`ssggraph/grmain.cpp`): the monotonic clock
  and the simulation time. `RACESIM_BENCH_END` quits at a set simulation
  time. `RACESIM_SWAP_INTERVAL` asks for a swap interval, but the KMSDRM
  path still waits for vsync.
- **The frame profile:** `RACESIM_SIMLOG` logs the AI and physics time per
  frame (`standardgame/racesituation.cpp`), `RACESIM_FRAMEPROF` the 3D
  view, sound, menus and swap (`racerunningmenus.cpp`), and the frame log
  also splits the 3D view into cars, sky, scene and board.
- **The windows:** both phases are measured by simulation time, so every
  run covers the same stretch of the race. The simulation runs in real
  time whatever the frame rate.
- **Once a second, alongside:** SoC temperature, CPU clock, per-core load,
  the V3D's render time (`gpu_stats`), and the game's main-thread CPU time.
- **One option at a time**, from the settings the image ships with. The
  baseline was repeated through the night to catch drift.

The tools are in `tools/bench/`:
- **`bench.sh`** (on the Pi):
  - `setup` backs up the Guest's settings, installs the race, and swaps the
    session script for an idle one with a bind mount (a reboot undoes it).
  - `reset`, `set` and `add` change settings, `env` sets a variable for
    the game; `run` runs one race.
  - `teardown` restores everything.
- **`batch.sh`** (on the build machine) runs a plan file of settings, one
  race each.
- **`analyze.py`** prints the summary for any window.
- **`bench-race.xml`** is the race.

```bash
scp tools/bench/{bench.sh,bench-session.sh,bench-race.xml} root@<pi>:/data/bench/   # or ssh ... 'cat >'
ssh root@<pi> /data/bench/bench.sh setup
wsl bash tools/bench/batch.sh <pi> plan.txt results/      # plan line: smoke300 | graph.xml 'smoke value' 300
python tools/bench/analyze.py --from 0 --to 30 results/*.csv     # the start
python tools/bench/analyze.py --from 35 --to 100 results/*.csv   # spread out
ssh root@<pi> /data/bench/bench.sh teardown
```

# Menu redesign and profiles: what the existing code offers

This is a read-only analysis of Speed Dreams 2.4.2 as patched here (patches 0001–0015). No code has been changed.

Paths are relative to `output/build/speed-dreams-2.4.2/src`. In the tables below, `rs/` means `modules/userinterface/legacymenu/racescreens/`, `cs/` means `.../legacymenu/confscreens/`, `sg/` means `modules/racing/standardgame/` and `td/` means `libs/tgfdata/`.

## 1. Today's flow

```
Main menu ─ Race ─> raceselectmenu (Practice / Quick race / Championship ...)
          │            └─ selectRaceman + configureRace(true)
          │                 └─ RE_STATE_CONFIG ─> RmRacemanMenu  (the "set-up" screen)
          │                        ├─ Configure ─> RmConfigRunState state machine:
          │                        │     track select ─> drivers select ─> race params ─> back
          │                        ├─ Players ─> playerconfig
          │                        └─ Start ─> LmRaceEngine().startNewRace()
          └─ Configure ─> playerconfig (human players: name, car, skill, controls)
```

- The steps in the Configure chain come from `<section name="Configuration">` in each race manager XML, for example `config/raceman/quickrace.xml`.
- The game uses the user's copy of that XML in the local dir. The installed copy only seeds it on first run.
- After a race, the engine returns to `RE_STATE_CONFIG`, which calls `LegacyMenu::onRaceConfiguring()` (`legacymenu.cpp:276`). That opens `RmRacemanMenu()` again.

## 2. What can be reused

### Reuse as-is (data layer, no screens)

| Piece | API | Use in the new flow |
|---|---|---|
| Race managers | `GfRaceManagers::self()->getRaceManagersWithType()`, `getEventTrack/setEventTrack` | Race type choice (Practice / Quick / Championship) |
| Race | `GfRace` (`td/race.h`): `getParameters(session)`, `getSupportedFeatures()`, competitor calls, `acceptsCarCategory`, `setFocusedCompetitor`, `store()`, `setDirty()` | Holds everything the new screen edits |
| Tracks | `GfTracks::self()`: `getCategoryIds`, `getTracksInCategory`, `getFirstUsableTrack(cat, id, ±1, true)`, outline/preview file names | Track picker |
| Cars | `GfCars::self()`: `getCategoryIds/Names`, `getCarsInCategory`; `GfDriver::setCar`; `GfDriverSkin::getCarPreviewFileName` | Car picker |
| Drivers | `GfDrivers::self()` (robots, at least 5 per category), human entries | Filling the opponent grid |
| Engine entry | `LmRaceEngine().selectRaceman(rm)` → `configureRace(false)` → edit `GfRace` → `setDirty()` → `startNewRace()` | The new Start button |

**Required: mark the race dirty before starting.** Track changes and competitor-list changes set the dirty flag. Editing `GfRace::Parameters` or calling `GfDriver::setCar` does not. `ReStartNewRace` (`sg/raceinit.cpp:184`) stores and writes the config only when the race is dirty. Without `pRace->setDirty()`, a changed lap count or car would be ignored.

### Reuse as a whole screen

- **`RmGarageMenu`** (`rs/garagemenu.cpp`), opened with `runMenu(GfRace*, GfDriver*)`.
  - Provides a car category combo, a model combo, a skin combo, a spec sheet and a car preview.
  - It is already a self-contained class that can be opened from anywhere. It is the natural "Car" step.
  - **Existing bug at :196-203:** `nCurCatIndex` is the index in the full category list, but the combo only holds the accepted categories. So when a race excludes some categories, the wrong category is pre-selected. Fix this while adopting the screen.
- **`CarSetupMenu`** (`rs/carsetupmenu.cpp`), opened with `initialize(prev, race, driver)` + `runMenu()`.
  - Optional "Tune car" step. It needs the track to be chosen first.

### Reuse with adaptation

- **Track select** (`rs/trackselect.cpp`, `RmTrackSelect(tRmTrackSelect*)`).
  - It works with any `prevScreen`/`nextScreen` handles.
  - Its `tRmTrackSelect` argument must stay alive, because the screen keeps the pointer.
  - On selection it calls `setEventTrack(0, track)`.
  - The logic is small enough (about 60 lines of `GfTracks` calls) to rewrite inline if the new design wants a different layout, such as a big preview with left/right browsing.
- **Race parameters** (`rs/raceparamsmenu.cpp`, `RmRaceParamsMenu(tRmRaceParam*)`).
  - Same pattern as track select. It writes into `GfRace::Parameters`.
  - Copy two pieces of its logic:
    - **The option mask (:526-555).** It reads `bfOptions` from the XML `Options` list and drops some options at runtime:
      - time of day and clouds without a sky dome;
      - display mode when a human is racing;
      - duration without `RM_FEATURE_TIMEDSESSION`;
      - rain without `RM_FEATURE_WETTRACK`.
    - **The laps/distance checks in `rmrpValidate` (:443-501).**
- **Driver select** (`rs/driverselect.cpp`).
  - The screen is tied to the old chain: static globals, and it is only called from `raceconfigstate.cpp`.
  - Two parts are worth lifting:
    - the category/type filters;
    - the human car-category substitution (:645-663), which picks a valid car when the human's car is not allowed in the race.
  - For "pick a car, AI fills the grid", the new screen only needs the substitution plus `appendCompetitor` for robots.
- **Player config** (`cs/playerconfig.cpp`).
  - Players live in `drivers/human/human.xml` (`Robots/index/<n>`: name, car, race number, colours, skill). Per-player prefs and controls live in `preferences.xml`.
  - Add, copy, delete and save are already written (:549, :587, :661, :874).
  - This becomes the basis of the profile editor, covering name, skill and controls.

### Replace

- **`raceconfigstate.cpp`** (the XML-driven Configure state machine). The new Race screen does its job directly.
- **`RmRacemanMenu`** as the hub. Repoint `LegacyMenu::onRaceConfiguring()` to the new screen. That one hook covers both entering the race flow and returning to it after a race.
- **Main menu "Configure" button.** It moves into the profile screen.

## 3. Proposed new Race flow on top of this

```
Main menu (shows current profile; Guest by default)
 ├─ Profile ─> select / create / edit (name, skill, controls)
 └─ Race ─> one screen, left/right on each row (fits the pad selector-arrow handling from patch 0011):
        Mode     [Practice | Quick race | Championship]   -> selectRaceman + configureRace(false)
        Track    [< category / track >]  + preview         -> setEventTrack(0, t)
        Car      [< category / model >]  + preview, "More..." -> RmGarageMenu
        Laps / time, Opponents, Time of day, Weather, Rain  -> GfRace::Parameters (masked as in raceparamsmenu)
        [Tune car] -> CarSetupMenu     [START] -> setDirty(); startNewRace()
```

Championship is multi-event: each event has its own track, and progress is resumed from a results file. It can keep the old screens for its track list at first, and use the one-screen flow only for Practice and Quick race.

## 4. Profiles: what exists and what is missing

**Exists**
- Multiple human players in `human.xml`, each with its own controls and prefs.
- `--localdir <dir>` (`-lc`, `libs/tgf/application.cpp:110`) selects the whole user dir.
- `GfFileSetup()` seeds an empty dir with all default files.
- `GfApplication::restart()` re-execs the game.
- `downloadsmenu.cpp:1279` already reloads cars, tracks, race managers and drivers at runtime.

**Missing**
- Track records, winnings and statistics are not stored anywhere. There is no career mode, money or best-lap database.
- The only persistent data is one XML file per race under `results/<raceman>/`. It holds the rank, best lap, top speed, points and so on for every car.
- Championship standings match drivers by display name only.

**Shared today by all human players** (this matters for isolation):
- car setups in `drivers/human/cars/<car>/<track>.xml`;
- results;
- race manager configs;
- `graph.xml`, `sound.xml` and `screen.xml`.

### Options

| | How | Pros | Cons |
|---|---|---|---|
| **A. Local dir per profile** | `/data/home/.speed-dreams-2/profiles/<id>/`. Selecting a profile writes `current_profile` and restarts with `--localdir`, or the default-dir lookup reads that file. Guest is the default profile. | Full isolation (setups, results, championships, controls) with almost no engine changes; new profiles seeded by `GfFileSetup` | Restart on switch (a few seconds); downloads, generated robots and screen/sound settings are duplicated unless shared through symlinks or a split "shared dir" (`asset.cpp:92`, `cars.cpp:171`, `tracks.cpp:207`) |
| **B. Profile = human player index** | Selected profile becomes the human entry in the race | No restart | Setups, results and graph settings stay shared; per-profile paths must be added in `rthumandriver.cpp:528-541`, `carsetupmenu.cpp`, `raceresults.cpp:71` |
| **C. Stats store** (needed with A or B) | New `stats.xml` per profile: best lap per track+car, races, wins, podiums, points, winnings (computed from finishing position). Updated at race end in or after `ReUpdateStandings` (`sg/raceresults.cpp:127`, called from `racemain.cpp:1134/1140`). The human car is identified by `_modName == "human"`. | Exact, cheap, independent of the name-keyed results | New code (the only real new subsystem) |

**Recommendation: A + C.**
- Use A for isolation. Share the asset folders through symlinks so the 3 GB of tracks and cars are not copied per profile.
- Use C for records and winnings.
- **Guest** is a normal profile directory that the game starts in by default. It can be marked "no stats saved", or reset on boot.
- A hot switch without restarting is possible, but riskier. It would need `GfSetLocalDir` + `GfFileSetup` + the reload sequence + resetting `StandardGame::race()` and the graphics module. Do it later if the restart feels too slow on the Pi.

## 5. Open points to check before implementing

- Running `configureRace(false)` and then `startNewRace()` without ever entering `RE_STATE_CONFIG` has not been tested.
- Restart time on the Pi 5 with a profile switch (exec, then reload of the assets catalogue).
- Whether the OSG graphics module caches `graph.xml` across a profile switch (only relevant for a hot switch).

# Menus: profiles, the Race menu, the on-screen keyboard

The fork's commit "menus: player profiles, one-screen race menu, on-screen
keyboard" ([giltal/speed-dreams](https://github.com/giltal/speed-dreams),
branch `racesim`) and the XML screens in the fork's `racesim/data/menu/`
(installed over the game's own by the `SPEED_DREAMS_INSTALL_MENUS` hook).
The design notes behind it are in [menu-redesign-analysis.md](menu-redesign-analysis.md).

## Main menu

Race · Profile: *name* · Options · Credits · Downloads · Shut Down

The driver and its controls belong to the profile: they are on the Profile
screen (Driver & controls), not in the main menu (v2.4.2-racesim.5).

**Shut Down** (and B on the main menu, and "Shut Down" in the race's pause
menu) asks "Shut down the simulator?", with No highlighted. On Yes:

1. the game leaves the flag file `/run/racesim/poweroff` (named by
   `RACESIM_POWEROFF_FLAG`);
2. it quits normally, saving its settings;
3. `racesim-session` sees the flag, shows "Shutting down..." and runs
   `poweroff`, as the Pi's power button does.

Press the power button to start it again.

## Player profiles

- The **Guest** is the user settings dir `/data/home/.speed-dreams-2/`, as
  before. The game starts as the Guest the first time.
- A profile is a settings dir of its own:
  `/data/home/.speed-dreams-2/profiles/p<n>/`. When you create one, it gets
  copies of the Guest's screen, sound, graphics, simulation and AI skill
  settings, and the Guest's controls. After that it changes on its own.
- Choosing a profile restarts the game with `--localdir <its dir>`
  (`GfApplication::setRestartOption` + `restart()`).
- **The game starts as the profile played last.** Choosing a profile writes
  its id to `/data/home/.speed-dreams-2/profiles/last` (`GfProfiles::setLast`;
  an empty line for the Guest). Started with no `--localdir`, the game reads
  it (`GfApplication::parseOptions`) and opens that profile's dir. A missing
  or deleted profile falls back to the Guest.
- The Profile screen lets you:
  - choose a profile;
  - create a new one (up to 8; the name is typed on the on-screen keyboard);
  - rename or delete the current one (deleting asks first, then goes back
    to the Guest);
  - see its Records;
  - set its driver and controls (Driver & controls, below).
- **Downloaded cars and tracks are shared** by every profile
  (v2.4.2-racesim.6). They live in the Guest's dir; a profile's `cars/` and
  `tracks/` are links to it (`../../cars`, `../../tracks`), made when the
  profile is created. `racesim-session` moves what an older profile
  downloaded into the Guest's dir and links it. Deleting a profile removes
  its links, never the downloads (`portability::rmdir_r` does not follow
  links).
- Names can be up to 16 letters, digits, spaces and `- _ .`. Names are not
  case-sensitive and must be unique. "Guest" is reserved.

### The driver (Driver & controls)

Each profile has one driver: entry 1 of its own `drivers/human/human.xml`
and `preferences.xml`, named after the profile. The screen
(`drivermenu.xml`, in `profilemenu.cpp`) has one row per setting, which the
D-pad's left / right change:

- **Nationality:** the country codes of the upstream player screen, with
  the flag (`data/img/flags/4x3png/`) next to the row.
- **Skill level:** Arcade to Pro (the driving aids).
- **Gear change:** Automatic, Sequential (paddles), Grid (a button per gear)
  or H shifter.
- **Auto reverse:** only with automatic gears (greyed out otherwise).
- **Racing number:** 1 to 99.
- **Pit stops:** none to 5.

Then **Controls** (the game's controls screen, for this driver). **Back**
saves everything, the controls too. The name is the profile's: rename it on
the Profile screen.

The upstream player screen is no longer reachable from the menus: its list
of players, New / Copy / Delete, name box and WebServer login (online
results, Pro level only) do not fit one driver per profile.

### Records and prize money

Each profile keeps its records in `profile.xml` in its own dir.

**When a session is recorded.** The race engine records every session in
which the player drove (`ReRecordProfileSession`):

- at the end of the session;
- when it is restarted;
- when it is abandoned.

**What is kept:**

- totals: laps, distance, sessions, races, wins, podiums, winnings;
- for each track: races, wins, best position, and the best lap with the car
  and date;
- the best lap with each car on that track;
- the last 20 races: date, track, car, position (DNF if not finished),
  cars, prize and best lap.

**The Guest keeps no records.**

**Prize money.** Only races the player finished, against at least one
other car, pay a prize. The prize is
1000 × place share × field × length × skill, rounded to 10:

| Factor | Value |
|---|---|
| place share | P1 1, P2 .6, P3 .4, P4 .3, P5 .2, P6 .15, P7 .1, after .05 |
| field | 0.3 + 0.07 × opponents (counts up to 10 opponents) |
| length | laps / 5, kept between 0.4 and 3 |
| skill | arcade .3, semi-beginner .45, beginner .6, amateur .8, semi-pro 1, pro 1.3 |

## The Race menu

All the race settings are on one screen (`racesetupmenu.cpp`). Each row is a
choice that the D-pad's left / right (or A) changes:

- **Mode:** Quick Race or Practice.
- **Track type, Track:** the outline and the length are shown on the right.
- **Car class, Car:** the preview, power and mass are shown on the right.
- **Laps:** 1 to 50.
- **Opponents:** 0 to 19, from the AI drivers of the player's car class.
- **AI skill:** the game's global AI level; it is per profile.
- **Start:** back, middle or pole position, or a random place.
- **Time of day.**
- **Weather:** dry or rain, where the track and the graphics allow it.

**X customizes the highlighted row** (a pad's X; Insert on a keyboard):

- on Car class / Car (or the Setup button): the car's set-up for this track
  (gears, suspension, wings, ...);
- on the Garage button: the garage (livery);
- on any other row: the race options screen. It has laps, distance,
  duration, time of day, clouds and rain, and Next comes back here.

**Start (the pad's Start button) starts the race** from any row: no need
to go down to the Start button first. On every other screen Start is still
Escape (back), and in a race it opens the race menu.

A hint under the car preview says both ("X: customize the row, Start: race").

**In a race, the pad's Back / Select** (Xbox "View", PlayStation Share /
Create) switches between the in-car and chase views, like a wheel's face
button. The pad drives with its sticks and triggers only, so no driving
control is lost.

At the bottom are these buttons:

- Back;
- All modes (championships, endurance, online and the other modes, with
  their own set-up screens);
- Garage (livery);
- Setup (the car's set-up for this track);
- **Start**, which is highlighted on entry.

The settings are saved where the old screens saved them:

- the track, car, laps and weather in `config/raceman/<mode>.xml`;
- the mode, the number of opponents and the grid place in
  `config/raceman/extra/racesetup.xml`.

Both files are per profile.

## On-screen keyboard

`GfuiTextEntry()` in tgfclient (`guikeyboard.cpp`, `keyboardmenu.xml`)
works like this:

- With a game pad, pressing A on any text box in any screen opens it. This
  covers the player name, network addresses, and number boxes, which the
  D-pad's left / right still step.
- **Keys:** digits, letters, `' , . - _ @ : / + * # ! ? &`, Caps, Space,
  Delete, Clear, Cancel, OK.
- The first letter is a capital when the text starts empty.
- **Pad buttons:** D-pad to a key, A to type it, X to delete, B to cancel.
- **A real keyboard works too:** Enter is OK, Escape is Cancel.
- On OK, the text goes into the box. The screen then takes it as if it had
  been typed (its "focus lost" call-back).
- The Profile screen uses it for names: it refuses a bad name and shows why.

## Testing on the Pi

Running on the hardware since 2026-12-08 (DEV image built from the fork,
v2.4.2-racesim.1). The main menu shows Profile and Shut Down.

Checked:

- **Switching profile:** the game restarts cleanly into the new profile
  under `racesim-session`, and starts in it again after a power cycle
  (v2.4.2-racesim.5).
- **Driver & controls:** the driver screen and its controls save
  (v2.4.2-racesim.5).
- **Pad Start in the Race menu** starts the race from any row, and **pad
  Back in a race** toggles the in-car / chase views; Start in a race still
  opens the race menu, and resumes it (v2.4.2-racesim.2, checked with a
  virtual Xbox pad over SSH).

Not yet checked:

- **Deleting the current profile:** is its dir really removed, or does the
  shutdown write settings back into it?
- **Race menu:**
  - the pad's movement between rows;
  - X on the car and track rows (an 8BitDo pad's X may be labelled
    differently: it is the Xbox-layout X, PlayStation square);
  - the race starting from it;
  - coming back to it after the results.
- **Records:** that sessions are recorded, and the prize amounts.
- **On-screen keyboard:**
  - its layout on the TV;
  - text going back into a text box (other than the profile names).
- **Fonts:** that the row texts fit their widths.
- **Shut Down:** the Pi powers off (and the settings and records are kept).

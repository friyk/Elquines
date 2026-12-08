# Elquines

An AutoHotkey v1.1 farming bot for MapleStory SEA, with a **class dropdown**: one app, many
classes. It reads your position from the minimap, runs a lap across the map's floors, uses
skills on their cooldowns, places summons at set spots, and sounds alarms for runes and
Violetta. It isn't tied to one map: you calibrate the positions for whichever map you farm.
Keys are sent through the Interception keyboard driver.

## Classes

Run **`Elquines.ahk`** and pick your class in the dropdown at the top of the window.

| Class | Class settings file | Status |
|---|---|---|
| Lethe | `Lethe.ini` | Ready |
| Ice/Lightning | `IceLightning.ini` | Ready |

Every class shares the same core: the window, Settings, map and floors, dot finding, summon
placement, alarms and timers all live in `lib/Core.ahk`, so a fix or new feature there
reaches every class at once. A class only adds its own skills and lap
(`classes/<Class>.ahk`).

Settings are split in two files, both included in the repo and ready to use: pick the class
and press Start, or change anything with the **Settings** and **Map** buttons first.

| File | Holds | Used by |
|---|---|---|
| `General.ini` | Keyboard ID, your Start/Pause hotkeys, arrow keys, **Sol Janus** (key, cooldown, 3 spots), the **map** (ends, edges, lap end, drop spot, floors), pet / random key / pop-ups, EXP items, Advanced (timing, screen search, alarms, limits) | Every class: set it once |
| `<Class>.ini` | The class's own keys (Teleport, main attack, Origin, its skills and buffs), start keys, extra skills, their cooldowns, and the class's own map spots | That class only |

Hover over a setting in the Settings window to see which file it's in. The app remembers which
class you picked (`Elquines.ini`).

Most of this README applies to every class. Lethe is used for the examples; see
[Ice/Lightning](#icelightning) for what's different there, and
[Adding a class](#adding-a-class) to add one.

> **Warning:** Using a bot breaks MapleStory's Terms of Service. Accounts that use it can be
> banned. The Interception driver does **not** make it undetectable. Use at your own risk.

---

## Contents

- [Classes](#classes)
- [Features](#features)
- [Requirements](#requirements)
- [Files](#files)
- [Installation](#installation)
- [Calibration](#calibration)
- [What one lap does](#what-one-lap-does)
- [Ice/Lightning](#icelightning)
- [Controls](#controls)
- [Alarms](#alarms)
- [Settings reference](#settings-reference)
- [Making an .exe](#making-an-exe)
- [Updating](#updating)
- [Versions](#versions)
- [Adding a class](#adding-a-class)
- [Troubleshooting](#troubleshooting)
- [Credits](#credits)

---

## Features

**Main window**
- Pick the **class** and **keyboard** from dropdowns; the class is remembered.
- A status tag shows **STOPPED / RUNNING / PAUSED**.
- Start, Pause, Settings, Map and Reload buttons, with the hotkeys shown on them.
- **Map panel** (opens inside the main window): a picture of your minimap with every map
  position drawn on it. Pick a line and drag it, click its spot, or nudge it with the arrow
  keys; pick Sol Janus 1, 2 or 3 and click where it goes; or stand there in the game and press
  **Top floor = here**, **Bottom floor = here** or **Selected = here**. Changes are saved and
  used straight away.

**Movement**
- Finds your character by its **yellow minimap dot**, with automatic match loosening and an
  **F9 "teach my dot"** tool if your minimap looks different.
- Walks a lap you set up per map: across the top, **down a drop column to the bottom floor**,
  and back up, using Teleport (Shift) to move and change floors. Works on maps with several
  floors you can teleport between.
- **Attacks between teleports** when climbing or dropping, so a held arrow key never blocks
  skills.
- Floors set by standing on them (**Top floor Y / Bottom floor Y**). The order doesn't matter,
  and older swapped settings are corrected automatically.
- **Doesn't stand still when a floor is out of reach**: if a teleport down doesn't get
  anywhere, it drops normally (**Down + Jump**); if that fails, or going up doesn't work, it
  walks a little to either side until a teleport works (or it walks off a ledge).
- Safety limits so it can't get stuck walking or teleporting forever.

**Skills**
- **Impel** (main attack, E) on every step.
- **Origin** (B) at start, then whenever it's off cooldown.
- **Summons** (R): pressed 3 times, about 0.6 s apart, on start (2 s after Origin) and again 2 s after every resume. The bot lets go of the movement keys first: a single quick tap was often lost while the character was still in Origin's animation, walking or teleporting. If R still comes too early after Origin, raise Skills → *Wait before start keys*.
- **Extra skills**: up to 6 named skills on their own cooldowns (default: Q and W every 20 s,
  A and S every 60 s), used as soon as they're ready.
- **Sol Janus** placed at **3 exact spots** (X and Y) **on the way**: when the lap passes a
  spot, the bot stops, lines up and casts it, then carries on. Spots the lap doesn't pass are
  visited at the end of the lap. A "Last placement" box shows how each one landed.
- Optional pet feeding, anti-idle random key and EXP items (all off by default).

**Safety and alarms**
- **Rune alarm**, **Violetta alarm**, and auto-pause when a light-blue marker appears on the
  minimap (see [Alarms](#alarms)).
- Polo / Frito / Especia pop-ups are closed automatically.
- Alarms and pop-up closing only act **while the bot is running and not paused**.
- Pausing stops key presses only. Settings, the live dot readout and the tests keep working.

**Settings window**
- Every setting in tabs, with hover help on each one.
- **Set** buttons capture a key press; **Here** buttons fill in your current minimap position.
- Live "Your dot" readout that says what the bot would do from where you stand.
- **F10 / F11** in-game tests: one jump up / one drop down, showing Y before and after.
- Checks values before saving, and shows "(not saved yet)" when you've changed something.
- Everything is stored in `.ini` files (`General.ini` for what every class shares, plus the
  class's own), so changes don't need recompiling.

---

## Requirements

- Windows 10 or 11
- [AutoHotkey **v1.1**](https://www.autohotkey.com/) (not v2)
- The Interception keyboard driver (installer included, needs admin and a reboot)
- MapleStory in **Windowed or Borderless** mode, with the minimap in the top-left corner

---

## Files

```
Elquines/
├─ Elquines.ahk               the app: run this
├─ General.ini                settings every class shares: keyboard, Sol Janus, map...
├─ Lethe.ini                  Lethe's own keys, skills and cooldowns
├─ IceLightning.ini           Ice/Lightning's own keys, skills, buffs and spots
├─ lib/Core.ahk               everything shared by all classes
├─ classes/
│  ├─ Lethe.ahk               Lethe's labels, defaults and lap
│  └─ IceLightning.ahk        Ice/Lightning's skills, buffs and lap
├─ Monitor.exe                finds your keyboard's ID
├─ README.md
├─ Assets/Lib/                Interception wrapper DLLs (needed)
├─ media/                     pictures the bot searches for, and alarm sounds
└─ setup/
   ├─ Unblocker.ps1           removes Windows' "downloaded file" block
   └─ Interception/           driver installer and licences
```

| In `media/` | What it is |
|---|---|
| `meMSEA.png` | Your yellow minimap dot |
| `runeMSEA.png` | Rune marker (minimap) |
| `violetta.png` | Violetta |
| `npcMSEA.png` | Light-blue minimap marker |
| `Polo.png`, `frito.png`, `Especia.png` | Pop-ups to close |
| `alarm.mp3`, `violettaalarm.mp3` | Alarm sounds |

Not in the repo:
- `DSFx64Runtime.msi`, a Microsoft runtime the driver sometimes needs. Get it from Microsoft,
  or from whoever gave you the bot, and put it in `setup/`.
- Created when you use the app: `Elquines.ini` (which class you picked), `mydot.bmp` (your
  dot, from F9, shared by all classes), and copies of the pictures in `Assets/`.

---

## Installation

1. Get the files: on GitHub, **Code → Download ZIP** and unzip it, or `git clone` the repo.
   Put the folder somewhere you can write to, e.g. `C:\Elquines`. Any folder name works;
   avoid `Program Files`. Already set up elsewhere? Copy your `mydot.bmp` (if you made one)
   into the new folder, and your own `General.ini` / `Lethe.ini` / `IceLightning.ini` if they
   differ from the ones in the repo.
2. Install **AutoHotkey v1.1**.
3. Right-click `setup\Unblocker.ps1` → **Run with PowerShell**.
4. Right-click `setup\Interception\command line installer\Install.bat` → **Run as administrator**.
   If it fails, install `DSFx64Runtime.msi` first and try again. **Reboot.**
5. Run `Monitor.exe`, tick each keyboard, press a few keys, and note the **ID** that shows
   them. Close Monitor.
6. Double-click **`Elquines.ahk`**. In the window, pick your **Class** and your **Keyboard**
   ID (1–10). The settings files are already there; adjust them with **Map** and
   **Settings** (see [Calibration](#calibration)). The map and Sol Janus spots are shared, so
   you only calibrate them once for every class.

---

## Calibration

### Map panel (easiest)

Click **Map >>** in the main window. The window widens to show the Map panel: a picture of
your minimap taken from the game, with every position drawn on it, and a list of the values
on the left. The panel finds the minimap's map area by its light rounded frame, whatever size
it is on this map, and blows it up to fill the panel. If it can't find the frame (e.g. a game
window covers it), it shows the whole minimap search area (Advanced tab) instead.

- **Coloured vertical lines**: left end, right end, lap end, drop spot, and the class's own
  skill spots. Each end has its **edge** with it: a thin red line with shading, **Edge gap**
  (20 by default) further out. If your dot goes past an edge, the bot steps back in a little.
  The edge moves with its end; change the gap on the Settings Map tab.
- **Blue horizontal lines**: top floor and bottom floor.
- **Numbered circles**: Sol Janus 1, 2 and 3.

To move a **line**: select it, either in the list or by clicking it on the picture. Then drag
it, click where it should go, or use the **arrow keys** (Left / Right for vertical lines,
Up / Down for floors; hold **Shift** to move 5 at a time). **Esc** deselects.

To move a **Sol Janus**: press **1**, **2** or **3** under the picture (or pick it in the
list), then click where that Sol Janus should go. You can drag it or use the arrow keys too.

Or stand there in the game: the panel shows **your dot** (a yellow ring on the picture, and
"Your dot: X, Y" under it) whenever the game is in front. Then press **Top floor = here** or
**Bottom floor = here**, or select anything and press **Selected = here**.

Every change is **saved and used straight away**, even while the bot runs. No Save or Reload
needed. **Undo changes** puts back what everything was when you opened the panel. To retake the picture (e.g. after moving the camera or your character),
or after changing maps, press **F12** or **New picture**: it finds the minimap again and
refits the picture. MapleStory must be open in Windowed or Borderless mode with
the minimap visible.

### Settings window

Click **Settings** in the bot window. After changing anything, press **Save & Reload**.

#### Map tab
1. Click into the game and come back. **Your dot** should show X and Y.
   - "Not found": in the game, put your mouse on your yellow minimap dot and press **F9**.
2. Stand on the **top floor**, come back, and press **Here** next to **Top floor Y**.
3. Stand on the **bottom floor** and press **Here** next to **Bottom floor Y**.
4. Stand at each turn-around point and press **Here**: Left end, Right end, Lap end. The
   edges sit **Edge gap** (20 by default) outside the ends.
5. Stand at the middle column where it should go down, and press **Here** next to **Drop spot**:
   each lap walks right from the left end to here, then goes down to the bottom floor. Pick a
   spot where every floor below can be reached (teleport down, or a normal drop).
6. **Lap end**: where the bot stops walking back left after the right end. The next lap
   starts there (Origin if it's ready), then heads left again. Put it about where the lap
   should turn around, e.g. near the middle of the map.
7. Optional check: in the game, **F10** jumps up once and **F11** drops down once.

#### Summons tab
For each of the 3 Sol Janus spots, stand exactly where it should go and press **Here** next
to **both** its X and Y. **Reach sideways / Reach up / down** (20 / 30) say how close the lap
must pass for the bot to stop and place it on the way.

#### Keys tab
- **Impel** = E, **Origin** = B.
- **Jump** = Alt (MapleStory's default). Used to drop down normally when the floor below is
  too far to teleport to. Set it to your jump key, or `none`.
- **Sol Janus**: press **Set**, then your Sol Janus key. It's "none" until you do, and no
  summons are placed without it.
- Any key set to `none` isn't used.

#### Skills tab
- **Summons** = R, pressed on start and on resume.
- **Wait before start keys** = 2 (seconds).
- **Extra skills**: name, key and cooldown for each.

#### Cooldowns tab
Set **Origin** and **Sol Janus** to their real cooldowns.

---

## What one lap does

On start: wait 2 s → **Origin** → wait → **R** 2 s later. Then each lap:

1. Origin, if it's ready.
2. Walk left to the **left end**, attacking (climbs on the way).
3. Walk right to the **Drop spot** and teleport down to the **bottom floor**, attacking between
   teleports (or drop normally where a teleport can't reach).
4. Walk to the **right end**, climbing back up on the way.
5. Walk back left to the **lap end**.
6. Any **Sol Janus** spot the lap didn't pass: go there and place it. Then repeat.

**Sol Janus**, when it's ready, is placed **on the way**: whenever the lap passes one of its 3
spots (within Reach, Summons tab), the bot stops, lines up, casts it and carries on. Q / W / A / S
are used whenever they're off cooldown.

---

## Ice/Lightning

Pick **Ice/Lightning** in the class dropdown. It uses the same window, Settings, calibration
tools, alarms and controls as Lethe. What's different:

**Default keys** (change them on the Keys tab):

| Key | Skill | Used |
|---|---|---|
| Q | Main attack | Every step |
| R | Orb | While walking, every 5 s |
| W | Thunder | From the bottom floor at the Thunder spot |
| D | Elquines / Thunder Sphere (summons) | At the summon / Snow spot on the left |
| A | Snow | At the summon / Snow spot on the left |
| PgDn | Shower | From the upper platform at the Shower spot |
| F | Ice Age | From the platform on the way back |
| B | Origin | At the start of a lap, when ready |
| 9 | Sol Janus (shared, `General.ini`) | At the 3 Sol Janus spots (Summons tab), on the way |
| 2 / 1 | Spider / Seren | On a timer |
| T | Blizzard | On a timer |

Pet food and the random anti-idle key are shared settings (`General.ini`) and off ("none") by
default; set them on the Keys tab if you want them.

Infinity is a passive now, so the bot doesn't press it.

**Extra map spots:** Summon / Snow spot, Thunder spot (instead of Drop spot), Shower spot and
Ice Age spot. Set them in the Map panel, or stand at each and press **Here**.

**One lap:** Origin → walk to the left end → D summons and Snow → Thunder from the bottom floor
→ Shower from the platform → right end → Ice Age on the way back → lap end → any Sol Janus spot
it didn't pass. Sol Janus is placed on the way, like Lethe. Each skill only runs when it's off
cooldown; buffs run on their own timers. After going to a Sol Janus spot at the end of a lap,
it drops back to the bottom floor.

---

## Controls

| Key / control | Action |
|---|---|
| **Class** dropdown | Switch class. The app restarts with that class's settings (stops the bot if running). |
| **Keyboard** dropdown | Which keyboard the bot types with (1–10) |
| **F7** / Start | Start the bot. It brings MapleStory to the front first. While running, Start resumes a pause. |
| **F8** / Pause | Pause or resume (the start keys, e.g. R, are pressed again after resuming) |

Starting or resuming always brings MapleStory to the front, since the bot's keys go to the window in front. If the Elquines window (with the Map panel open, say) is over the minimap, it moves out of the way, so the bot can see your dot.
| Settings | Open the Settings window for the current class |
| Map >> / << Map | Open or close the Map panel: move the map positions on a picture of your minimap |
| Reload | Restart the app (stops the bot) |
| Alarms | Turn the alarms on or off |
| EXP items, 30m / 15m | Use EXP items, and the 2x coupon timer |

The status tag at the top right shows **STOPPED**, **RUNNING** or **PAUSED**.

While the Settings window is open: **F9** learns your dot, **F10 / F11** test a jump or drop.
While the Map panel is open: **F12** retakes the minimap picture. With a line or Sol Janus
selected and the Elquines window in front, the **arrow keys** move it (**Shift** = 5 at a
time) and **Esc** deselects. They're read by the Elquines window itself, not as hotkeys, so
they never get in the way of the keys the bot presses (they're ignored while the bot runs;
dragging still works).

The start and pause keys can be changed on the **General** tab.

---

## Alarms

All alarms are off while the bot is stopped or paused. The **Alarm** checkbox turns them off
completely.

**Alarm volume** (Settings → Advanced → Background checks): 0–100, default 100 (0 = silent).
Only the alarm sounds change, not the rest of the PC. **Test** next to it plays the rune alarm
at the number in the box, saved or not; press it again to stop.

| Alarm | Looks for | Where | How often | What happens |
|---|---|---|---|---|
| **Rune** | Purple rune marker (`runeMSEA.png`), matched with Advanced → *Rune match looseness* (30); its corners are ignored, since they show the minimap behind it | Minimap | Every 15 s | "Rune Spawned" notification + `alarm.mp3`. Doesn't pause or solve the rune. |
| **Violetta** | The lie detector ("find Violetta") pop-up: `violetta.png` is one of the white bullet points on its teal panel. The panel is shaded, so the ring's colour is the middle of the shades, matched with Advanced → *Violetta match looseness* (30) | **Whole screen** | Every 5 s; every 15 s after an alert | "Violetta alert" notification + `violettaalarm.mp3`. Doesn't pause. |
| **Light-blue marker** | Light-blue minimap marker (`npcMSEA.png`) | Minimap | Every 5 s | `alarm.mp3`, and pauses the bot (switch off with Advanced → *Pause on minimap marker* = 0) |

The "minimap" area is the top-left corner of the game window, 400 × 300 by default
(Advanced → *Minimap area width / height*).

---

## Settings reference

| Tab | What's there |
|---|---|
| **General** | Keyboard ID, start and pause hotkeys |
| **Keys** | Movement keys, Teleport, Jump, Impel, Origin, Sol Janus, pet, random key, close pop-ups, EXP items |
| **Skills** | Summons (start keys), waits before start and before R, extra skills (name, key, cooldown) |
| **Cooldowns** | Origin, Sol Janus, pet, random-key gap, EXP items |
| **Map** | Turn-around points and Edge gap, Drop spot, Top / Bottom floor Y, live dot readout, F9 / F10 / F11 |
| **Summons** | The 3 Sol Janus spots (X and Y), how close the lap must pass to place one on the way, allowed error, small-step settings |
| **Advanced** | Key timing, attack while climbing, screen and minimap search area, dot match looseness, alarm volume (with a Test button) and timings, safety limits |

Hover over any setting in the window for a one-line explanation and which file it's saved
in: `General.ini` (shared by every class) or the class's own (`Lethe.ini`,
`IceLightning.ini`). **Open in Notepad** opens both; after editing them, press Reload.

---

## Making an .exe

When it runs the way you want: right-click **`Elquines.ahk`** → **Compile Script** (or use
Ahk2Exe with the **v1.1 U64** base file). One `Elquines.exe` contains every class: the core,
the class files, the `media` pictures and the `.ini` files are packed into it, so those files
must be next to `Elquines.ahk` while compiling.

Keep `Elquines.exe` in the same folder: it needs `Assets/Lib` next to it, and it uses the same
settings files as the script (`General.ini`, `Lethe.ini`, `IceLightning.ini`). If one is
missing it puts back the copy packed inside it; it never overwrites existing settings.

---

## Updating

With git: `git pull` in the folder. If you've changed an `.ini` and the update changes it
too, git refuses the pull; keep your settings and still update with:

```
git stash
git pull
git stash pop
```

Without git: replace `Elquines.ahk` and the `lib` and `classes` folders (or just
`Elquines.exe`), and only take a new `.ini` if you want its settings. Keep `Elquines.ini` and
`mydot.bmp`. New settings fall back to sensible defaults if they're missing from your file.

Coming from an older version that kept everything in one file (`Settings.ini`, or a
`Lethe.ini` / `IceLightning.ini` from before v2.4)? Copy it over the class's file for the
class's own keys and skills. The shared settings (map, floors, Sol Janus, keyboard...) now come
from `General.ini`, so copy those values across into it, or set them again with **Map** and
**Settings**. (A setting missing from `General.ini` is still read from the class's file.)

---

## Versions

Releases are tagged on GitHub as **vX.Y**:

- **X** goes up when a class is added (v2 = Ice/Lightning joined Lethe, v3 = the next class...).
- **Y** goes up for everything else: UI tweaks, settings-file changes, repo layout, bug fixes.

The version you're running is shown in the main window's title. See the
[Releases](https://github.com/friyk/Elquines/releases) page for what changed in each.

---

## Adding a class

1. Copy `classes/Lethe.ahk` to `classes/<Id>.ahk` (e.g. `Bishop.ahk`) and rename its
   functions to `<Id>_Install`, `<Id>_Info` and `<Id>_Run`.
2. In `<Id>_Info()`: give the summon's name, whether to drop after placing it, any extra
   settings rows (see `classes/IceLightning.ahk` for skills, buffs and map spots), and renamed
   labels or different default keys.
3. In `<Id>_Run()`: write the lap, using the core's helpers (`WalkLeftTo`, `WalkRightTo`,
   `DropDown`, `ClimbUp`, `AttackStep`, `Cast`, `StartCooldown`...). Call `JanusLapStart()`
   at the start of each lap and `JanusLapEnd()` at its end: Sol Janus is then placed on the
   way. Optional:
   `<Id>_BeforeStart()` for buffs before Origin at start.
4. Add `<Id>.ini` next to `Elquines.ahk` with the class's own settings (start from a copy of
   `Lethe.ini`), and in `<Id>_Install()` change the file name to it. Shared settings (map,
   Sol Janus, keyboard...) already come from `General.ini`.
5. In `Elquines.ahk`, add it to the `Classes` list and `#Include` its file, and bump the
   version to the next whole number (see [Versions](#versions)).

Everything else (window, Settings, map, floors, alarms...) works for it automatically.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| "Your dot: Not found" | Minimap open, top-left, game Windowed/Borderless? Then press **F9** on your dot. |
| Dot found at "looseness 45+" | Check it's really you: Y should change when you change floors. If not, *Forget my dot*, then F9. |
| Never goes up or down / STUCK | Set **Top floor Y** and **Bottom floor Y** with Here, then **Save & Reload**. |
| F10 / F11 don't move you | Check Up / Down / Teleport keys, or set Advanced → *Quick tap hold* to 30–50. |
| Hotkeys do nothing while the game is focused | Run `Elquines.ahk` / `Elquines.exe` **as administrator**. Elquines shows a notice at start when it isn't. |
| F7 / F8 stopped working after using the Map panel (v2.5 / v2.6) | Fixed in v2.7: update with `git pull` |
| With the Map panel open, the bot ran (alarms worked) but the character did nothing, until Reload (v2.10 and older) | Fixed in v2.11: update with `git pull` |
| "failed to load" / "check failed" at start | Run `setup\Unblocker.ps1` (as admin), and check `Assets/Lib` is next to the script. |
| Changes don't take effect | Press **Save & Reload**. The dot box shows "(not saved yet)" if you forgot. |
| Bot pauses by itself | The light-blue minimap marker alarm. The notification says why; set *Pause on minimap marker* to 0 to only sound the alarm. |

---

## Credits

- [AutoHotkey](https://www.autohotkey.com/)
- [AutoHotInterception](https://github.com/evilC/AutoHotInterception) by evilC: the
  `ManualColdIntervention.dll` wrapper and `Monitor.exe` are renamed builds of it (MIT licence).
- [Interception](https://github.com/oblitum/Interception) by Francisco Lopes: the keyboard
  driver and `intervention.dll` (see `setup/Interception/licenses`).

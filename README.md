# Elquines

AutoHotkey v1.1 farming bots for MapleStory SEA, one script per class.
Each bot reads your position from the minimap, runs a lap across the map's floors, uses
skills on their cooldowns, places summons at set spots, and sounds alarms for runes and
Violetta. It isn't tied to one map: you calibrate the positions for whichever map you farm.
Keys are sent through the Interception keyboard driver.

## Classes

| Class | Script | Settings file | Status |
|---|---|---|---|
| Lethe | `Lethe.ahk` | `Lethe.ini` | Ready |
| Ice/Lightning | `IceLightning.ahk` | `IceLightning.ini` | Ready |

All classes share the same folder, driver files, pictures and setup. Each one keeps its **own
settings file**, named after the script, so you can calibrate them separately. More classes
will be added the same way, as `<Class>.ahk`.

Most of this README applies to every class. Lethe is used for the examples; see
[Ice/Lightning](#icelightning) for what's different there.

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
- [Troubleshooting](#troubleshooting)
- [Credits](#credits)

---

## Features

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
- Safety limits so it can't get stuck walking or teleporting forever.

**Skills**
- **Impel** (main attack, E) on every step.
- **Origin** (B) at start, then whenever it's off cooldown.
- **Summons** (R): pressed once on start (2 s after Origin) and again 2 s after every resume.
- **Extra skills**: up to 6 named skills on their own cooldowns (default: Q and W every 20 s,
  A and S every 60 s), used as soon as they're ready.
- **Sol Janus** placed at **3 exact spots** (X and Y), checked before casting; a
  "Last placement" box shows how each one landed.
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
- Everything is stored in the class's own `.ini` file, so changes don't need recompiling.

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
├─ Lethe.ahk                  the Lethe bot
├─ IceLightning.ahk           the Ice/Lightning bot
├─ Lethe.example.ini          default Lethe settings
├─ IceLightning.example.ini   default Ice/Lightning settings
├─ Monitor.exe            finds your keyboard's ID
├─ README.md
├─ Assets/Lib/            Interception wrapper DLLs (needed)
├─ media/                 pictures the bot searches for, and alarm sounds
└─ setup/
   ├─ Unblocker.ps1       removes Windows' "downloaded file" block
   └─ Interception/       driver installer and licences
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
- Created when you use a bot: `Lethe.ini` / `IceLightning.ini` (your settings, made from the
  example on first run), `mydot.bmp` (your dot, from F9, shared by all classes), and copies of
  the pictures in `Assets/`.

---

## Installation

1. Download the folder and put it somewhere you can write to, e.g. `C:\Elquines`.
   Any folder name works; avoid `Program Files`.
2. Install **AutoHotkey v1.1**.
3. Right-click `setup\Unblocker.ps1` → **Run with PowerShell**.
4. Right-click `setup\Interception\command line installer\Install.bat` → **Run as administrator**.
   If it fails, install `DSFx64Runtime.msi` first and try again. **Reboot.**
5. Run `Monitor.exe`, tick each keyboard, press a few keys, and note the **ID** that shows
   them. Close Monitor.
6. Double-click your class's script (`Lethe.ahk` or `IceLightning.ahk`). On first run it
   creates its settings file from the example. In the small window, pick your keyboard ID (1–10).

---

## Calibration

Click **Settings** in the bot window. After changing anything, press **Save & Reload**.

### Map tab
1. Click into the game and come back. **Your dot** should show X and Y.
   - "Not found": in the game, put your mouse on your yellow minimap dot and press **F9**.
2. Stand on the **top floor**, come back, and press **Here** next to **Top floor Y**.
3. Stand on the **bottom floor** and press **Here** next to **Bottom floor Y**.
4. Stand at each turn-around point and press **Here**: Left end, Left edge, Right end,
   Right edge, Lap end.
5. Stand at the middle column where it should go down, and press **Here** next to **Drop spot**.
6. Optional check: in the game, **F10** jumps up once and **F11** drops down once.

### Summons tab
For each of the 3 Sol Janus spots, stand exactly where it should go and press **Here** next
to **both** its X and Y.

### Keys tab
- **Impel** = E, **Origin** = B.
- **Sol Janus**: press **Set**, then your Sol Janus key. It's "none" until you do, and no
  summons are placed without it.
- Any key set to `none` isn't used.

### Skills tab
- **Summons** = R, pressed on start and on resume.
- **Wait before start keys** = 2 (seconds).
- **Extra skills**: name, key and cooldown for each.

### Cooldowns tab
Set **Origin** and **Sol Janus** to their real cooldowns.

---

## What one lap does

On start: wait 2 s → **Origin** → wait → **R** 2 s later. Then each lap:

1. Origin, if it's ready.
2. Walk left to the **left end**, attacking (climbs on the way).
3. **Sol Janus spot 1**, when Sol Janus is ready.
4. Walk right to the **Drop spot** and teleport down to the **bottom floor**, attacking between
   teleports.
5. **Sol Janus spot 2**.
6. Walk to the **right end**, climbing back up on the way.
7. **Sol Janus spot 3**.
8. Walk back left to the **lap end**, and repeat.

Q / W / A / S are used whenever they're off cooldown.

---

## Ice/Lightning

`IceLightning.ahk` uses the same window, Settings, calibration tools, alarms and controls as
Lethe. What's different:

**Default keys** (change them on the Keys tab):

| Key | Skill | Used |
|---|---|---|
| Q | Main attack | Every step |
| R | Orb | While walking, every 5 s |
| W | Thunder | From the bottom floor at the Thunder spot |
| A / D | Snow / Spear | At the left skill spot |
| PgDn | Shower | From the upper platform at the Shower spot |
| F | Ice Age | From the platform on the way back |
| B | Origin | At the start of a lap, when ready |
| 9 | Janus | At the 3 summon spots (Summons tab) |
| 4 / 5 | Infinity / Infinity 2 | Taking turns, on a timer |
| 2 / 1 | Spider / Seren | On a timer |
| T | Blizzard | On a timer |
| , and Z | Pet food, random anti-idle key | On a timer |

**Extra Map tab spots:** Spear / Snow spot, Thunder spot, Shower spot and Ice Age spot. Stand
at each and press **Here**.

**One lap:** Origin → walk to the left end → Janus 1 → Spear and Snow → Thunder from the
bottom floor → Janus 2 → Shower from the platform → right end → Janus 3 → Ice Age on the way
back → lap end. Each skill only runs when it's off cooldown; buffs run on their own timers.

---

## Controls

| Key / button | Action |
|---|---|
| **F7** / Start | Start the bot |
| **F8** / Pause | Pause or resume (R is pressed again 2 s after resuming) |
| Reload | Restart the script (stops the bot) |
| Settings | Open the Settings window |
| KeyboardID 1–10 | Which keyboard the bot types with |
| Exp, 15m / 30m | Use EXP items, and the 2x coupon timer |
| Alarm | Turn the alarms on or off |

While the Settings window is open: **F9** learns your dot, **F10 / F11** test a jump or drop.

The start and pause keys can be changed on the **General** tab.

---

## Alarms

All alarms are off while the bot is stopped or paused. The **Alarm** checkbox turns them off
completely.

| Alarm | Looks for | Where | How often | What happens |
|---|---|---|---|---|
| **Rune** | Purple rune marker (`runeMSEA.png`) | Minimap | Every 15 s | "Rune Spawned" notification + `alarm.mp3`. Doesn't pause or solve the rune. |
| **Violetta** | Violetta (`violetta.png`) | **Whole screen** | Every 5 s; every 15 s after an alert | "Violetta alert" notification + `violettaalarm.mp3`. Doesn't pause. |
| **Light-blue marker** | Light-blue minimap marker (`npcMSEA.png`) | Minimap | Every 5 s | `alarm.mp3`, and pauses the bot (switch off with Advanced → *Pause on minimap marker* = 0) |

The "minimap" area is the top-left corner of the game window, 400 × 300 by default
(Advanced → *Minimap area width / height*).

---

## Settings reference

| Tab | What's there |
|---|---|
| **General** | Keyboard ID, setup name, start and pause hotkeys |
| **Keys** | Movement keys, Teleport, Impel, Origin, Sol Janus, pet, random key, close pop-ups, EXP items |
| **Skills** | Summons (start keys), waits before start and before R, extra skills (name, key, cooldown) |
| **Cooldowns** | Origin, Sol Janus, pet, random-key gap, EXP items |
| **Map** | Turn-around points, Drop spot, Top / Bottom floor Y, live dot readout, F9 / F10 / F11 |
| **Summons** | The 3 Sol Janus spots (X and Y), allowed error, small-step settings |
| **Advanced** | Key timing, attack while climbing, screen and minimap search area, dot match looseness, alarm timings, safety limits |

Hover over any setting in the window for a one-line explanation. All values live in
the class's settings file (`Lethe.ini`, `IceLightning.ini`), which you can also edit in
Notepad (then press Reload).

---

## Making an .exe

When it runs the way you want: right-click the class's script (e.g. `Lethe.ahk`) →
**Compile Script** (or use Ahk2Exe with the **v1.1 U64** base file). The `media` folder and
the class's `.example.ini` must be next to the script while compiling, because they're packed
into the .exe.

Keep the .exe (e.g. `Lethe.exe`) in the same folder: it needs `Assets/Lib` next to it, and it
uses the same settings file as the script (`Lethe.ini`). It never overwrites existing settings.

---

## Updating

Replace **only the class's script** (e.g. `Lethe.ahk` or `Lethe.exe`). Keep your own
settings file (`Lethe.ini`, `IceLightning.ini`) and `mydot.bmp`;
they hold your calibration. New settings fall back to sensible defaults if they're missing
from your file.

Coming from an older version that used one `Settings.ini`? Nothing to do: the first time a bot
starts without its own `.ini`, it copies `Settings.ini` to `Lethe.ini` / `IceLightning.ini`.
If you run both classes from one folder, check each class's settings afterwards, since both
start from that same file.

---

## Troubleshooting

| Problem | Fix |
|---|---|
| "Your dot: Not found" | Minimap open, top-left, game Windowed/Borderless? Then press **F9** on your dot. |
| Dot found at "looseness 45+" | Check it's really you: Y should change when you change floors. If not, *Forget my dot*, then F9. |
| Never goes up or down / STUCK | Set **Top floor Y** and **Bottom floor Y** with Here, then **Save & Reload**. |
| F10 / F11 don't move you | Check Up / Down / Teleport keys, or set Advanced → *Quick tap hold* to 30–50. |
| Hotkeys do nothing while the game is focused | Run the bot (e.g. `Lethe.ahk` / `Lethe.exe`) **as administrator**. |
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

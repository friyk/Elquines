; =====================================================================
;  Elquines core - shared by every class  (AutoHotkey v1.1)
;
;  Included by Elquines.ahk. Everything every class needs lives here:
;  the main window, Settings window, minimap dot, floors, walking,
;  summon placement, alarms, timers. A class file (classes\<Class>.ahk)
;  only adds its own skills, labels and lap. See classes\Lethe.ahk.
;
;  A class file provides (functions named <ClassId>_...):
;    _Install()     the .exe unpacks its <ClassId>.ini if it's missing
;    _Info()        summon name, extra settings rows, label/default overrides
;    _BeforeStart() optional: buffs etc. before Origin at start
;    _Run()         the lap, repeated forever
;
;  File layout:
;    1. Startup            - picks the class, loads settings, main window
;    2. Window buttons     - what each button / dropdown does
;    3. Start              - shared start sequence, then the class's lap
;    4. Movement helpers   - walk / jump / drop / cast / summons
;    5. Timers             - pet, random key, EXP items
;    6. Background checks  - pop-ups, rune and Violetta alarms
;    7. Settings           - list of settings, loader, Settings window
;    8. Library            - Interception wrapper, don't touch
; =====================================================================

; Which class? Picked in the main window, remembered in Elquines.ini.
global LauncherFile := A_ScriptDir "\Elquines.ini"
global ClassId := "", ClassDisplay := "", ClassOpt := {}
IniRead, ClassId, %LauncherFile%, General, Class, % Classes[1].id
for _, c in Classes
    if (c.id = ClassId)
        ClassDisplay := c.name
if (ClassDisplay = "")
    ClassId := Classes[1].id, ClassDisplay := Classes[1].name
ClassOpt := ClassFn("Info")

; Settings that are the same for every class (keyboard, hotkeys, Sol Janus,
; map, EXP items, alarms, Advanced) are in General.ini, shared by all classes.
; The class's own keys, skills and cooldowns are in Lethe.ini, IceLightning.ini...
; (see SettingFile() for the exact split).
global GeneralFile := A_ScriptDir "\General.ini"
global SettingsFile := A_ScriptDir "\" ClassId ".ini"
global K := {}, HK := {}, CD := {}, Tm := {}, Map := {}, Scr := {}, Chk := {}, Lim := {}
global Ready := {}
global meX := 0, meY := 0
global hid := 2, exps := false, doubleExp15 := false, alarmsOn := false
global MainHwnd := 0, SetHwnd := 0, LiveHwnd := 0, FieldHwnd := [], HelpByHwnd := {}
global lastDotX := "", lastDotY := "", DotStateHwnd := 0, OnTopHwnd := 0, TestHwnd := 0
global dotTolNow := "", botPaused := false, botRunning := false, testingMove := false
global Opt := {}, Extra := []
global lastPlacement := "", LiveHwnd2 := 0, PlaceHwnd := 0
global MapEd := {}, MapEdHwnd := 0, LastGameHwnd := 0

; =====================================================================
;  1. STARTUP
; =====================================================================
SetWorkingDir %A_ScriptDir%
FileCreateDir, %A_ScriptDir%\Assets
; General.ini and each class's file (Lethe.ini, IceLightning.ini...) come with
; the app, ready to use and edit (Settings / Map buttons). The .exe carries
; copies and puts one back if it's missing.
if (A_IsCompiled && !FileExist(GeneralFile))
    FileInstall, General.ini, %A_ScriptDir%\General.ini, 0
ClassFn("Install")
; Pictures/sounds (in the media folder) are packed into the .exe when
; compiled, and unpacked into Assets here.
FileInstall, media\meMSEA.png, %A_ScriptDir%\Assets\me.png, 1
FileInstall, media\runeMSEA.png, %A_ScriptDir%\Assets\rune.png, 1
FileInstall, media\violetta.png, %A_ScriptDir%\Assets\violetta.png, 1
FileInstall, media\violettaalarm.mp3, %A_ScriptDir%\Assets\violettaalarm.mp3, 1
FileInstall, media\alarm.mp3, %A_ScriptDir%\Assets\alarm.mp3, 1
FileInstall, media\Polo.png, %A_ScriptDir%\Assets\polo.png, 1
FileInstall, media\frito.png, %A_ScriptDir%\Assets\frito.png, 1
FileInstall, media\Especia.png, %A_ScriptDir%\Assets\Especia.png, 1
FileInstall, media\npcMSEA.png, %A_ScriptDir%\Assets\npc.png, 1
SetWorkingDir %A_ScriptDir%\Assets

LoadSettings()
global AHI := new ManualColdIntervention()

Hotkey, % HK.start, StartBot, T1 UseErrorLevel
if ErrorLevel
    MsgBox, 48, Settings problem, % "Start hotkey """ HK.start """ in the settings file isn't valid."
Hotkey, % HK.pause, TogglePause, T1 UseErrorLevel
if ErrorLevel
    MsgBox, 48, Settings problem, % "Pause hotkey """ HK.pause """ in the settings file isn't valid."
; Also catch Pause while the bot is holding Shift.
Hotkey, % "+" HK.pause, TogglePause, T1 UseErrorLevel

; ---- Main window ----
Gui, +AlwaysOnTop +HwndMainHwnd -MaximizeBox
Gui, Color, F7F8FA
Gui, Margin, 16, 14
Gui, Font, s14 Bold c111827, Segoe UI
Gui, Add, Text, xm ym w150, Elquines
Gui, Font, s9 Bold, Segoe UI
Gui, Add, Text, x+0 yp+6 w80 Right vStatusText, STOPPED
Gui, Font, s9 Norm c374151, Segoe UI
Gui, Add, Text, xm y+18 w64, Class
Gui, Add, DropDownList, x+4 yp-4 w162 vClassPick gOnPickClass, % ClassList()
Gui, Add, Text, xm y+12 w64, Keyboard
Gui, Add, DropDownList, x+4 yp-4 w162 vKbPick gOnPickKeyboard, 1|2|3|4|5|6|7|8|9|10
Gui, Font, s10 Bold, Segoe UI
Gui, Add, Button, xm y+16 w113 h34 gOnStart vStartBtn, % "Start   " HK.start
Gui, Add, Button, x+4 w113 h34 gOnPause vPauseBtn, % "Pause   " HK.pause
Gui, Font, s9 Norm, Segoe UI
Gui, Add, Button, xm y+6 w74 h28 gOnSettings, Settings
Gui, Add, Button, x+4 w74 h28 gOnMap, Map
Gui, Add, Button, x+4 w74 h28 gOnReload, Reload
Gui, Add, Checkbox, xm y+14 gOnAlarmToggle vAlarmBox Checked, Alarms
Gui, Add, Checkbox, xm y+10 gOnExpToggle vExpBox, EXP items
Gui, Add, DropDownList, x+8 yp-4 w64 gOnExpTimer vExpTimer, 30m||15m
GuiControl, ChooseString, ClassPick, % ClassDisplay
GuiControl, ChooseString, KbPick, % hid
Gui, Show, x25 y560 NoActivate AutoSize, % "Elquines " AppVersion " - " ClassDisplay
SetStatus("Stopped")

Gosub, OnAlarmToggle
CheckPopups()
return

; =====================================================================
;  2. WINDOW BUTTONS
; =====================================================================
OnStart:
    StartBot()
return

OnPause:
    TogglePause()
return

OnReload:
    Reload
return

OnSettings:
    OpenSettingsGui()
return

OnMap:
    OpenMapEditor()
return

OnPickKeyboard:
    GuiControlGet, hid,, KbPick
    IniWrite, %hid%, %GeneralFile%, General, KeyboardID
return

; Switching class remembers the choice and restarts with that class's
; settings (this stops the bot if it was running).
OnPickClass:
    GuiControlGet, pickedClass,, ClassPick
    for _, c in Classes
        if (c.name = pickedClass && c.id != ClassId) {
            IniWrite, % c.id, %LauncherFile%, General, Class
            Reload
        }
return

OnExpToggle:
    GuiControlGet, exps,, ExpBox
    if (!exps) {
        SetTimer, ExpAccu, Off
        SetTimer, ExpBuff, Off
        SetTimer, DoubleExp, Off
    }
return

OnExpTimer:
    GuiControlGet, expTimerPick,, ExpTimer
    doubleExp15 := (expTimerPick = "15m")
return

OnAlarmToggle:
    GuiControlGet, alarmsOn,, AlarmBox
    if (alarmsOn) {
        CheckVioletta()
        CheckRune()
    } else {
        SetTimer, CheckVioletta, Off
        SetTimer, CheckRune, Off
    }
return

GuiClose:
    ExitApp
return

; Status at the top right of the main window: Stopped / Running / Paused.
SetStatus(state) {
    static colors := {Stopped: "6B7280", Running: "059669", Paused: "D97706"}
    c := colors[state]
    GuiControl, 1:+c%c%, StatusText
    GuiControl, 1:, StatusText, % Format("{:U}", state)
}

; Calls <ClassId>_<name>() in the selected class's file, if it has one.
ClassFn(name, args*) {
    f := Func(ClassId "_" name)
    return f ? f.Call(args*) : ""
}

; "Lethe|Ice/Lightning|..." for the class dropdown.
ClassList() {
    s := ""
    for _, c in Classes
        s .= (s = "" ? "" : "|") c.name
    return s
}

; Pausing only stops the bot from pressing keys (see WaitIfPaused); the
; Settings window, the dot box and the alarms keep working while paused.
TogglePause(reason := "") {
    botPaused := !botPaused
    if (botPaused) {
        for _, key in [K.Left, K.Right, K.Up, K.Down, K.Teleport]
            KeyUp(key)
        TrayTip, Bot paused, % (reason = "" ? "" : reason "`n") "Press " HK.pause " to resume."
        GuiControl, 1:, PauseBtn, % "Resume   " HK.pause
        SetStatus("Paused")
    } else {
        TrayTip, Bot resumed, % "Press " HK.pause " to pause."
        GuiControl, 1:, PauseBtn, % "Pause   " HK.pause
        SetStatus(botRunning ? "Running" : "Stopped")
        if (botRunning)             ; start keys again, after the same wait as at start
            SetTimer, ResumeStartKeys, % -Max(1, Tm.startKeyDelay)
    }
}

ResumeStartKeys() {
    if BotActive()
        PressStartKeys()
}

; Every key press goes through here, so a paused bot waits right where it is.
WaitIfPaused() {
    while (botPaused && !testingMove)
        Sleep 100
}

; =====================================================================
;  3. START - the shared start sequence, then the class's lap
; =====================================================================
StartBot() {
    botPaused := false, botRunning := true
    SetStatus("Running")
    GuiControl, 1:, PauseBtn, % "Pause   " HK.pause

    ; Give the game a moment after you press Start (Skills > Wait before start).
    Sleep % Tm.startDelay
    if (exps) {
        ExpAccu()
        ExpBuff()
        DoubleExp()
    }
    ; A skill only gets used if it has a key (keys set to "none" are skipped).
    Ready.origin := (K.Origin != "")
    Ready.janus := (K.Janus != "")
    Ready.orb := (K.Orb != "")
    Loop 6
        Ready["extra" A_Index] := (K["Extra" A_Index] != "")
    RandomKey()
    SetTimer, Pet, % -CD.pet

    ClassFn("BeforeStart")          ; class buffs etc., if the class has any

    ; Start order: Origin first, then wait (Skills > Wait before start keys),
    ; then the start keys. The lap's own skills come after that.
    CastOriginIfReady()
    Sleep % Tm.startKeyDelay
    PressStartKeys()

    ClassFn("Run")                  ; the class's lap, repeated forever
}

CastOriginIfReady() {
    if (Ready.origin) {
        Cast(K.Origin, 3, Tm.buffMin, Tm.buffMax)
        StartCooldown("origin")
        Sleep % Tm.originWait
    }
}

; =====================================================================
;  4. MOVEMENT HELPERS
; =====================================================================
; Send a key through the Interception driver.
KeyDown(key) {
    if (key = "")                ; key set to "none": nothing to press
        return
    WaitIfPaused()
    AHI.Instance.SendKeyEvent(hid, GetKeySC(key), 1)
}
KeyUp(key) {
    if (key = "")
        return
    AHI.Instance.SendKeyEvent(hid, GetKeySC(key), 0)
}
Tap(key) {
    KeyDown(key)
    if (Tm.tapHold > 0)
        Sleep % Tm.tapHold
    KeyUp(key)
}
HoldKey(key, ms) {
    KeyDown(key)
    Sleep % ms
    KeyUp(key)
}

; Press a skill key a few times with random human-like timing.
Cast(key, times, minMs, maxMs) {
    if (key = "")
        return
    Loop % times
    {
        Random, hold, % minMs, % maxMs
        HoldKey(key, hold)
        Random, gap, % minMs, % maxMs
        Sleep % gap
    }
}

; Find the yellow dot on the minimap. Sets meX / meY. Returns true if found.
; Starts strict and loosens step by step (up to Advanced > Max dot looseness)
; until the dot is found. dotTolNow remembers which looseness worked.
FindMe() {
    ; Whatever worked last time is tried first, which keeps this fast.
    if (dotTolNow != "" && DotSearch(dotTolNow))
        return true
    steps := [Scr.dotTol]
    for _, tol in [15, 30, 45, 60, 80]
        if (tol > Scr.dotTol && tol < Scr.dotMaxTol)
            steps.Push(tol)
    if (Scr.dotMaxTol > Scr.dotTol)
        steps.Push(Scr.dotMaxTol)
    for _, tol in steps {
        if (tol = dotTolNow)
            continue
        if DotSearch(tol) {
            dotTolNow := tol
            return true
        }
    }
    dotTolNow := ""
    return false
}

; Uses mydot.bmp (made with F9 in Settings) if you have one, otherwise the
; built-in me.png. Background pixels around the dot are ignored either way.
DotSearch(tolerance) {
    custom := A_ScriptDir "\mydot.bmp"
    if FileExist(custom)
        opts := "*" Max(tolerance, 20) " *Trans0xFF00FF " custom
    else
        opts := "*" tolerance " *Trans0x212422 me.png"
    ; Only search the minimap corner, so other yellow things on screen don't count.
    ImageSearch, meX, meY, % Scr.left, % Scr.top, % Min(Scr.right, Scr.dotRight), % Min(Scr.bottom, Scr.dotBottom), % opts
    return (ErrorLevel = 0)
}

; minimapOnly: search just the minimap corner (for minimap markers), so
; skill effects elsewhere on screen can't set off the alarms.
ImageOnScreen(file, tolerance, minimapOnly := false) {
    right := minimapOnly ? Min(Scr.right, Scr.dotRight) : Scr.right
    bottom := minimapOnly ? Min(Scr.bottom, Scr.dotBottom) : Scr.bottom
    ImageSearch, foundX, foundY, % Scr.left, % Scr.top, % right, % bottom, % "*" tolerance " " file
    return (ErrorLevel = 0)
}

; Skill cooldowns: StartCooldown("origin") makes Ready.origin false until its cooldown passes.
StartCooldown(skill) {
    static timers := {}
    Ready[skill] := false
    if !timers.HasKey(skill)
        timers[skill] := Func("MarkReady").Bind(skill)
    fn := timers[skill]
    SetTimer, % fn, % -Max(1, CD[skill])
}
MarkReady(skill) {
    Ready[skill] := true
}

; One attack step: any extra skill that is ready, Orb if the class has one
; and it's ready, then the main attack.
AttackStep() {
    CastReadyExtras()
    if (Ready.orb) {
        Tap(K.Orb)
        StartCooldown("orb")
    }
    Tap(K.Attack)
    Sleep 250
}

; Skills tab > Extra skills: each one is cast as soon as its cooldown is
; ready, wherever the bot is (checked every attack step).
CastReadyExtras() {
    Loop 6
    {
        if (Ready["extra" A_Index]) {
            Cast(K["Extra" A_Index], Opt.extraPresses, Tm.skillMin, Tm.skillMax)
            StartCooldown("extra" A_Index)
        }
    }
}

; Skills tab > Start keys: pressed once when the bot starts and on resume.
PressStartKeys() {
    Loop 2
        Cast(K["Start" A_Index], 1, Tm.buffMin, Tm.buffMax)
}

; Walk left attacking until the dot is at targetX or further left.
; onlyAttackWhenMoving: skip attacks while stuck against something.
WalkLeftTo(targetX, onlyAttackWhenMoving := false, maxSteps := "") {
    steps := 0, maxSteps := (maxSteps = "") ? Lim.walk : maxSteps
    while (FindMe() && meX > targetX) {
        lastX := meX
        KeyDown(K.Left), KeyDown(K.Teleport)
        Sleep 250
        if (!onlyAttackWhenMoving || (FindMe() && lastX - meX > 8))
            AttackStep()
        JumpUpIfOnBottom(K.Left)
        if (++steps > maxSteps)
            break
    }
    KeyUp(K.Left), KeyUp(K.Teleport)
}

; Walk right attacking until the dot is at targetX or further right.
WalkRightTo(targetX, jumpIfOnBottom, maxSteps) {
    steps := 0
    while (FindMe() && meX < targetX) {
        KeyDown(K.Right), KeyDown(K.Teleport)
        Sleep 100
        Tap(K.Attack)
        Sleep 475
        if (jumpIfOnBottom)
            JumpUpIfOnBottom(K.Right)
        if (++steps > maxSteps)
            break
    }
    KeyUp(K.Right), KeyUp(K.Teleport)
}

; Small steps (no teleport) to get back inside the map edges.
NudgeRightTo(minX) {
    steps := 0
    while (FindMe() && meX < minX) {
        KeyDown(K.Right)
        Sleep 25
        if (++steps > Lim.nudge)
            break
    }
    KeyUp(K.Right)
}
NudgeLeftTo(maxX) {
    steps := 0
    while (FindMe() && meX > maxX) {
        KeyDown(K.Left)
        Sleep 25
        if (++steps > Lim.nudge)
            break
    }
    KeyUp(K.Left)
}

JumpUpIfOnBottom(directionKey) {
    if (FindMe() && meY > Map.lowerY) {
        KeyUp(directionKey), KeyUp(K.Teleport)
        Sleep 50
        KeyDown(K.Up)
        Sleep 50
        Tap(K.Teleport)
        Sleep 300
        KeyUp(K.Up)
    }
}

; One teleport up or down. Then the arrow key is let go and (if Advanced >
; Attack while climbing is 1) the bot attacks, so a held Up/Down key never
; blocks skills while going through the middle column.
TeleportStep(arrowKey) {
    KeyDown(arrowKey)
    Sleep 50
    Tap(K.Teleport)
    Sleep 300
    KeyUp(arrowKey)
    if (Opt.attackClimb)
        AttackStep()
    else
        Sleep 50
}

DropDown() {
    tries := 0
    while (FindMe() && meY < Map.upperY) {
        TeleportStep(K.Down)
        if (++tries > Lim.drop)
            break
    }
}

ClimbUp(maxTries) {
    tries := 0
    while (FindMe() && meY > Map.lowerY) {
        TeleportStep(K.Up)
        if (++tries > maxTries)
            break
    }
}

; Go to summon spot n (Summons tab), check X and Y, then cast the summon
; (Janus key). Classes whose _Info() sets dropAfterSummon drop to the bottom
; afterwards; others carry on from where the summon was placed.
PlaceJanus(n) {
    onSpot := MoveToSpot(Map["janus" n "X"], Map["janus" n "Y"])
    if (onSpot || Map.placeAnyway) {
        Cast(K.Janus, 3, Tm.buffMin, Tm.buffMax)
        Sleep 500
    }
    lastPlacement := ClassOpt.summonName " " n ": " (onSpot ? "placed on target" : (Map.placeAnyway ? "placed OFF target" : "skipped, couldn't line up"))
        . " (wanted X " Map["janus" n "X"] (Map["janus" n "Y"] ? ", Y " Map["janus" n "Y"] : "")
        . ", got X " meX ", Y " meY ")"
    if (ClassOpt.dropAfterSummon) {
        DropDown()
        Sleep 100
    }
}

; Get the dot to (tx, ty) within Allowed error. ty = 0 means "climb to the top".
; Returns true only if both X and Y are checked and on target.
MoveToSpot(tx, ty) {
    tol := Map.placeTol, ytol := Max(Map.placeTol, 3)
    Loop 2 {                                   ; 2 rounds in case a step falls off a ledge
        ; 1. Get roughly there with normal (Teleport) steps.
        steps := 0
        while (FindMe() && Abs(meX - tx) > 12 && steps++ < Lim.walk) {
            dirKey := (meX < tx) ? K.Right : K.Left
            KeyDown(dirKey), KeyDown(K.Teleport)
            Sleep 150
            KeyUp(dirKey), KeyUp(K.Teleport)
            Sleep 150
        }
        ; 2. Get onto the right floor.
        if (ty > 0) {
            tries := 0
            while (FindMe() && Abs(meY - ty) > ytol && tries++ < Lim.climbIceAge) {
                TeleportStep((meY > ty) ? K.Up : K.Down)
                Sleep 100
            }
        } else {
            ClimbUp(Lim.climb)
        }
        ; 3. Line up X with small plain-walking steps (no Teleport).
        steps := 0
        while (FindMe() && Abs(meX - tx) > tol && steps++ < Lim.place) {
            HoldKey((meX < tx) ? K.Right : K.Left, Tm.fineStep)
            Sleep 80
        }
        ; 4. Check both before casting.
        if (FindMe() && Abs(meX - tx) <= tol && (ty <= 0 || Abs(meY - ty) <= ytol))
            return true
    }
    return false
}

; Let go of every key AutoHotkey thinks is held (before pet food / EXP items).
ReleaseHeldKeys() {
    Loop, 0xFF
    {
        vk := Format("VK{:02X}", A_Index)
        if GetKeyState(vk)
            Send, {%vk% Up}
    }
}

; =====================================================================
;  5. TIMERS - pet, random key and EXP items, on their own schedule
; =====================================================================
Pet() {
    if (K.Pet = "")
        return
    ReleaseHeldKeys()
    Sleep 500
    Loop 3
    {
        Tap(K.Pet)
        Sleep 700
    }
    SetTimer, Pet, % -CD.pet
}

RandomKey() {
    if (K.RandomKey = "")
        return
    HoldKey(K.RandomKey, 10)
    Random, wait, % CD.randomMin, % CD.randomMax
    SetTimer, RandomKey, % -wait
}

UseItems(keys) {
    used := 0
    for _, key in keys
        used += (key != "")
    if (!used)
        return
    ReleaseHeldKeys()
    Sleep 1000
    for _, key in keys {
        HoldKey(key, 30)
        Sleep 800
    }
}
ExpAccu() {
    UseItems([K.ExpAccu1, K.ExpAccu2])
    SetTimer, ExpAccu, % -CD.expAccu
}
ExpBuff() {
    UseItems([K.ExpBuff1, K.ExpBuff2, K.ExpBuff3])
    SetTimer, ExpBuff, % -CD.expBuff
}
DoubleExp() {
    UseItems([K.DoubleExp])
    SetTimer, DoubleExp, % -(doubleExp15 ? CD.doubleExpShort : CD.doubleExpLong)
}

; =====================================================================
;  6. BACKGROUND CHECKS
; =====================================================================
; Close Polo / Frito / Especia pop-ups.
; Pop-ups are only closed, and alarms only sound, while the bot is running
; and not paused. The checks keep running quietly the rest of the time.
BotActive() {
    return (botRunning && !botPaused)
}

CheckPopups() {
    if BotActive()
        for _, img in ["polo.png", "frito.png", "Especia.png"]
            if ImageOnScreen(img, Scr.popupTol)
                HoldKey(K.CloseWindow, 80)
    SetTimer, CheckPopups, % -Chk.popup
}

CheckRune() {
    if (!alarmsOn)
        return
    if (BotActive() && ImageOnScreen("rune.png", Scr.dotTol, true)) {
        TrayTip, `t, Rune Spawned
        SoundPlay, alarm.mp3
    }
    SetTimer, CheckRune, % -Chk.rune
}

CheckVioletta() {
    if (!alarmsOn)
        return
    if !BotActive() {
        SetTimer, CheckVioletta, % -Chk.violetta
        return
    }
    ; Light-blue marker on the minimap (npcMSEA.png): sound the alarm and,
    ; if Checks > Pause on minimap marker is 1, pause the bot.
    if ImageOnScreen("npc.png", Scr.dotTol, true) {
        SoundPlay, alarm.mp3
        if (Chk.npcPause)
            TogglePause("A light-blue marker (npcMSEA.png) appeared on the minimap.")
    }
    ; Violetta appears outside the minimap too, so search the whole screen.
    if ImageOnScreen("violetta.png", Scr.dotTol) {
        TrayTip, `t, Violetta alert
        SoundPlay, violettaalarm.mp3
        SetTimer, CheckVioletta, % -Chk.violettaRepeat
    } else {
        SetTimer, CheckVioletta, % -Chk.violetta
    }
}

; =====================================================================
;  7. SETTINGS - the list of every setting, the loader, and the
;     Settings window (all three are built from the same list)
; =====================================================================
; One line per setting:
;   tab | ini section | ini key | label | type | default | store | property | help
; Types: key, num, sec (seconds), posx / posy (minimap position),
;        head (a heading), col (start the right-hand column)
; Core settings, shared by every class. Lines starting with @ are where the
; selected class adds its own rows (see the class's _Info()).
FieldTable() {
    t =
    (LTrim
    General|||Bot|head
    General|General|KeyboardID|Keyboard ID|num|2|||Which keyboard the bot types with (1-10). Find it with Monitor.exe.
    General|||Your control keys|head
    General|Hotkeys|Start|Start bot|key|F7|HK|start|The key YOU press to start the bot.
    General|Hotkeys|Pause|Pause / resume|key|F8|HK|pause|The key YOU press to pause or resume the bot.

    Keys|||Moving|head
    Keys|Keys|Left|Left|key|Left|K|Left|Walk left.
    Keys|Keys|Right|Right|key|Right|K|Right|Walk right.
    Keys|Keys|Up|Up|key|Up|K|Up|Held with Teleport to go up a floor.
    Keys|Keys|Down|Down|key|Down|K|Down|Held with Teleport to drop down a floor.
    Keys|Keys|Teleport|Teleport|key|Shift|K|Teleport|Held while walking, and tapped with Up/Down to change floors.
    Keys|||Attacks|head
    Keys|Keys|Attack|Main attack|key|q|K|Attack|Used constantly while walking.
    Keys|Keys|Origin|Origin|okey|b|K|Origin|Cast first when the bot starts, then whenever it is ready at the start of a lap.
    Keys|Keys|Janus|Sol Janus|okey|none|K|Janus|Placed at the 3 Sol Janus spots (Summons tab) whenever its cooldown is ready.
    @keys1
    Keys||||col
    @keys2
    Keys|||Other|head
    Keys|Keys|RandomKey|Random key|okey|none|K|RandomKey|Tapped every few seconds so you don't look idle.
    Keys|Keys|Pet|Pet food|okey|none|K|Pet|Pressed 3 times on the pet timer.
    Keys|Keys|CloseWindow|Close pop-ups|okey|Esc|K|CloseWindow|Closes the Polo / Frito / Especia pop-ups.
    Keys|Keys|ExpAccu1|EXP accumulator 1|okey|F5|K|ExpAccu1|Only used when Exp is ticked.
    Keys|Keys|ExpAccu2|EXP accumulator 2|okey|F6|K|ExpAccu2|Only used when Exp is ticked.
    Keys|Keys|ExpBuff1|EXP buff 1|okey|F2|K|ExpBuff1|Only used when Exp is ticked.
    Keys|Keys|ExpBuff2|EXP buff 2|okey|F3|K|ExpBuff2|Only used when Exp is ticked.
    Keys|Keys|ExpBuff3|EXP buff 3|okey|F4|K|ExpBuff3|Only used when Exp is ticked.
    Keys|Keys|DoubleExp|2x EXP coupon|okey|SC029|K|DoubleExp|Only used when Exp is ticked. SC029 is the key left of 1.


    Skills|||Pressed once at start and on resume|head
    Skills|Skills|Start1|Start key 1|okey|none|K|Start1|Pressed once when the bot starts and every time it resumes (e.g. a buff or summon).
    Skills|Skills|Start2|Start key 2|okey|none|K|Start2|A second key pressed once at start and on resume.
    Skills|Skills|StartDelay|Wait before start|sec|2|Tm|startDelay|After you press Start, wait this long before the bot does anything (then Origin is cast first).
    Skills|Skills|StartKeyDelay|Wait before start keys|sec|2|Tm|startKeyDelay|After Origin (or after resuming), wait this long before pressing the start keys.
    Skills|||Extra skills (used whenever ready)|head
    Skills|Skills|ExtraPresses|Presses per cast|num|3|Opt|extraPresses|How many times each extra skill key is pressed when it's used (extra presses make sure it registers).
    Skills|Skills|Extra1Name|Skill 1 name|text|Skill 1|Opt|name1|Any name, just so you know which skill this is.
    Skills|Skills|Extra1Key|Skill 1 key|okey|none|K|Extra1|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra1Cooldown|Skill 1 cooldown|sec|20|CD|extra1|Seconds between uses.
    Skills|Skills|Extra2Name|Skill 2 name|text|Skill 2|Opt|name2|Any name, just so you know which skill this is.
    Skills|Skills|Extra2Key|Skill 2 key|okey|none|K|Extra2|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra2Cooldown|Skill 2 cooldown|sec|20|CD|extra2|Seconds between uses.
    Skills||||col
    Skills|Skills|Extra3Name|Skill 3 name|text|Skill 3|Opt|name3|Any name, just so you know which skill this is.
    Skills|Skills|Extra3Key|Skill 3 key|okey|none|K|Extra3|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra3Cooldown|Skill 3 cooldown|sec|60|CD|extra3|Seconds between uses.
    Skills|Skills|Extra4Name|Skill 4 name|text|Skill 4|Opt|name4|Any name, just so you know which skill this is.
    Skills|Skills|Extra4Key|Skill 4 key|okey|none|K|Extra4|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra4Cooldown|Skill 4 cooldown|sec|60|CD|extra4|Seconds between uses.
    Skills|Skills|Extra5Name|Skill 5 name|text|Skill 5|Opt|name5|Any name, just so you know which skill this is.
    Skills|Skills|Extra5Key|Skill 5 key|okey|none|K|Extra5|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra5Cooldown|Skill 5 cooldown|sec|60|CD|extra5|Seconds between uses.
    Skills|Skills|Extra6Name|Skill 6 name|text|Skill 6|Opt|name6|Any name, just so you know which skill this is.
    Skills|Skills|Extra6Key|Skill 6 key|okey|none|K|Extra6|Key for this skill. It's used during the lap as soon as its cooldown is up.
    Skills|Skills|Extra6Cooldown|Skill 6 cooldown|sec|60|CD|extra6|Seconds between uses.
    Cooldowns|||Skills|head
    Cooldowns|Cooldowns|Origin|Origin|sec|338|CD|origin|Seconds before Origin is used again.
    Cooldowns|Cooldowns|Janus|Sol Janus|sec|110|CD|janus|Seconds before Sol Janus is placed again.
    @cd1
    Cooldowns||||col
    @cd2
    Cooldowns|||Other|head
    Cooldowns|Cooldowns|Pet|Pet food|sec|600|CD|pet|How often the pet is fed.
    Cooldowns|Cooldowns|RandomKeyMin|Random key, min|sec|2.5|CD|randomMin|Shortest gap between random key presses.
    Cooldowns|Cooldowns|RandomKeyMax|Random key, max|sec|4.5|CD|randomMax|Longest gap between random key presses.
    Cooldowns|||EXP items|head
    Cooldowns|Cooldowns|ExpAccu|EXP accumulator|sec|7215|CD|expAccu|How often the EXP accumulators are used.
    Cooldowns|Cooldowns|ExpBuff|EXP buffs|sec|1815|CD|expBuff|How often the EXP buffs are used.
    Cooldowns|Cooldowns|DoubleExpShort|2x coupon (15m)|sec|915|CD|doubleExpShort|Coupon timer when 15m is picked in the bot window.
    Cooldowns|Cooldowns|DoubleExpLong|2x coupon (30m)|sec|1815|CD|doubleExpLong|Coupon timer when 30m is picked in the bot window.

    Map|||Turn-around points (X)|head
    Map|Map|LeftEnd|Left end|posx|43|Map|leftEnd|The bot walks left until your dot reaches this X.
    Map|Map|LeftNudge|Left edge|posx|23|Map|leftNudge|If your dot goes left of this, the bot steps right a little.
    Map|Map|RightEnd|Right end|posx|150|Map|rightEnd|The bot walks right until your dot reaches this X.
    Map|Map|RightNudge|Right edge|posx|175|Map|rightNudge|If your dot goes right of this, the bot steps left a little.
    Map|Map|ReturnX|Lap end|posx|109|Map|returnX|Where each lap ends before the next one starts.
    Map|||Spots (X)|head
    Map|Map|ThunderSpotX|Drop spot|posx|77|Map|dropX|Stand at the middle column where the bot should teleport down to the bottom floor each lap, and press Here.
    @map
    Map||||col
    Map|||Floors (Y)|head
    Map|Map|TopFloorY|Top floor Y|posy|0|Map|topY|Stand on the TOP floor (the highest one the bot should climb to) and press Here.
    Map|Map|BottomFloorY|Bottom floor Y|posy|0|Map|bottomY|Stand on the BOTTOM floor (the lowest one the bot should drop to) and press Here.

    Summons|||Summon spots|head
    Summons|Summons|Janus1X|Spot 1 X (left)|posx|43|Map|janus1X|Stand exactly where summon 1 should go and press Here. Placed after the bot reaches the left end.
    Summons|Summons|Janus1Y|Spot 1 Y|posy|0|Map|janus1Y|Stand on the floor for summon 1 and press Here. 0 = just climb to the top like before.
    Summons|Summons|Janus2X|Spot 2 X (middle)|posx|77|Map|janus2X|Stand exactly where summon 2 should go and press Here. Placed after the drop at the Drop spot.
    Summons|Summons|Janus2Y|Spot 2 Y|posy|0|Map|janus2Y|Stand on the floor for summon 2 and press Here. 0 = just climb to the top like before.
    Summons|Summons|Janus3X|Spot 3 X (right)|posx|150|Map|janus3X|Stand exactly where summon 3 should go and press Here. Placed after the bot reaches the right end.
    Summons|Summons|Janus3Y|Spot 3 Y|posy|0|Map|janus3Y|Stand on the floor for summon 3 and press Here. 0 = just climb to the top like before.
    Summons|||Accuracy|head
    Summons|Summons|PlaceTolerance|Allowed error (px)|num|3|Map|placeTol|How close (in minimap pixels) your dot must be to the spot before the summon is cast. Smaller = more exact but slower.
    Summons|Summons|FineStepMs|Small step length (ms)|num|60|Tm|fineStep|How long each small walking step is when lining up X. Raise it if lining up is slow; lower it if it keeps overshooting.
    Summons|Summons|PlaceSteps|Max small steps|num|30|Lim|place|Safety limit on small steps while lining up one spot.
    Summons|Summons|PlaceOffTarget|If it can't line up|num|1|Map|placeAnyway|1 = cast the summon anyway where it ended up. 0 = skip this spot (cooldown still starts).


    Advanced|||Key press timing (ms)|head
    Advanced|Timing|BuffPressMin|Buff / Origin press, min|num|66|Tm|buffMin|Shortest key hold for buffs, Origin, summons and start keys (milliseconds).
    Advanced|Timing|BuffPressMax|Buff / Origin press, max|num|95|Tm|buffMax|Longest key hold for buffs, Origin, summons and start keys (milliseconds).
    Advanced|Timing|SkillPressMin|Skill press, min|num|88|Tm|skillMin|Shortest key hold for attacking skills (milliseconds).
    Advanced|Timing|SkillPressMax|Skill press, max|num|115|Tm|skillMax|Longest key hold for attacking skills (milliseconds).
    Advanced|Timing|OriginWait|Wait after Origin|sec|3.5|Tm|originWait|Pause after casting Origin.
    Advanced|Timing|TapHold|Quick tap hold (ms)|num|0|Tm|tapHold|How long quick taps (Teleport, Attack) are held. If climbing or teleporting doesn't register, try 30-50.
    Advanced|Timing|AttackClimb|Attack while climbing|num|1|Opt|attackClimb|1 = after each teleport up or down, let go of the arrow key and attack (and use ready skills). 0 = just teleport.
    Advanced|||Screen search|head
    Advanced|Screen|SearchLeft|Search area left|num|1|Scr|left|Area searched for the dot and pop-ups, in game-window pixels.
    Advanced|Screen|SearchTop|Search area top|num|1|Scr|top|Area searched for the dot and pop-ups, in game-window pixels.
    Advanced|Screen|SearchRight|Search area right|num|1920|Scr|right|Area searched for the dot and pop-ups, in game-window pixels.
    Advanced|Screen|SearchBottom|Search area bottom|num|1080|Scr|bottom|Area searched for the dot and pop-ups, in game-window pixels.
    Advanced|Screen|DotTolerance|Dot looseness, start|num|1|Scr|dotTol|How exact the dot match is at first (0 = exact). The bot loosens it automatically if needed.
    Advanced|Screen|DotMaxTolerance|Dot looseness, max|num|60|Scr|dotMaxTol|The bot won't loosen the dot match past this. Raise it if your dot is still not found; lower it if the bot locks onto the wrong thing.
    Advanced|Screen|PopupTolerance|Pop-up match looseness|num|50|Scr|popupTol|0 = exact match. Higher = looser.
    Advanced|Screen|DotAreaRight|Minimap area width|num|400|Scr|dotRight|Your dot is only looked for this far from the left of the game window. Raise it if your minimap is bigger.
    Advanced|Screen|DotAreaBottom|Minimap area height|num|300|Scr|dotBottom|Your dot is only looked for this far from the top of the game window. Raise it if your minimap is bigger.
    Advanced||||col
    Advanced|||Background checks|head
    Advanced|Checks|PopupCheck|Pop-up check|sec|5|Chk|popup|How often to look for Polo / Frito / Especia pop-ups.
    Advanced|Checks|RuneCheck|Rune check|sec|15|Chk|rune|How often to look for a rune on the minimap.
    Advanced|Checks|ViolettaCheck|Violetta check|sec|5|Chk|violetta|How often to look for Violetta.
    Advanced|Checks|ViolettaRepeat|Violetta repeat|sec|15|Chk|violettaRepeat|After a Violetta alert, wait this long before alerting again.
    Advanced|Checks|NpcPause|Pause on minimap marker|num|1|Chk|npcPause|1 = pause the bot when the light-blue marker (npcMSEA.png) shows on the minimap. 0 = only sound the alarm.
    Advanced|||Safety limits|head
    Advanced|Limits|WalkSteps|Walk steps|num|10|Lim|walk|Max steps when walking a short distance.
    Advanced|Limits|LongWalkSteps|Long walk steps|num|30|Lim|longWalk|Max steps when walking a long distance.
    Advanced|Limits|NudgeSteps|Nudge steps|num|30|Lim|nudge|Max small steps when nudging back onto the map.
    Advanced|Limits|ClimbTries|Climb tries|num|4|Lim|climb|Max jumps when climbing to the top floor (for summons with Y = 0 and skills cast from the top).
    Advanced|Limits|IceAgeClimbTries|Floor-change tries|num|8|Lim|climbIceAge|Max teleports up or down to reach a summon spot's floor or a higher platform.
    Advanced|Limits|DropTries|Drop tries|num|10|Lim|drop|Max drops when coming down.
    )
    return t
}

SettingsFields() {
    static fields := ""
    if IsObject(fields)
        return fields
    fields := []
    ; The class adds its own rows where the core list has @keys1, @cd1, ...
    t := FieldTable()
    for _, slot in ["keys1", "keys2", "cd1", "cd2", "map"]
        t := StrReplace(t, "@" slot, ClassOpt.rows.HasKey(slot) ? ClassOpt.rows[slot] : "")
    Loop, Parse, t, `n, `r
    {
        line := Trim(A_LoopField)
        if (line = "")
            continue
        p := StrSplit(line, "|")
        f := {tab: p[1], sec: p[2], key: p[3], label: p[4], type: p[5]
            , def: p[6], store: p[7], prop: p[8], help: p[9]}
        ; ...and can rename or change the default of any core row,
        ; e.g. {"Keys/Attack": {label: "Impel", def: "e"}}.
        ; (Don't name loop variables k/cd/map/tm/...: AutoHotkey ignores case,
        ; so they'd overwrite the bot's K / CD / Map / Tm objects.)
        if ClassOpt.override.HasKey(f.sec "/" f.key)
            for ovName, ovValue in ClassOpt.override[f.sec "/" f.key]
                f[ovName] := ovValue
        fields.Push(f)
    }
    return fields
}

; Which file a setting lives in. Shared (General.ini): anything that's the
; same whatever class you play. Everything else: the class's own file.
SettingFile(section, key) {
    static shared := ""
    if !IsObject(shared) {
        shared := {}
        list := "General Hotkeys Summons Timing Screen Checks Limits"
            . " Keys/Left Keys/Right Keys/Up Keys/Down Keys/Janus Keys/RandomKey Keys/Pet"
            . " Keys/CloseWindow Keys/ExpAccu1 Keys/ExpAccu2 Keys/ExpBuff1 Keys/ExpBuff2"
            . " Keys/ExpBuff3 Keys/DoubleExp"
            . " Cooldowns/Janus Cooldowns/Pet Cooldowns/RandomKeyMin Cooldowns/RandomKeyMax"
            . " Cooldowns/ExpAccu Cooldowns/ExpBuff Cooldowns/DoubleExpShort Cooldowns/DoubleExpLong"
            . " Map/LeftEnd Map/LeftNudge Map/RightEnd Map/RightNudge Map/ReturnX Map/ThunderSpotX"
            . " Map/TopFloorY Map/BottomFloorY Map/LowerFloorY Map/UpperFloorY"
        Loop, Parse, list, %A_Space%
            shared[A_LoopField] := true
    }
    return (shared.HasKey(section) || shared.HasKey(section "/" key)) ? GeneralFile : SettingsFile
}

Setting(section, key, def) {
    static missing := "<missing>"
    file := SettingFile(section, key)
    IniRead, value, %file%, %section%, %key%, %missing%
    ; Not in General.ini yet? Older setups kept everything in the class's file.
    if (value = missing && file = GeneralFile)
        IniRead, value, %SettingsFile%, %section%, %key%, %missing%
    value := Trim(value)
    return (value = missing || value = "") ? def : value
}

LoadSettings() {
    stores := {HK: HK, K: K, CD: CD, Tm: Tm, Map: Map, Scr: Scr, Chk: Chk, Lim: Lim, Opt: Opt}
    for _, f in SettingsFields() {
        if (f.sec = "")
            continue
        v := Setting(f.sec, f.key, f.def)
        t := f.type
        if t in num,sec,posx,posy
        {
            if v is not number
                v := f.def
            if (t = "sec")
                v := Round(v * 1000)
        }
        if (t = "okey" && v = "none")
            v := ""                     ; "none" = this class doesn't use it
        if stores.HasKey(f.store)
            stores[f.store][f.prop] := v
    }

    hid := Setting("General", "KeyboardID", 2)
    if hid not between 1 and 10
        hid := 2

    ; Climb/drop lines come from Top floor Y and Bottom floor Y (Map tab).
    FloorLines(Map.topY, Map.bottomY, climbLine, dropLine)
    Map.lowerY := climbLine, Map.upperY := dropLine

    bad := ""
    for name, keyName in K
        if (keyName != "" && !GetKeySC(keyName))
            bad .= name " = " keyName "`n"
    if (bad != "") {
        MsgBox, 16, Settings problem, % "These keys in the settings file aren't recognised:`n`n" bad
            . "`nOpen Settings and use the Set button to pick them again."
        OpenSettingsGui()
    }
}

; ---------------------------------------------------------------------
;  Settings window
; ---------------------------------------------------------------------
OpenSettingsGui() {
    Gui, Set:Destroy
    FieldHwnd := [], HelpByHwnd := {}, lastDotX := "", lastDotY := ""
    Gui, Set:New, +HwndSetHwnd -MinimizeBox, % "Elquines settings - " ClassDisplay
    Gui, Set:Color, F7F8FA
    Gui, Set:Font, s9, Segoe UI
    Gui, Set:Add, Tab3, x8 y8 w604 h470, General|Keys|Skills|Cooldowns|Map|Summons|Advanced

    curTab := ""
    for i, f in SettingsFields() {
        if (f.tab != curTab) {
            curTab := f.tab
            Gui, Set:Tab, % curTab
            x := 25, y := 45
        }
        if (f.type = "col") {
            x := 320, y := 45
            continue
        }
        if (f.type = "head") {
            Gui, Set:Font, s9 Bold, Segoe UI
            Gui, Set:Add, Text, x%x% y%y% w280, % f.label
            Gui, Set:Font, s9 Norm, Segoe UI
            y += 24
            continue
        }
        value := Setting(f.sec, f.key, f.def)
        ey := y - 3, ex := x + 140, bx := x + 225
        Gui, Set:Add, Text, x%x% y%y% w135 +0x100 hwndhLabel, % f.label
        Gui, Set:Add, Edit, x%ex% y%ey% w80 h21 hwndhEdit, % value
        FieldHwnd[i] := hEdit
        help := f.help (f.type = "okey" ? " Type none (or clear the box) if your class doesn't use it." : "")
            . (SettingFile(f.sec, f.key) = GeneralFile ? " (Shared by every class: General.ini)" : " (" ClassDisplay " only: " ClassId ".ini)")
        HelpByHwnd[hLabel + 0] := help, HelpByHwnd[hEdit + 0] := help
        isKey := (f.type = "key" || f.type = "okey")
        if (isKey || f.type = "posx" || f.type = "posy") {
            Gui, Set:Add, Button, x%bx% y%ey% w50 h21 hwndhBtn, % isKey ? "Set" : "Here"
            fn := Func("FieldButton").Bind(i)
            GuiControl, Set:+g, % hBtn, % fn
            if (isKey)
                HelpByHwnd[hBtn + 0] := "Click, then press the key you want (5 seconds)."
            else
                HelpByHwnd[hBtn + 0] := "Fill in where your dot was when you were last in the game."
        } else if (f.type = "sec") {
            Gui, Set:Add, Text, x%bx% y%y%, sec
        }
        y += 24
    }

    Gui, Set:Tab, Map
    Gui, Set:Add, Text, x320 y125 w280, % "To set a position: stand there in the game, come "
        . "back here and press Here next to the setting.`n"
        . "Bigger X = further right. Bigger Y = further down."
    Gui, Set:Font, s10 Bold, Segoe UI
    Gui, Set:Add, Text, x320 y185 w280 h20, Your dot
    Gui, Set:Font, s9 Norm, Segoe UI
    Gui, Set:Add, Text, x320 y205 w280 h165 Border hwndhLive, Click into the game to see it.
    LiveHwnd := hLive
    Gui, Set:Font, s10 Bold, Segoe UI
    Gui, Set:Add, Text, x320 y378 w280 h20, Bot can't see your dot?
    Gui, Set:Font, s9 Norm, Segoe UI
    Gui, Set:Add, Text, x320 y398 w280, % "In the game, put your mouse on your yellow minimap "
        . "dot and press F9 to teach the bot your dot."
    Gui, Set:Add, Button, x320 y435 w135 h24 gSetForgetDot, Forget my dot
    Gui, Set:Add, Text, x462 y439 w140 hwndhDotState
    DotStateHwnd := hDotState
    Gui, Set:Font, s10 Bold, Segoe UI
    Gui, Set:Add, Text, x25 y318 w280 h20, Test climbing (in the game)
    Gui, Set:Font, s9 Norm, Segoe UI
    Gui, Set:Add, Text, x25 y340 w280, % "In the game press F10 to jump up once, or F11 to drop "
        . "down once. You'll see your Y before and after."
    Gui, Set:Add, Text, x25 y375 w280 h95 Border hwndhTest, No test yet.
    TestHwnd := hTest
    Gui, Set:Tab, Summons
    Gui, Set:Add, Text, x320 y45 w280, % ClassOpt.summonName " is only cast once your dot is within ""Allowed "
        . "error"" of its spot, checking both X and Y.`n`nTo set a spot: stand exactly where you "
        . "want that " ClassOpt.summonName ", come back here, and press Here next to BOTH its X and its Y.`n`n"
        . "Y = 0 means: climb to the top floor (X is still lined up)."
    Gui, Set:Font, s10 Bold, Segoe UI
    Gui, Set:Add, Text, x320 y200 w280 h20, Your dot
    Gui, Set:Font, s9 Norm, Segoe UI
    Gui, Set:Add, Text, x320 y220 w280 h22 Border hwndhLive2, Click into the game to see it.
    LiveHwnd2 := hLive2
    Gui, Set:Font, s10 Bold, Segoe UI
    Gui, Set:Add, Text, x320 y255 w280 h20, Last placement
    Gui, Set:Font, s9 Norm, Segoe UI
    Gui, Set:Add, Text, x320 y275 w280 h60 Border hwndhPlace, % (lastPlacement = "") ? "None yet. Start the bot to see results here." : lastPlacement
    PlaceHwnd := hPlace

    Gui, Set:Tab

    Gui, Set:Add, Button, x8 y488 w140 h28 gSetSave Default, Save && Reload
    Gui, Set:Add, Button, x156 y488 w90 h28 gSetGuiClose, Cancel
    Gui, Set:Add, Checkbox, x256 y494 w100 gSetOnTop hwndhOnTop, Keep on top
    HelpByHwnd[hOnTop + 0] := "Keep this window in front of the game."
    OnTopHwnd := hOnTop
    Gui, Set:Add, Button, x362 y488 w120 h28 gSetDefaults, Restore defaults
    Gui, Set:Add, Button, x488 y488 w124 h28 gSetNotepad, Open in Notepad
    Gui, Set:Show, w620 h524
    ShowDotState()
    SetTimer, UpdateLiveDot, 300
    OnMessage(0x200, "ShowFieldHelp")
    Hotkey, F9, GrabDot, On UseErrorLevel
    Hotkey, F10, TestClimb, On UseErrorLevel
    Hotkey, F11, TestDrop, On UseErrorLevel
}

SetOnTop:
    GuiControlGet, keepOnTop, Set:, % OnTopHwnd
    if (keepOnTop)
        Gui, Set:+AlwaysOnTop
    else
        Gui, Set:-AlwaysOnTop
return

SetForgetDot:
    FileDelete, %A_ScriptDir%\mydot.bmp
    ShowDotState()
return

ShowDotState() {
    GuiControl, Set:, % DotStateHwnd, % FileExist(A_ScriptDir "\mydot.bmp") ? "Using: your dot (F9)" : "Using: built-in dot"
}

SetSave:
    if SaveSettingsGui()
        Reload
return

SetDefaults:
    for i, f in SettingsFields()
        if FieldHwnd.HasKey(i)
            GuiControl, Set:, % FieldHwnd[i], % f.def
    TrayTip, Settings, Defaults filled in. Press Save to keep them.
return

SetNotepad:
    Run, notepad.exe "%GeneralFile%"
    Run, notepad.exe "%SettingsFile%"
return

SetGuiClose:
SetGuiEscape:
    SetTimer, UpdateLiveDot, Off
    Hotkey, F9, Off, UseErrorLevel
    Hotkey, F10, Off, UseErrorLevel
    Hotkey, F11, Off, UseErrorLevel
    ToolTip
    Gui, Set:Destroy
return

; "Set" captures a key press; "Here" fills in your last dot position.
FieldButton(idx, params*) {
    f := SettingsFields()[idx]
    hEdit := FieldHwnd[idx]
    if (f.type = "key" || f.type = "okey") {
        GuiControlGet, old, Set:, % hEdit
        GuiControl, Set:, % hEdit, press a key...
        name := CaptureKey()
        GuiControl, Set:, % hEdit, % (name = "") ? old : name
        return
    }
    if (lastDotX = "") {
        MsgBox, 48, Bot settings, Click into the game first so the bot can see your dot`, then come back and press Here.
        return
    }
    if (f.type = "posx")
        GuiControl, Set:, % hEdit, % lastDotX
    else
        GuiControl, Set:, % hEdit, % lastDotY
}

; Wait up to 5 seconds for one key press and return its name ("" if none).
CaptureKey() {
    static generic := {LControl: "Ctrl", LAlt: "Alt", LShift: "Shift"}
    ends := "{LControl}{RControl}{LAlt}{RAlt}{LShift}{RShift}{LWin}{RWin}{AppsKey}"
        . "{F1}{F2}{F3}{F4}{F5}{F6}{F7}{F8}{F9}{F10}{F11}{F12}"
        . "{Left}{Right}{Up}{Down}{Home}{End}{PgUp}{PgDn}{Del}{Ins}{BS}"
        . "{CapsLock}{NumLock}{ScrollLock}{PrintScreen}{Pause}{Esc}{Tab}{Enter}{Space}"
        . "{Numpad0}{Numpad1}{Numpad2}{Numpad3}{Numpad4}{Numpad5}{Numpad6}{Numpad7}{Numpad8}{Numpad9}"
        . "{NumpadDot}{NumpadDiv}{NumpadMult}{NumpadSub}{NumpadAdd}{NumpadEnter}"
    Input, ch, L1 T5, %ends%
    if InStr(ErrorLevel, "EndKey:") {
        name := SubStr(ErrorLevel, 8)
        return generic.HasKey(name) ? generic[name] : name
    }
    if (ErrorLevel = "Max") {
        StringLower, ch, ch
        if ch is alnum
            return ch
        return Format("SC{:03X}", GetKeySC(ch))
    }
    return ""
}

; Check every box, then write them all to the settings file.
SaveSettingsGui() {
    fields := SettingsFields()
    errors := "", values := {}
    for i, hEdit in FieldHwnd {
        f := fields[i]
        GuiControlGet, v, Set:, % hEdit
        v := Trim(v)
        t := f.type
        if (t = "okey" && (v = "" || v = "none")) {
            v := "none"                                     ; not used by this class
        } else if (t = "key" || t = "okey") {
            if !GetKeySC(v)
                errors .= f.tab " > " f.label ": """ v """ is not a key`n"
        } else if t in num,sec,posx,posy
        {
            if v is not number
                errors .= f.tab " > " f.label ": """ v """ is not a number`n"
        }
        values[i] := v
    }
    if (errors != "") {
        MsgBox, 48, Can't save yet, % "Please fix these first:`n`n" errors
        return false
    }
    ; Top and bottom floor set from (almost) the same height can't work.
    for i, v in values {
        if (fields[i].key = "TopFloorY")
            topV := v
        if (fields[i].key = "BottomFloorY")
            bottomV := v
    }
    if (topV > 0 && bottomV > 0 && Abs(topV - bottomV) < 8) {
        MsgBox, 52, Floors look wrong, % "Top floor Y (" topV ") and Bottom floor Y (" bottomV
            . ") are almost the same, so the bot can't climb or drop.`n`nStand on the top floor "
            . "and press Here for Top floor Y, then on the bottom floor for Bottom floor Y.`n`nSave anyway?"
        IfMsgBox, No
            return false
    }
    ; Keep the old climb/drop numbers in the file in step with the floors.
    if (topV > 0 && bottomV > 0) {
        FloorLines(topV, bottomV, climbLine, dropLine)
        IniWrite, %climbLine%, %GeneralFile%, Map, LowerFloorY
        IniWrite, %dropLine%, %GeneralFile%, Map, UpperFloorY
    }
    failed := 0
    for i, v in values {
        IniWrite, % v, % SettingFile(fields[i].sec, fields[i].key), % fields[i].sec, % fields[i].key
        if ErrorLevel
            failed++
    }
    if (failed) {
        MsgBox, 16, Couldn't save, % "Couldn't write " failed " setting(s) to:`n" GeneralFile "`n" SettingsFile
            . "`n`nThe file may be read-only, or the folder protected (like Program Files). "
            . "Right-click the .ini file > Properties > untick Read-only, or move the bot folder "
            . "somewhere like C:\Elquines. Nothing was reloaded."
        return false
    }
    return true
}

; While you're in the game, keep track of where your dot is, and if it
; can't be found, say why.
UpdateLiveDot() {
    static shownPlacement := ""
    if (lastPlacement != "" && lastPlacement != shownPlacement) {
        shownPlacement := lastPlacement
        GuiControl, Set:, % PlaceHwnd, % lastPlacement
    }
    if WinActive("ahk_id " SetHwnd) || WinActive("ahk_id " MainHwnd)
        return
    WinGet, gameHwnd, ID, A
    LastGameHwnd := gameHwnd           ; remembered for the map editor
    WinGetTitle, title, ahk_id %gameHwnd%
    VarSetCapacity(rc, 16, 0)
    DllCall("GetClientRect", "Ptr", gameHwnd, "Ptr", &rc)
    where := "Looking in: " SubStr(title, 1, 32) " (" NumGet(rc, 8, "Int") " x " NumGet(rc, 12, "Int") ")"

    if (!FileExist(A_ScriptDir "\mydot.bmp") && !FileExist("me.png")) {
        msg := "The dot picture (Assets\me.png) is missing.`nPut meMSEA.png next to the script and Reload, or use F9 below."
    } else if FindMe() {
        ; Same search the bot itself uses, so if it shows here, the bot sees it too.
        lastDotX := meX, lastDotY := meY
        msg := "X = " meX "      Y = " meY "   (looseness " dotTolNow
            . (dotTolNow >= 45 ? " - loose, check it's really you" : "") ")`n" FloorStatus(meY)
        GuiControl, Set:, % LiveHwnd2, % "X = " meX "      Y = " meY
    } else {
        GuiControl, Set:, % LiveHwnd2, Not found - see the Map tab.
        msg := "Not found (tried up to looseness " Scr.dotMaxTol ").`nIs the minimap open, in the "
            . "top-left corner? Is the game Windowed or Borderless? If so, press F9 with your mouse "
            . "on your dot (see below)."
    }
    GuiControl, Set:, % LiveHwnd, % msg "`n" where
}

; Climb/drop lines from the two floor heights. Order doesn't matter: the
; smaller Y is the top floor. The bot climbs while Y > climbLine (top + 3)
; and drops while Y < dropLine (bottom - 3). If either floor isn't set yet
; (0), the old LowerFloorY / UpperFloorY numbers in Settings.ini are used.
; Returns 1 = floors set, 0 = using the old numbers, 2 = old numbers were the
; wrong way round and have been read correctly.
FloorLines(a, b, ByRef climbLine, ByRef dropLine) {
    if (a > 0 && b > 0) {
        climbLine := Min(a, b) + 3
        dropLine := Max(a, b) - 3
        return 1
    }
    climbLine := Setting("Map", "LowerFloorY", 120)
    dropLine := Setting("Map", "UpperFloorY", 113)
    ; The old Here buttons were easy to press on the wrong floors (climb from the
    ; bottom, drop from the top), e.g. 200 / 143: then no floor can climb or drop.
    ; Read them the right way round: top = drop + 3, bottom = climb - 3.
    if (climbLine - dropLine >= 10) {
        top := dropLine + 3, bottom := climbLine - 3
        climbLine := top + 3, dropLine := bottom - 3
        return 2
    }
    return 0
}

; What the bot would do at height y. Uses the numbers currently in the
; Settings boxes (even before you Save), so Here shows its effect at once.
FloorStatus(y) {
    top := Map.topY, bottom := Map.bottomY
    for i, f in SettingsFields() {
        if (!FieldHwnd.HasKey(i) || (f.key != "TopFloorY" && f.key != "BottomFloorY"))
            continue
        GuiControlGet, v, Set:, % FieldHwnd[i]
        if ErrorLevel
            continue
        if v is not number
            continue
        if (f.key = "TopFloorY")
            top := v
        else
            bottom := v
    }
    floorsSet := FloorLines(top, bottom, low, up)
    climbs := (y > low), drops := (y < up)
    if (floorsSet = 1)
        s := "Floors: top Y " Min(top, bottom) ", bottom Y " Max(top, bottom)
    else if (floorsSet = 2)
        s := "Old floor numbers were swapped; fixed (top Y " low - 3 ", bottom Y " up + 3 "). "
            . "Set Top/Bottom floor Y to be sure."
    else
        s := "Floors not set: press Here for Top floor Y and Bottom floor Y."
    if (top != Map.topY || bottom != Map.bottomY)
        s .= "   (not saved yet)"
    s .= "`nFrom here: " (climbs ? "would climb" : "won't climb (at top)")
        . ", " (drops ? "would drop" : "won't drop (at bottom)")
    if (!climbs && !drops && floorsSet = 1)
        s .= "`nTop and bottom are the same height. Set them on different floors."
    else if (!climbs && !drops)
        s .= "`nSTUCK here with the old numbers. Set the two floors above."
    return s
}

; F10 / F11 in Settings: try one jump up or drop down and report the result.
TestClimb() {
    TestMove("Jump up", K.Up)
}
TestDrop() {
    TestMove("Drop down", K.Down)
}
TestMove(name, arrowKey) {
    before := FindMe() ? meY : "?"
    testingMove := true          ; tests work even while the bot is paused
    KeyDown(arrowKey)
    Sleep 50
    Tap(K.Teleport)
    Sleep 300
    KeyUp(arrowKey)
    testingMove := false
    Sleep 500
    after := FindMe() ? meY : "?"
    if (before = "?" || after = "?")
        result := name ": can't see your dot. Fix that first (Map tab)."
    else if (before = after)
        result := name ": didn't move (Y stayed " before ").`nCheck Up / Down / Teleport on the Keys tab, "
            . "or set Quick tap hold to 30-50 (Advanced tab)."
    else
        result := name ": moved! Y " before " -> " after ".`n" FloorStatus(after)
    GuiControl, Set:, % TestHwnd, % result
    ToolTip, % result
    SetTimer, ClearGrabTip, -4000
}

; F9 in Settings: read the pixels under the mouse, find the yellow dot there,
; and save it as mydot.bmp for the bot to search for from now on.
GrabDot() {
    CoordMode, Mouse, Screen
    MouseGetPos, mx, my
    r := 8, size := 2 * r + 1
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", size, "Int", size, "Ptr")
    oldObj := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcMem, "Int", 0, "Int", 0, "Int", size, "Int", size
        , "Ptr", hdcScreen, "Int", mx - r, "Int", my - r, "UInt", 0x00CC0020)

    ; Read the area and find the box around the bright yellow pixels.
    px := [], minX := size, minY := size, maxX := -1, maxY := -1
    Loop % size
    {
        y := A_Index - 1
        px[y] := []
        Loop % size
        {
            x := A_Index - 1
            bgr := DllCall("GetPixel", "Ptr", hdcMem, "Int", x, "Int", y, "UInt")
            rgb := ((bgr & 0xFF) << 16) | (bgr & 0xFF00) | ((bgr >> 16) & 0xFF)
            px[y][x] := rgb
            if IsDotYellow(rgb) {
                minX := Min(minX, x), maxX := Max(maxX, x)
                minY := Min(minY, y), maxY := Max(maxY, y)
            }
        }
    }
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldObj)
    DllCall("DeleteObject", "Ptr", hbm)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)

    if (maxX < 0) {
        ToolTip, No yellow dot under the mouse. Put the mouse right on your dot and press F9 again.
        SetTimer, ClearGrabTip, -3000
        return
    }
    w := maxX - minX + 1, h := maxY - minY + 1
    if (w > 14 || h > 14) {
        ToolTip, That yellow area is too big to be your dot. Try again on the minimap dot.
        SetTimer, ClearGrabTip, -3000
        return
    }
    ; Keep only the yellow pixels; everything else becomes "ignore" (magenta).
    dot := []
    Loop % h
    {
        y := minY + A_Index - 1
        row := []
        Loop % w
        {
            c := px[y][minX + A_Index - 1]
            row.Push(IsDotYellow(c) ? c : 0xFF00FF)
        }
        dot.Push(row)
    }
    SaveBmp24(A_ScriptDir "\mydot.bmp", dot, w, h)
    ShowDotState()
    if FindMe()
        ToolTip, % "Got it! Learned your " w "x" h " dot. It's at X " meX ", Y " meY "."
    else
        ToolTip, % "Learned your " w "x" h " dot, but it's outside the minimap area. "
            . "Raise Minimap area width/height on the Advanced tab."
    SetTimer, ClearGrabTip, -4000
}

ClearGrabTip() {
    ToolTip
}

IsDotYellow(rgb) {
    r := (rgb >> 16) & 0xFF, g := (rgb >> 8) & 0xFF, b := rgb & 0xFF
    return (r >= 200 && g >= 180 && b <= 110)
}

; Write a small 24-bit .bmp file. rows[y][x] are 0xRRGGBB colours (1-based).
SaveBmp24(path, rows, w, h) {
    rowSize := ((w * 3 + 3) // 4) * 4
    total := 54 + rowSize * h
    VarSetCapacity(buf, total, 0)
    NumPut(0x4D42, buf, 0, "UShort"), NumPut(total, buf, 2, "UInt"), NumPut(54, buf, 10, "UInt")
    NumPut(40, buf, 14, "UInt"), NumPut(w, buf, 18, "Int"), NumPut(h, buf, 22, "Int")
    NumPut(1, buf, 26, "UShort"), NumPut(24, buf, 28, "UShort"), NumPut(rowSize * h, buf, 34, "UInt")
    Loop % h
    {
        src := rows[h - A_Index + 1]          ; BMP rows are stored bottom-up
        rowStart := 54 + (A_Index - 1) * rowSize
        Loop % w
        {
            c := src[A_Index], off := rowStart + (A_Index - 1) * 3
            NumPut(c & 0xFF, buf, off, "UChar")
            NumPut((c >> 8) & 0xFF, buf, off + 1, "UChar")
            NumPut((c >> 16) & 0xFF, buf, off + 2, "UChar")
        }
    }
    f := FileOpen(path, "w")
    f.RawWrite(buf, total)
    f.Close()
}

; Show a short explanation when the mouse is over a setting.
ShowFieldHelp(wParam, lParam, msg, hwnd) {
    static last := 0
    if (hwnd = last)
        return
    last := hwnd
    if HelpByHwnd.HasKey(hwnd)
        ToolTip % HelpByHwnd[hwnd]
    else
        ToolTip
}

; =====================================================================
;  7b. MAP EDITOR - a picture of your minimap with draggable lines
; =====================================================================
; Opened with the Map button. Shows the minimap area of the game window
; (Advanced > Minimap area) twice as big, with a line for every position
; setting of the selected class: vertical lines for X (ends, edges, drop
; and skill spots), horizontal lines for the floors, and numbered markers
; for the 3 summon spots. Drag them where you want, then Save.

; The game window: MapleStory.exe, or the last game window the dot was
; seen in, if the game runs under another name.
FindGameWindow() {
    if (h := WinExist("ahk_exe MapleStory.exe"))
        return h
    if (h := WinExist("MapleStory"))
        return h
    return (LastGameHwnd && WinExist("ahk_id " LastGameHwnd)) ? LastGameHwnd : 0
}

; Copies the minimap area of the game window off the screen, scale x bigger.
; Returns a bitmap handle; w / h get the size of the area in game pixels.
CaptureMinimap(gameHwnd, scale, ByRef w, ByRef h) {
    VarSetCapacity(pt, 8, 0)
    DllCall("ClientToScreen", "Ptr", gameHwnd, "Ptr", &pt)
    sx := NumGet(pt, 0, "Int") + Scr.left, sy := NumGet(pt, 4, "Int") + Scr.top
    w := Min(Scr.right, Scr.dotRight) - Scr.left, h := Min(Scr.bottom, Scr.dotBottom) - Scr.top
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", w * scale, "Int", h * scale, "Ptr")
    oldObj := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hbm, "Ptr")
    DllCall("SetStretchBltMode", "Ptr", hdcMem, "Int", 3)
    DllCall("StretchBlt", "Ptr", hdcMem, "Int", 0, "Int", 0, "Int", w * scale, "Int", h * scale
        , "Ptr", hdcScreen, "Int", sx, "Int", sy, "Int", w, "Int", h, "UInt", 0x00CC0020)
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldObj)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    return hbm
}

FindField(sec, key) {
    for _, f in SettingsFields()
        if (f.sec = sec && f.key = key)
            return f
    return ""
}

OpenMapEditor() {
    global MapEdList
    gameHwnd := FindGameWindow()
    if (!gameHwnd) {
        MsgBox, 48, Map editor, % "Couldn't find the MapleStory window. Open the game (Windowed or "
            . "Borderless), click into it once, then press Map again."
        return
    }
    scale := 2
    hbm := CaptureMinimap(gameHwnd, scale, w, h)
    pw := w * scale, ph := h * scale

    Gui, Ed:Destroy
    MapEd := {scale: scale, w: w, h: h, x0: 12, y0: 12, items: [], byHwnd: {}}
    Gui, Ed:New, +HwndMapEdHwnd -DPIScale -MinimizeBox, % "Elquines map - " ClassDisplay
    Gui, Ed:Color, 1F2937
    Gui, Ed:Font, s9 cE5E7EB, Segoe UI
    Gui, Ed:Add, Picture, x12 y12 w%pw% h%ph% +0x4000000 +Border hwndhPic
    MapEd.pic := hPic
    GuiControl, Ed:, % hPic, % "HBITMAP:" hbm

    lx := 12 + pw + 14, lvh := ph - 150
    Gui, Ed:Add, Text, x%lx% y12 w270, % "Drag the lines and markers onto the right places, then "
        . "Save. Vertical = X positions, horizontal = floors, white squares = "
        . ClassOpt.summonName " spots."
    Gui, Ed:Add, ListView, x%lx% y+8 w270 h%lvh% -Multi NoSortHdr vMapEdList, Setting|Value
    LV_ModifyCol(1, 170), LV_ModifyCol(2, 80)
    Gui, Ed:Add, Button, x%lx% y+10 w270 h32 gMapEdSaveBtn Default, Save
    Gui, Ed:Add, Button, x%lx% y+6 w132 h28 gMapEdRecapture, New picture (F12)
    Gui, Ed:Add, Button, x+6 w132 h28 gEdGuiClose, Close

    ; One line per X / floor setting on the Map tab (core + class spots).
    palette := ["F87171", "FBBF24", "34D399", "60A5FA", "A78BFA", "F472B6", "2DD4BF", "FB923C", "E879F9", "94A3B8"]
    n := 0
    for _, f in SettingsFields()
        if (f.tab = "Map" && (f.type = "posx" || f.type = "posy"))
            n++, MapEdAddLine(f, (f.type = "posx") ? "x" : "y", palette[Mod(n - 1, palette.Length()) + 1], n)
    ; One marker per summon spot (its X and Y settings together).
    Loop 3
        if ((fx := FindField("Summons", "Janus" A_Index "X")) && (fy := FindField("Summons", "Janus" A_Index "Y")))
            MapEdAddMarker(A_Index, fx, fy)

    OnMessage(0x201, "MapEdMouseDown")
    Hotkey, F12, MapEdRecapture, On UseErrorLevel
    Gui, Ed:Show, % "x" (A_ScreenWidth - (lx + 300) - 30) " y60 AutoSize"
}

MapEdAddLine(f, kind, color, n) {
    v := Setting(f.sec, f.key, f.def) + 0
    it := {f: f, kind: kind, n: n, value: v, unset: (kind = "y" && v <= 0)}
    if (it.unset)        ; floor not set yet: start it a third / two thirds down
        it.value := Scr.top + Round(MapEd.h * (f.key = "TopFloorY" ? 0.33 : 0.66))
    Gui, Ed:Add, Progress, x0 y0 w3 h3 Background%color% hwndhLine
    Gui, Ed:Font, s8 Bold c%color%, Segoe UI
    Gui, Ed:Add, Text, x0 y0 +0x100 hwndhLab, % f.label
    Gui, Ed:Font, s9 Norm cE5E7EB, Segoe UI
    it.line := hLine, it.lab := hLab
    MapEdAddRow(it, f.label)
    MapEdPlace(it)
}

MapEdAddMarker(n, fx, fy) {
    vx := Setting(fx.sec, fx.key, fx.def) + 0, vy := Setting(fy.sec, fy.key, fy.def) + 0
    it := {kind: "pt", n: n, fx: fx, fy: fy, vx: vx, vy: vy, yZero: (vy <= 0)}
    if (it.yZero) {      ; Y = 0 means "climb to the top floor": show it on the top floor
        it.vy := Scr.top + 10
        for _, other in MapEd.items
            if (other.kind = "y" && other.f.key = "TopFloorY" && !other.unset)
                it.vy := other.value
    }
    Gui, Ed:Add, Progress, x0 y0 w10 h10 BackgroundFFFFFF hwndhLine
    Gui, Ed:Font, s8 Bold cFFFFFF, Segoe UI
    Gui, Ed:Add, Text, x0 y0 +0x100 hwndhLab, % n
    Gui, Ed:Font, s9 Norm cE5E7EB, Segoe UI
    it.line := hLine, it.lab := hLab
    MapEdAddRow(it, ClassOpt.summonName " spot " n)
    MapEdPlace(it)
}

MapEdAddRow(it, name) {
    Gui, Ed:Default
    Gui, Ed:ListView, MapEdList
    it.row := LV_Add("", name, "")
    MapEd.items.Push(it)
    MapEd.byHwnd[it.line + 0] := it, MapEd.byHwnd[it.lab + 0] := it
}

; Puts an item's line / marker and label where its value says.
MapEdPlace(it) {
    s := MapEd.scale, x0 := MapEd.x0, y0 := MapEd.y0
    if (it.kind = "x") {
        x := x0 + (it.value - Scr.left) * s
        GuiControl, Ed:MoveDraw, % it.line, % "x" x - 1 " y" y0 " w3 h" MapEd.h * s
        GuiControl, Ed:MoveDraw, % it.lab, % "x" x + 4 " y" y0 + 4 + Mod(it.n - 1, 7) * 17
    } else if (it.kind = "y") {
        y := y0 + (it.value - Scr.top) * s
        GuiControl, Ed:MoveDraw, % it.line, % "x" x0 " y" y - 1 " w" MapEd.w * s " h3"
        GuiControl, Ed:MoveDraw, % it.lab, % "x" x0 + 6 " y" y - 19
    } else {
        x := x0 + (it.vx - Scr.left) * s, y := y0 + (it.vy - Scr.top) * s
        GuiControl, Ed:MoveDraw, % it.line, % "x" x - 5 " y" y - 5 " w10 h10"
        GuiControl, Ed:MoveDraw, % it.lab, % "x" x + 8 " y" y - 9
    }
    Gui, Ed:Default
    Gui, Ed:ListView, MapEdList
    if (it.kind = "pt")
        txt := "X " it.vx ", Y " (it.yZero ? "top" : it.vy)
    else
        txt := (it.kind = "y" && it.unset) ? "not set" : it.value
    LV_Modify(it.row, "Col2", txt)
}

; Dragging: while the mouse button is held on a line, marker or label,
; it follows the mouse (lines only along their own direction).
MapEdMouseDown(wParam, lParam, msg, hwnd) {
    if (!IsObject(MapEd.byHwnd) || !MapEd.byHwnd.HasKey(hwnd + 0))
        return
    it := MapEd.byHwnd[hwnd + 0]
    CoordMode, Mouse, Client
    s := MapEd.scale
    while GetKeyState("LButton", "P") {
        MouseGetPos, mx, my
        vx := Scr.left + Round((mx - MapEd.x0) / s), vy := Scr.top + Round((my - MapEd.y0) / s)
        vx := Max(Scr.left, Min(Scr.left + MapEd.w, vx)), vy := Max(Scr.top, Min(Scr.top + MapEd.h, vy))
        if (it.kind = "x")
            it.value := vx
        else if (it.kind = "y")
            it.value := vy, it.unset := false
        else
            it.vx := vx, it.vy := vy, it.yZero := false
        MapEdPlace(it)
        Sleep 20
    }
    return 0
}

MapEdSaveBtn:
    MapEdSave()
return

; Writes every line / marker to the class's settings and uses them at once.
MapEdSave() {
    topV := 0, bottomV := 0
    for _, it in MapEd.items {
        if (it.kind = "pt") {
            IniWrite, % it.vx, % SettingFile(it.fx.sec, it.fx.key), % it.fx.sec, % it.fx.key
            IniWrite, % (it.yZero ? 0 : it.vy), % SettingFile(it.fy.sec, it.fy.key), % it.fy.sec, % it.fy.key
        } else if !(it.kind = "y" && it.unset) {
            IniWrite, % it.value, % SettingFile(it.f.sec, it.f.key), % it.f.sec, % it.f.key
            if (it.f.key = "TopFloorY")
                topV := it.value
            if (it.f.key = "BottomFloorY")
                bottomV := it.value
        }
    }
    ; Keep the old climb/drop numbers in step, like the Settings window does.
    if (topV > 0 && bottomV > 0) {
        FloorLines(topV, bottomV, climbLine, dropLine)
        IniWrite, %climbLine%, %GeneralFile%, Map, LowerFloorY
        IniWrite, %dropLine%, %GeneralFile%, Map, UpperFloorY
    }
    ; An open Settings window still has the old numbers: close it so it
    ; can't save them back over these.
    Gosub, SetGuiClose
    LoadSettings()
    ToolTip, Map saved - the bot uses it straight away.
    SetTimer, ClearGrabTip, -2500
}

; New picture: from the button, or F12 pressed in the game.
MapEdRecapture(params*) {
    if !WinExist("ahk_id " MapEdHwnd)
        return
    gameHwnd := WinActive("ahk_id " MapEdHwnd) ? FindGameWindow() : WinExist("A")
    if (!gameHwnd)
        return
    Gui, Ed:Hide                         ; so the editor isn't in the picture
    Sleep 150
    hbm := CaptureMinimap(gameHwnd, MapEd.scale, w, h)
    Gui, Ed:Show, NA
    GuiControl, Ed:, % MapEd.pic, % "HBITMAP:" hbm
    for _, it in MapEd.items             ; draw the lines back on top
        MapEdPlace(it)
}

EdGuiClose:
EdGuiEscape:
    Hotkey, F12, Off, UseErrorLevel
    Gui, Ed:Destroy
    MapEd := {}
return

; =====================================================================
;  8. LIBRARY - Interception wrapper (unchanged from the original
;     except the DLL path also works when running the .ahk directly)
; =====================================================================
CLR_LoadLibrary(AssemblyName, AppDomain=0) {
if !AppDomain
AppDomain := CLR_GetDefaultDomain()
e := ComObjError(0)
Loop 1 {
if assembly := AppDomain.Load_2(AssemblyName)
break
static _null := ComObject(13,0)
args := ComObjArray(0xC, 1),  args[0] := AssemblyName
typeofAssembly := AppDomain.GetType().Assembly.GetType()
if assembly := typeofAssembly.InvokeMember_3("LoadWithPartialName", 0x158, _null, _null, args)
break
if assembly := typeofAssembly.InvokeMember_3("LoadFrom", 0x158, _null, _null, args)
break
}
ComObjError(e)
return assembly
}
CLR_CreateObject(Assembly, TypeName, Args*) {
if !(argCount := Args.MaxIndex())
return Assembly.CreateInstance_2(TypeName, true)
vargs := ComObjArray(0xC, argCount)
Loop % argCount
vargs[A_Index-1] := Args[A_Index]
static Array_Empty := ComObjArray(0xC,0), _null := ComObject(13,0)
return Assembly.CreateInstance_3(TypeName, true, 0, _null, vargs, _null, Array_Empty)
}
CLR_CompileC#(Code, References="", AppDomain=0, FileName="", CompilerOptions="") {
return CLR_CompileAssembly(Code, References, "System", "Microsoft.CSharp.CSharpCodeProvider", AppDomain, FileName, CompilerOptions)
}
CLR_CompileVB(Code, References="", AppDomain=0, FileName="", CompilerOptions="") {
return CLR_CompileAssembly(Code, References, "System", "Microsoft.VisualBasic.VBCodeProvider", AppDomain, FileName, CompilerOptions)
}
CLR_StartDomain(ByRef AppDomain, BaseDirectory="") {
static _null := ComObject(13,0)
args := ComObjArray(0xC, 5), args[0] := "", args[2] := BaseDirectory, args[4] := ComObject(0xB,false)
AppDomain := CLR_GetDefaultDomain().GetType().InvokeMember_3("CreateDomain", 0x158, _null, _null, args)
return A_LastError >= 0
}
CLR_StopDomain(ByRef AppDomain) {
DllCall("SetLastError", "uint", hr := DllCall(NumGet(NumGet(0+RtHst:=CLR_Start())+20*A_PtrSize), "ptr", RtHst, "ptr", ComObjValue(AppDomain))), AppDomain := ""
return hr >= 0
}
CLR_Start(Version="") {
static RtHst := 0
if RtHst
return RtHst
EnvGet SystemRoot, SystemRoot
if Version =
Loop % SystemRoot "\Microsoft.NET\Framework" (A_PtrSize=8?"64":"") "\*", 2
if (FileExist(A_LoopFileFullPath "\mscorlib.dll") && A_LoopFileName > Version)
Version := A_LoopFileName
if DllCall("mscoree\CorBindToRuntimeEx", "wstr", Version, "ptr", 0, "uint", 0
, "ptr", CLR_GUID(CLSID_CorRuntimeHost, "{CB2F6723-AB3A-11D2-9C40-00C04FA30A3E}")
, "ptr", CLR_GUID(IID_ICorRuntimeHost,  "{CB2F6722-AB3A-11D2-9C40-00C04FA30A3E}")
, "ptr*", RtHst) >= 0
DllCall(NumGet(NumGet(RtHst+0)+10*A_PtrSize), "ptr", RtHst)
return RtHst
}
CLR_GetDefaultDomain() {
static defaultDomain := 0
if !defaultDomain {
if DllCall(NumGet(NumGet(0+RtHst:=CLR_Start())+13*A_PtrSize), "ptr", RtHst, "ptr*", p:=0) >= 0
defaultDomain := ComObject(p), ObjRelease(p)
}
return defaultDomain
}
CLR_CompileAssembly(Code, References, ProviderAssembly, ProviderType, AppDomain=0, FileName="", CompilerOptions="") {
if !AppDomain
AppDomain := CLR_GetDefaultDomain()
if !(asmProvider := CLR_LoadLibrary(ProviderAssembly, AppDomain))
|| !(codeProvider := asmProvider.CreateInstance(ProviderType))
|| !(codeCompiler := codeProvider.CreateCompiler())
return 0
if !(asmSystem := (ProviderAssembly="System") ? asmProvider : CLR_LoadLibrary("System", AppDomain))
return 0
StringSplit, Refs, References, |, %A_Space%%A_Tab%
aRefs := ComObjArray(8, Refs0)
Loop % Refs0
aRefs[A_Index-1] := Refs%A_Index%
prms := CLR_CreateObject(asmSystem, "System.CodeDom.Compiler.CompilerParameters", aRefs)
, prms.OutputAssembly          := FileName
, prms.GenerateInMemory        := FileName=""
, prms.GenerateExecutable      := SubStr(FileName,-3)=".exe"
, prms.CompilerOptions         := CompilerOptions
, prms.IncludeDebugInformation := true
compilerRes := codeCompiler.CompileAssemblyFromSource(prms, Code)
if error_count := (errors := compilerRes.Errors).Count {
error_text := ""
Loop % error_count
error_text .= ((e := errors.Item[A_Index-1]).IsWarning ? "Warning " : "Error ") . e.ErrorNumber " on line " e.Line ": " e.ErrorText "`n`n"
MsgBox, 16, Compilation Failed, %error_text%
return 0
}
return compilerRes[FileName="" ? "CompiledAssembly" : "PathToAssembly"]
}
CLR_GUID(ByRef GUID, sGUID) {
VarSetCapacity(GUID, 16, 0)
return DllCall("ole32\CLSIDFromString", "wstr", sGUID, "ptr", &GUID) >= 0 ? &GUID : ""
}
class ManualColdIntervention {
_contextManagers := {}
__New() {
bitness := A_PtrSize == 8 ? "x64" : "x86"
dllName := "Intervention.dll"
dllFile := A_ScriptDir "\Assets\Lib\" bitness "\" dllName
if (!FileExist(dllFile)) {
MsgBox % "Unable to find " dllFile ", exiting...`nYou should extract both x86 and x64 folders from the library folder in Intervention.zip into AHI's lib folder."
ExitApp
}
hModule := DllCall("LoadLibrary", "Str", dllFile, "Ptr")
if (hModule == 0) {
this_bitness := A_PtrSize == 8 ? "64-bit" : "32-bit"
other_bitness := A_PtrSize == 4 ? "64-bit" : "32-bit"
MsgBox % "Bitness of " dllName " does not match bitness of AHK.`nAHK is " this_bitness ", but " dllName " is " other_bitness "."
ExitApp
}
DllCall("FreeLibrary", "Ptr", hModule)
dllName := "ManualColdIntervention.dll"
dllFile := A_ScriptDir "\Assets\Lib\" dllName
hintMessage := "Try right-clicking " dllFile ", select Properties, and if there is an 'Unblock' checkbox, tick it`nAlternatively, running Unblocker.ps1 in the lib folder (ideally as admin) can do this for you."
if (!FileExist(dllFile)) {
MsgBox % "Unable to find " dllFile ", exiting..."
ExitApp
}
asm := CLR_LoadLibrary(dllFile)
try {
this.Instance := asm.CreateInstance("ManualColdIntervention.Manager")
}
catch {
MsgBox % dllName " failed to load`n`n" hintMessage
ExitApp
}
if (this.Instance.OkCheck() != "OK") {
MsgBox % dllName " loaded but check failed!`n`n" hintMessage
ExitApp
}
}
GetInstance() {
return this.Instance
}
SendKeyEvent(id, code, state) {
this.Instance.SendKeyEvent(id, code, state)
}
SendMouseButtonEvent(id, btn, state) {
this.Instance.SendMouseButtonEvent(id, btn, state)
}
SendMouseButtonEventAbsolute(id, btn, state, x, y) {
this.Instance.SendMouseButtonEventAbsolute(id, btn, state, x, y)
}
SendMouseMove(id, x, y) {
this.Instance.SendMouseMove(id, x, y)
}
SendMouseMoveRelative(id, x, y) {
this.Instance.SendMouseMoveRelative(id, x, y)
}
SendMouseMoveAbsolute(id, x, y) {
this.Instance.SendMouseMoveAbsolute(id, x, y)
}
SetState(state){
this.Instance.SetState(state)
}
MoveCursor(x, y, cm := "Screen", mouseId := -1){
if (mouseId == -1)
mouseId := 11
oldMode := A_CoordModeMouse
CoordMode, Mouse, % cm
Loop {
MouseGetPos, cx, cy
dx := this.GetDirection(cx, x)
dy := this.GetDirection(cy, y)
if (dx == 0 && dy == 0)
break
this.SendMouseMove(mouseId, dx, dy)
}
CoordMode, Mouse, % oldMode
}
GetDirection(cp, dp){
d := dp - cp
if (d > 0)
return 1
if (d < 0)
return -1
return 0
}
GetDeviceId(IsMouse, VID, PID, instance := 1) {
static devType := {0: "Keyboard", 1: "Mouse"}
dev := this.Instance.GetDeviceId(IsMouse, VID, PID, instance)
if (dev == 0) {
MsgBox % "Could not get " devType[isMouse] " with VID " VID ", PID " PID ", Instance " instance
ExitApp
}
return dev
}
GetDeviceIdFromHandle(isMouse, handle, instance := 1) {
static devType := {0: "Keyboard", 1: "Mouse"}
dev := this.Instance.GetDeviceIdFromHandle(IsMouse, handle, instance)
if (dev == 0) {
MsgBox % "Could not get " devType[isMouse] " with Handle " handle ", Instance " instance
ExitApp
}
return dev
}
GetKeyboardId(VID, PID, instance := 1) {
return this.GetDeviceId(false, VID, PID, instance)
}
GetMouseId(VID, PID, instance := 1) {
return this.GetDeviceId(true, VID, PID, instance)
}
GetKeyboardIdFromHandle(handle, instance := 1) {
return this.GetDeviceIdFromHandle(false, handle, instance)
}
GetMouseIdFromHandle(handle, instance := 1) {
return this.GetDeviceIdFromHandle(true, handle, instance)
}
GetDeviceList() {
DeviceList := {}
arr := this.Instance.GetDeviceList()
for v in arr {
DeviceList[v.id] := { ID: v.id, VID: v.vid, PID: v.pid, IsMouse: v.IsMouse, Handle: v.Handle }
}
return DeviceList
}
SubscribeKey(id, code, block, callback, concurrent := false) {
this.Instance.SubscribeKey(id, code, block, callback, concurrent)
}
UnsubscribeKey(id, code){
this.Instance.UnsubscribeKey(id, code)
}
SubscribeKeyboard(id, block, callback, concurrent := false) {
this.Instance.SubscribeKeyboard(id, block, callback, concurrent)
}
UnsubscribeKeyboard(id){
this.Instance.UnsubscribeKeyboard(id)
}
SubscribeMouseButton(id, btn, block, callback, concurrent := false) {
this.Instance.SubscribeMouseButton(id, btn, block, callback, concurrent)
}
UnsubscribeMouseButton(id, btn){
this.Instance.UnsubscribeMouseButton(id, btn)
}
SubscribeMouseButtons(id, block, callback, concurrent := false) {
this.Instance.SubscribeMouseButtons(id, block, callback, concurrent)
}
UnsubscribeMouseButtons(id){
this.Instance.UnsubscribeMouseButtons(id)
}
SubscribeMouseMove(id, block, callback, concurrent := false) {
this.Instance.SubscribeMouseMove(id, block, callback, concurrent)
}
UnsubscribeMouseMove(id){
this.Instance.UnsubscribeMouseMove(id)
}
SubscribeMouseMoveRelative(id, block, callback, concurrent := false) {
this.Instance.SubscribeMouseMoveRelative(id, block, callback, concurrent)
}
UnsubscribeMouseMoveRelative(id){
this.Instance.UnsubscribeMouseMoveRelative(id)
}
SubscribeMouseMoveAbsolute(id, block, callback, concurrent := false) {
this.Instance.SubscribeMouseMoveAbsolute(id, block, callback, concurrent)
}
UnsubscribeMouseMoveAbsolute(id){
this.Instance.UnsubscribeMouseMoveAbsolute(id)
}
CreateContextManager(id) {
if (this._contextManagers.HasKey(id)) {
Msgbox % "ID " id " already has a Context Manager"
ExitApp
}
cm := new this.ContextManager(this, id)
this._contextManagers[id] := cm
return cm
}
RemoveContextManager(id) {
if (!this._contextManagers.HasKey(id)) {
Msgbox % "ID " id " does not have a Context Manager"
ExitApp
}
this._contextManagers[id].Remove()
this._contextManagers.Delete(id)
return cm
}
class ContextManager {
IsActive := 0
__New(parent, id) {
this.parent := parent
this.id := id
result := this.parent.Instance.SetContextCallback(id, this.OnContextCallback.Bind(this))
}
OnContextCallback(state) {
Sleep 0
this.IsActive := state
}
Remove(){
this.parent.Instance.RemoveContextCallback(this.id)
}
}
}

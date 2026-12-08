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
global MapView := {}, LastGameHwnd := 0
global JanusPending := {}, JanusTried := {}, JanusLap := 0, JanusCdStarted := false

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
Gui, Add, Button, x+4 w74 h28 gOnMap vMapBtn, Map >>
Gui, Add, Button, x+4 w74 h28 gOnReload, Reload
Gui, Add, Checkbox, xm y+14 gOnAlarmToggle vAlarmBox Checked, Alarms
Gui, Add, Checkbox, xm y+10 gOnExpToggle vExpBox, EXP items
Gui, Add, DropDownList, x+8 yp-4 w64 gOnExpTimer vExpTimer, 30m||15m
MapPanelBuild()                     ; the Map panel, hidden until Map is pressed
Gui, 1:Font, s9 Norm c374151, Segoe UI
GuiControl, ChooseString, ClassPick, % ClassDisplay
GuiControl, ChooseString, KbPick, % hid
Gui, Show, x25 y560 NoActivate AutoSize, % "Elquines " AppVersion " - " ClassDisplay
SetStatus("Stopped")

Gosub, OnAlarmToggle
CheckPopups()
; MapleStory usually runs as administrator; then F7 / F8 only work while the
; game is in front if this app does too.
if !A_IsAdmin
    TrayTip, Elquines, Not running as administrator: F7 / F8 may not work while the game is in front. Right-click Elquines and pick Run as administrator.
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
        if (botRunning) {
            ; Resume from the window's button leaves this window in front:
            ; the bot's keys would land here, not in the game.
            GameToFront()
            ; start keys again, after the same wait as at start
            SetTimer, ResumeStartKeys, % -Max(1, Tm.startKeyDelay)
        }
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
    ; Already running: Start just resumes it if it's paused.
    if (botRunning) {
        if (botPaused)
            TogglePause()
        else
            GameToFront()
        return
    }
    botPaused := false, botRunning := true
    GameToFront()
    SetStatus("Running")
    GuiControl, 1:, PauseBtn, % "Pause   " HK.pause
    ; The lap runs in a thread of its own. If it ran here, inside the Start
    ; button's (or F7's) thread, pressing Start / F7 again couldn't get
    ; through while it runs, so they couldn't resume a pause.
    SetTimer, BotMain, -1
}

; Keys go to the window in front: make that the game, not this window. And
; keep this window off the minimap, or the bot can't see your dot under it.
GameToFront() {
    if !(gameHwnd := FindGameWindow())
        return
    WinActivate, ahk_id %gameHwnd%
    WinWaitActive, ahk_id %gameHwnd%,, 1
    MainOffMinimap(gameHwnd)
}

; Moves the main window (with the Map panel, if it's open) out of the part
; of the game window where the dot is searched for: below it if it fits,
; otherwise to its right.
MainOffMinimap(gameHwnd) {
    ; the search area is in client pixels (CoordMode Pixel, Client)
    VarSetCapacity(pt, 8, 0)
    DllCall("ClientToScreen", "Ptr", gameHwnd, "Ptr", &pt)
    gx := NumGet(pt, 0, "Int"), gy := NumGet(pt, 4, "Int")
    ax := gx + Scr.left, ay := gy + Scr.top
    ar := gx + Min(Scr.right, Scr.dotRight), ab := gy + Min(Scr.bottom, Scr.dotBottom)
    WinGetPos, wx, wy, ww, wh, % "ahk_id " MainHwnd
    if (wx = "" || wx >= ar || wx + ww <= ax || wy >= ab || wy + wh <= ay)
        return
    SysGet, wa, MonitorWorkArea
    if (ab + 8 + wh <= waBottom)
        WinMove, % "ahk_id " MainHwnd,, %wx%, % ab + 8
    else if (ar + 8 + ww <= waRight)
        WinMove, % "ahk_id " MainHwnd,, % ar + 8, %wy%
    else
        WinMove, % "ahk_id " MainHwnd,, %wx%, % Max(waTop, waBottom - wh)
}

; The start sequence and the class's lap (see StartBot).
BotMain() {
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
    JanusPending := {}, JanusTried := {}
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

; Skills tab > Start keys (e.g. R): pressed when the bot starts and on
; resume. One quick tap was often lost: the game ignores a skill key while
; the character is still in Origin's animation, walking or teleporting. So
; the movement keys are let go first, and each key is pressed 3 times,
; spread over about 1.5 s (like Origin and buffs, which are pressed 3 times).
PressStartKeys() {
    keys := []
    Loop 2
        if (K["Start" A_Index] != "")
            keys.Push(K["Start" A_Index])
    if !keys.Length()
        return
    ReleaseMoveKeys()
    Sleep 400
    for _, key in keys {
        Loop 3
        {
            Random, hold, % Tm.buffMin, % Tm.buffMax
            HoldKey(key, hold)
            Random, gap, 550, 700
            Sleep % gap
        }
    }
}

; Walk left attacking until the dot is at targetX or further left.
; onlyAttackWhenMoving: skip attacks while stuck against something.
; A Sol Janus spot passed on the way is placed there and then.
WalkLeftTo(targetX, onlyAttackWhenMoving := false, maxSteps := "") {
    steps := 0, maxSteps := (maxSteps = "") ? Lim.walk : maxSteps
    while (FindMe() && meX > targetX) {
        lastX := meX
        KeyDown(K.Left), KeyDown(K.Teleport)
        Sleep 250
        if (!onlyAttackWhenMoving || (FindMe() && lastX - meX > 8))
            AttackStep()
        JumpUpIfOnBottom(K.Left)
        if FindMe()
            JanusTryHere(lastX)
        if (++steps > maxSteps)
            break
    }
    KeyUp(K.Left), KeyUp(K.Teleport)
}

; Walk right attacking until the dot is at targetX or further right.
WalkRightTo(targetX, jumpIfOnBottom, maxSteps) {
    steps := 0
    while (FindMe() && meX < targetX) {
        lastX := meX
        KeyDown(K.Right), KeyDown(K.Teleport)
        Sleep 100
        Tap(K.Attack)
        Sleep 475
        if (jumpIfOnBottom)
            JumpUpIfOnBottom(K.Right)
        if FindMe()
            JanusTryHere(lastX)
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

; One teleport up (K.Up) or down (K.Down). True if it worked, i.e. the dot
; is now on another floor.
FloorStep(arrowKey) {
    before := FindMe() ? meY : ""
    TeleportStep(arrowKey)
    if (before = "" || !FindMe())
        return false
    return (arrowKey = K.Up) ? (before - meY >= 3) : (meY - before >= 3)
}

; Teleporting up or down didn't work from here: the next floor is too far.
; Going down: a normal drop through the platform first (Down + Jump).
; Then: a short walk to one side and try again, then a longer one to the
; other side, and so on, until a floor change works (walking off a ledge
; counts). Stays between the map's edges. True if the floor changed.
Unstick(dir) {
    arrow := (dir = "up") ? K.Up : K.Down
    if (dir = "down" && K.Jump != "" && FindMe()) {
        y0 := meY
        KeyDown(K.Down)
        Sleep 60
        Tap(K.Jump)
        Sleep 80
        KeyUp(K.Down)
        Sleep 600                              ; time to fall
        if (FindMe() && meY - y0 >= 3)
            return true
    }
    side := (FindMe() && meX > (Map.leftEnd + Map.rightEnd) / 2) ? -1 : 1   ; towards the middle first
    for _, ms in [300, 600, 900, 1200] {
        if FindMe() {
            if (meX <= Map.leftNudge)
                side := 1
            else if (meX >= Map.rightNudge)
                side := -1
        }
        y0 := FindMe() ? meY : ""
        key := (side > 0) ? K.Right : K.Left
        KeyDown(key), KeyDown(K.Teleport)
        Sleep % ms
        KeyUp(K.Teleport), KeyUp(key)
        Sleep 150
        if (y0 != "" && FindMe() && ((dir = "up") ? y0 - meY >= 3 : meY - y0 >= 3))
            return true
        if FloorStep(arrow)
            return true
        side := -side
    }
    return false
}

; Teleport down until on the bottom floor. If a teleport doesn't get
; anywhere, drop normally or find another way down (Unstick).
DropDown() {
    tries := 0
    while (FindMe() && meY < Map.upperY && tries++ < Lim.drop) {
        if FloorStep(K.Down) {
            if FindMe()
                JanusTryHere()
        } else if !Unstick("down") {
            break
        }
    }
}

; Teleport up until on the top floor; if a teleport doesn't get anywhere,
; walk to a spot where it does (Unstick).
ClimbUp(maxTries) {
    tries := 0
    while (FindMe() && meY > Map.lowerY && tries++ < maxTries) {
        if FloorStep(K.Up) {
            if FindMe()
                JanusTryHere()
        } else if !Unstick("up") {
            break
        }
    }
}

; Teleport up or down to height ty (within ytol). Stops instead of bouncing:
; once it has gone past ty and back, there's no floor at that height here.
; unstick: if a teleport fails, look for another way (else give up).
MoveToFloor(ty, ytol, maxTries, unstick) {
    tries := 0, lastDir := "", flips := 0
    while (FindMe() && Abs(meY - ty) > ytol && tries++ < maxTries) {
        dir := (meY > ty) ? "up" : "down"
        if (lastDir != "" && dir != lastDir && ++flips >= 2)
            break
        lastDir := dir
        if !FloorStep((dir = "up") ? K.Up : K.Down)
            if (!unstick || !Unstick(dir))
                break
    }
    return (FindMe() && Abs(meY - ty) <= ytol)
}

; On a summon spot's floor? ty = 0 means "the top floor".
OnSpotFloor(ty, ytol) {
    return (ty > 0) ? Abs(meY - ty) <= ytol : meY <= Map.lowerY
}

; Line up X with tx: teleport steps to get close, then small plain-walking
; steps (no Teleport). True if X and the floor are both right.
LineUpX(tx, ty, ytol) {
    steps := 0
    while (FindMe() && Abs(meX - tx) > 12 && steps++ < Lim.walk) {
        dirKey := (meX < tx) ? K.Right : K.Left
        KeyDown(dirKey), KeyDown(K.Teleport)
        Sleep 150
        KeyUp(dirKey), KeyUp(K.Teleport)
        Sleep 150
    }
    steps := 0
    while (FindMe() && Abs(meX - tx) > Map.placeTol && steps++ < Lim.place) {
        HoldKey((meX < tx) ? K.Right : K.Left, Tm.fineStep)
        Sleep 80
    }
    return (FindMe() && Abs(meX - tx) <= Map.placeTol && OnSpotFloor(ty, ytol))
}

ReleaseMoveKeys() {
    for _, key in [K.Left, K.Right, K.Up, K.Down, K.Teleport]
        KeyUp(key)
}

; ---- Sol Janus, placed on the way --------------------------------------
; At the start of a lap (JanusLapStart), if Sol Janus is ready, its spots
; are "to place". While the bot walks, climbs and drops, every step checks
; JanusTryHere: passing a spot (or close to it, Summons tab > Reach), the
; bot stops, lines up, places it and carries on. Spots the lap never came
; near are visited at the end of the lap (JanusLapEnd).
JanusLapStart() {
    JanusLap++
    if (!Ready.janus || JanusPending.Count())
        return
    Loop 3
        if (Map["janus" A_Index "X"] > 0)
            JanusPending[A_Index] := true
    if (JanusPending.Count()) {
        JanusTried := {}, JanusCdStarted := false
        Ready.janus := false                  ; the cooldown starts with the first one
    }
}

; fromX: where the dot was before this step (so a spot passed in one step
; still counts). True if it stopped for a spot.
JanusTryHere(fromX := "") {
    static busy := false
    if (busy || !JanusPending.Count())
        return false
    ytol := Max(Map.placeTol, 3)
    for n in JanusPending {
        if (JanusTried[n] = JanusLap)
            continue
        tx := Map["janus" n "X"], ty := Map["janus" n "Y"]
        passed := (fromX != "" && (fromX - tx) * (meX - tx) <= 0)
        if (!passed && Abs(meX - tx) > Map.janusNear)
            continue
        if ((ty > 0) ? Abs(meY - ty) > Map.janusReach : (Map.topY > 0 && meY - Map.topY > Map.janusReach))
            continue
        busy := true
        ReleaseMoveKeys()
        ; one or two teleports at most to reach its floor, then line up
        ok := (ty > 0) ? MoveToFloor(ty, ytol, 2, false)
            : (OnSpotFloor(0, ytol) || (FloorStep(K.Up) && FindMe() && OnSpotFloor(0, ytol)))
        if (ok)
            ok := LineUpX(tx, ty, ytol)
        if (ok) {
            Cast(K.Janus, 3, Tm.buffMin, Tm.buffMax)
            Sleep 500
            JanusDone(n, "placed on target, on the way")
        } else {
            JanusTried[n] := JanusLap         ; tried this lap: the end of the lap goes there
        }
        busy := false
        return true
    }
    return false
}

; End of a lap: go to any spot that wasn't placed on the way.
JanusLapEnd() {
    for _, n in [1, 2, 3]
        if JanusPending.HasKey(n)
            PlaceJanus(n)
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
    JanusDone(n, onSpot ? "placed on target" : (Map.placeAnyway ? "placed OFF target" : "skipped, couldn't line up"))
    if (ClassOpt.dropAfterSummon) {
        DropDown()
        Sleep 100
    }
}

JanusDone(n, how) {
    JanusPending.Delete(n)
    if (!JanusCdStarted)
        StartCooldown("janus"), JanusCdStarted := true
    lastPlacement := ClassOpt.summonName " " n ": " how
        . " (wanted X " Map["janus" n "X"] (Map["janus" n "Y"] ? ", Y " Map["janus" n "Y"] : "")
        . ", got X " meX ", Y " meY ")"
}

; Get the dot to (tx, ty) within Allowed error. ty = 0 means "climb to the top".
; Returns true only if both X and Y are checked and on target.
MoveToSpot(tx, ty) {
    ytol := Max(Map.placeTol, 3)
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
        ; 2. Get onto the right floor (no bouncing up and down).
        if (ty > 0)
            MoveToFloor(ty, ytol, Lim.climbIceAge, true)
        else
            ClimbUp(Lim.climb)
        ; 3. Line up X, then check both.
        if LineUpX(tx, ty, ytol)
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
    ; rune.png is a purple 5x5 square with black corners: the corners show the
    ; minimap behind the marker, so they don't have to match (*TransBlack).
    if (BotActive() && ImageOnScreen("rune.png", Scr.runeTol " *TransBlack", true)) {
        TrayTip, `t, Rune Spawned
        PlayAlarm("alarm.mp3")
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
        PlayAlarm("alarm.mp3")
        if (Chk.npcPause)
            TogglePause("A light-blue marker (npcMSEA.png) appeared on the minimap.")
    }
    ; Violetta appears outside the minimap too, so search the whole screen.
    ; violetta.png is one of the white bullet points on the teal panel of the
    ; lie detector pop-up. The panel is shaded, so the ring round the bullet
    ; is the middle of its shades, and the match has its own looseness
    ; (Advanced > Violetta match looseness).
    if ImageOnScreen("violetta.png", Scr.violettaTol) {
        TrayTip, `t, Violetta alert
        PlayAlarm("violettaalarm.mp3")
        SetTimer, CheckVioletta, % -Chk.violettaRepeat
    } else {
        SetTimer, CheckVioletta, % -Chk.violetta
    }
}

; Plays an alarm sound (in Assets) at Advanced > Alarm volume (0-100), or
; at vol if given. Only this sound gets quieter, not the rest of the PC.
; 0 = silent. A new alarm stops the one still playing.
PlayAlarm(file, vol := "") {
    vol := Round(Max(0, Min(100, (vol = "") ? Chk.alarmVol : vol)))
    AlarmStop()
    if (vol = 0)
        return
    path := A_ScriptDir "\Assets\" file
    if (Mci("open """ path """ type mpegvideo alias ElqAlarm") != 0) {
        SoundPlay, %path%               ; couldn't set a volume: play it as is
        return
    }
    Mci("setaudio ElqAlarm volume to " vol * 10)    ; 0-1000
    Mci("play ElqAlarm")
}
AlarmStop() {
    Mci("close ElqAlarm")
}
AlarmPlaying() {
    VarSetCapacity(mode, 64 * 2, 0)
    DllCall("winmm\mciSendString", "Str", "status ElqAlarm mode", "Str", mode, "UInt", 64, "Ptr", 0)
    return (mode = "playing")
}
Mci(cmd) {
    return DllCall("winmm\mciSendString", "Str", cmd, "Ptr", 0, "UInt", 0, "Ptr", 0, "UInt")
}

; Settings > Advanced > Alarm volume > Test: plays the rune alarm at the
; volume in the box (saved or not). Press again to stop it.
AlarmTest(idx, params*) {
    if AlarmPlaying() {
        AlarmStop()
        return
    }
    GuiControlGet, v, Set:, % FieldHwnd[idx]
    if v is not number
    {
        MsgBox, 48, Bot settings, Alarm volume should be a number from 0 to 100.
        return
    }
    PlayAlarm("alarm.mp3", v)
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
    Keys|Keys|Jump|Jump|okey|Alt|K|Jump|Used to drop down normally (Down + Jump) when the floor below is too far to teleport to. "none" = never; the bot walks to find a way down instead.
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


    Skills|||Pressed at start and on resume|head
    Skills|Skills|Start1|Start key 1|okey|none|K|Start1|Pressed 3 times (about 1.5 s) when the bot starts and every time it resumes (e.g. a buff or summon). The movement keys are let go first so the presses count.
    Skills|Skills|Start2|Start key 2|okey|none|K|Start2|A second key, pressed the same way (3 times) at start and on resume.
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
    Map|Map|RightEnd|Right end|posx|150|Map|rightEnd|The bot walks right until your dot reaches this X.
    Map|Map|EdgeGap|Edge gap|num|20|Map|edgeGap|How far past each end the edge is (minimap pixels): left edge = Left end - this, right edge = Right end + this. If your dot goes past an edge, the bot steps back in a little.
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
    Summons|||On the way (placed while passing)|head
    Summons|Summons|JanusNear|Reach sideways (px)|num|20|Map|janusNear|While walking, the bot stops for a summon spot when its dot comes this close to the spot's X (or walks past it).
    Summons|Summons|JanusReach|Reach up / down (px)|num|30|Map|janusReach|...and the spot's floor is at most this far above or below. Spots further away are visited at the end of the lap.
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
    Advanced|Checks|AlarmVolume|Alarm volume (0-100)|num|100|Chk|alarmVol|How loud the rune / Violetta / marker alarms are: 100 = full, 0 = silent. Only the alarms change, not the rest of the PC. Test plays the rune alarm at the number in the box (press again to stop).
    Advanced|Checks|PopupCheck|Pop-up check|sec|5|Chk|popup|How often to look for Polo / Frito / Especia pop-ups.
    Advanced|Checks|RuneCheck|Rune check|sec|15|Chk|rune|How often to look for a rune on the minimap.
    Advanced|Screen|RuneTolerance|Rune match looseness|num|30|Scr|runeTol|How exact the rune marker match is (0 = exact). Raise it if the rune alarm doesn't go off; lower it if it goes off with no rune.
    Advanced|Checks|ViolettaCheck|Violetta check|sec|5|Chk|violetta|How often to look for Violetta.
    Advanced|Checks|ViolettaRepeat|Violetta repeat|sec|15|Chk|violettaRepeat|After a Violetta alert, wait this long before alerting again.
    Advanced|Screen|ViolettaTolerance|Violetta match looseness|num|30|Scr|violettaTol|How exact the Violetta match is (0 = exact). Raise it if the Violetta alarm doesn't go off; lower it if it goes off with no Violetta.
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
            . " Keys/Left Keys/Right Keys/Up Keys/Down Keys/Jump Keys/Janus Keys/RandomKey Keys/Pet"
            . " Keys/CloseWindow Keys/ExpAccu1 Keys/ExpAccu2 Keys/ExpBuff1 Keys/ExpBuff2"
            . " Keys/ExpBuff3 Keys/DoubleExp"
            . " Cooldowns/Janus Cooldowns/Pet Cooldowns/RandomKeyMin Cooldowns/RandomKeyMax"
            . " Cooldowns/ExpAccu Cooldowns/ExpBuff Cooldowns/DoubleExpShort Cooldowns/DoubleExpLong"
            . " Map/LeftEnd Map/RightEnd Map/EdgeGap Map/ReturnX Map/ThunderSpotX"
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

    ; The edges sit a fixed gap outside the ends (Map tab, Edge gap).
    Map.leftNudge := Map.leftEnd - Map.edgeGap, Map.rightNudge := Map.rightEnd + Map.edgeGap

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
        } else if (f.key = "AlarmVolume") {
            Gui, Set:Add, Button, x%bx% y%ey% w50 h21 hwndhBtn, Test
            fn := Func("AlarmTest").Bind(i)
            GuiControl, Set:+g, % hBtn, % fn
            HelpByHwnd[hBtn + 0] := "Plays the rune alarm at the volume in the box. Press again to stop."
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
    Gui, Set:Add, Text, x320 y45 w280, % ClassOpt.summonName " is placed on the way: when the lap passes a spot "
        . "(the Reach numbers), the bot stops, lines up within ""Allowed error"" (X and Y) and casts it. "
        . "Spots it doesn't pass are visited at the end of the lap.`n`nTo set a spot: stand there, then press "
        . "Here next to its X and its Y (or use the Map panel). Y = 0 means the top floor."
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
;  7b. MAP PANEL - your minimap with every map position drawn on it
; =====================================================================
; The Map button opens this panel inside the main window: a picture of your
; minimap (found by its light frame, and blown up to fill the panel) with a see-through line for
; each map position of the selected class, and a numbered circle for each
; Sol Janus spot. The list under the main buttons shows the numbers.
;   - Pick a line in the list or click it on the picture. Then drag it,
;     click where it should go, or nudge it with the arrow keys (Shift = 5).
;   - Sol Janus: press 1, 2 or 3, then click where that Sol Janus goes.
;   - Save writes everything and the bot uses it straight away.

; The game window: MapleStory.exe, or the last game window the dot was
; seen in, if the game runs under another name.
FindGameWindow() {
    if (h := WinExist("ahk_exe MapleStory.exe"))
        return h
    if (h := WinExist("MapleStory"))
        return h
    return (LastGameHwnd && WinExist("ahk_id " LastGameHwnd)) ? LastGameHwnd : 0
}

; A w x h, 24-bit, top-down bitmap whose pixels can be read at bits.
MapNewDib(w, h, ByRef bits) {
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt"), NumPut(w, bi, 4, "Int"), NumPut(-h, bi, 8, "Int")
    NumPut(1, bi, 12, "UShort"), NumPut(24, bi, 14, "UShort")
    bits := 0
    return DllCall("CreateDIBSection", "Ptr", 0, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
}

; Copies the top-left w x h of the game window off the screen (1:1). The
; main window steps aside for a moment if it's over that part.
MapGrabScreen(gameHwnd, w, h, ByRef bits) {
    VarSetCapacity(pt, 8, 0)
    DllCall("ClientToScreen", "Ptr", gameHwnd, "Ptr", &pt)
    sx := NumGet(pt, 0, "Int"), sy := NumGet(pt, 4, "Int")
    WinGetPos, wx, wy, ww, wh, % "ahk_id " MainHwnd
    inWay := DllCall("IsWindowVisible", "Ptr", MainHwnd)
        && !(wx >= sx + w || wx + ww <= sx || wy >= sy + h || wy + wh <= sy)
    if (inWay) {
        Gui, 1:Hide
        Sleep 150
    }
    hbm := MapNewDib(w, h, bits)
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    oldObj := DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hbm, "Ptr")
    DllCall("BitBlt", "Ptr", hdcMem, "Int", 0, "Int", 0, "Int", w, "Int", h
        , "Ptr", hdcScreen, "Int", sx, "Int", sy, "UInt", 0x00CC0020)
    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldObj)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    if (inWay)
        Gui, 1:Show, NA
    return hbm
}

; The (x, y, w, h) part of bitmap src, stretched to a new outW x outH bitmap.
MapScaleCopy(src, x, y, w, h, outW, outH) {
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    sdc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    ddc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    hbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", outW, "Int", outH, "Ptr")
    oldS := DllCall("SelectObject", "Ptr", sdc, "Ptr", src, "Ptr")
    oldD := DllCall("SelectObject", "Ptr", ddc, "Ptr", hbm, "Ptr")
    DllCall("SetStretchBltMode", "Ptr", ddc, "Int", 3)
    DllCall("StretchBlt", "Ptr", ddc, "Int", 0, "Int", 0, "Int", outW, "Int", outH
        , "Ptr", sdc, "Int", x, "Int", y, "Int", w, "Int", h, "UInt", 0x00CC0020)
    DllCall("SelectObject", "Ptr", sdc, "Ptr", oldS)
    DllCall("SelectObject", "Ptr", ddc, "Ptr", oldD)
    DllCall("DeleteDC", "Ptr", sdc)
    DllCall("DeleteDC", "Ptr", ddc)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    return hbm
}

; Finds the minimap's map area in a top-down 24-bit picture: the rounded
; light (almost white) frame round it. Returns {x, y, w, h}, or "" if
; there's no such frame. Light lines at least 60 long are collected row by
; row; a top and a bottom line of about the same span count when light
; columns join them on both sides. The biggest such box wins.
MapFindBox(bits, w, h) {
    SetBatchLines, -1
    stride := (w * 3 + 3) & ~3
    VarSetCapacity(pre, w * (h + 1) * 2, 0)     ; per column: light pixels above each row
    segs := []
    Loop % h {
        y := A_Index - 1, row := bits + y * stride, above := y * w * 2, here := above + w * 2
        runStart := -1, lastLight := -9
        Loop % w {
            x := A_Index - 1
            c := NumGet(row + x * 3, "UInt")
            b := c & 0xFF, g := (c >> 8) & 0xFF, r := (c >> 16) & 0xFF
            lo := (r < g) ? r : g, lo := (lo < b) ? lo : b
            hi := (r > g) ? r : g, hi := (hi > b) ? hi : b
            light := (lo >= 190 && hi - lo <= 45)
            NumPut(NumGet(pre, above + x * 2, "UShort") + light, pre, here + x * 2, "UShort")
            if (light) {
                if (runStart < 0)
                    runStart := x
                lastLight := x
            } else if (runStart >= 0 && x - lastLight > 2) {
                if (lastLight - runStart >= 59)
                    segs.Push([runStart, lastLight, y])
                runStart := -1
            }
        }
        if (runStart >= 0 && lastLight - runStart >= 59)
            segs.Push([runStart, lastLight, y])
    }
    best := "", bestA := 0, n := segs.Length()
    Loop % n {
        i := A_Index, S := segs[i]
        Loop % n - i {
            T := segs[i + A_Index]
            if (T[3] - S[3] < 40 || Abs(T[1] - S[1]) > 8 || Abs(T[2] - S[2]) > 8)
                continue
            x1 := Min(S[1], T[1]), x2 := Max(S[2], T[2])
            if ((x2 - x1) * (T[3] - S[3]) <= bestA)
                continue
            ; the sides, leaving out the rounded corners
            lx := MapLightColumn(pre, w, x1 - 8, x1 + 3, S[3] + 8, T[3] - 8)
            rx := MapLightColumn(pre, w, x2 - 3, x2 + 8, S[3] + 8, T[3] - 8)
            if (lx >= 0 && rx > lx)
                best := {x: lx, y: S[3], w: rx - lx + 1, h: T[3] - S[3] + 1}, bestA := (x2 - x1) * (T[3] - S[3])
        }
    }
    return best
}

; The column between xa and xb that's light for most of rows y1..y2, or -1.
MapLightColumn(ByRef pre, w, xa, xb, y1, y2) {
    found := -1, most := Floor((y2 - y1) * 0.85)
    x := Max(0, xa)
    while (x <= Min(w - 1, xb)) {
        cnt := NumGet(pre, (y2 * w + x) * 2, "UShort") - NumGet(pre, (y1 * w + x) * 2, "UShort")
        if (cnt >= most)
            found := x, most := cnt
        x++
    }
    return found
}

FindField(sec, key) {
    for _, f in SettingsFields()
        if (f.sec = sec && f.key = key)
            return f
    return ""
}

; ---- Building the panel (hidden until Map is pressed) ----------------
; Called while the main window is being built, right after its buttons.
MapPanelBuild() {
    global MapList, MapPic, MapStatus, MapHint, MapDotText
    ids := [], MapView.rowOf := {}
    Gui, 1:Font, s9 Norm c374151, Segoe UI
    Gui, 1:Add, ListView, xm y+14 w250 r15 -Multi NoSortHdr AltSubmit Hidden gMapListPick vMapList hwndh
        , Position|Value
    ids.Push(h)
    LV_ModifyCol(1, 128), LV_ModifyCol(2, 116)
    Gui, 1:Font, s10 Bold c111827, Segoe UI
    Gui, 1:Add, Text, x270 ym w300 Hidden hwndh, Map
    ids.Push(h)
    Gui, 1:Font, s9 Norm c4B5563, Segoe UI
    Gui, 1:Add, Text, x270 y+2 w540 r3 Hidden vMapHint hwndh
        , % "Lines: pick one in the list or click it on the map, then drag it, click where it goes, or use the arrow keys (Shift = 5). "
        . "Sol Janus: press 1, 2 or 3, then click where it goes. Or stand there in the game and press a ""here"" button. "
        . "Changes are saved and used straight away."
    ids.Push(h)
    Gui, 1:Add, Picture, x270 y+6 w300 h200 +0x100 Hidden vMapPic hwndh
    ids.Push(h), MapView.pic := h
    Gui, 1:Font, s9 Bold c374151, Segoe UI
    Gui, 1:Add, Text, x270 y+6 w540 Hidden vMapStatus hwndh
    ids.Push(h)
    ; Row 1: Sol Janus 1 / 2 / 3, Undo, New picture
    Gui, 1:Font, s9 Norm c374151, Segoe UI
    Gui, 1:Add, Text, x270 y+10 Hidden hwndh, Sol Janus:
    ids.Push(h), MapView.rowOf[h] := [1, 5]
    Loop 3 {
        Gui, 1:Add, Button, % "x+" (A_Index = 1 ? 6 : 4) " yp-5 w30 h26 Hidden gMapPickJanus hwndh", % A_Index
        ids.Push(h), MapView.rowOf[h] := [1, 0]
    }
    Gui, 1:Add, Button, x+18 w104 h26 Hidden gMapUndoBtn hwndh, Undo changes
    ids.Push(h), MapView.rowOf[h] := [1, 0]
    Gui, 1:Add, Button, x+4 w124 h26 Hidden gMapShotBtn hwndh, New picture (F12)
    ids.Push(h), MapView.rowOf[h] := [1, 0]
    ; Row 2: where your dot is, and "here" buttons that use it
    Gui, 1:Add, Text, x270 y+10 w200 Hidden vMapDotText hwndh, Your dot: not seen yet
    ids.Push(h), MapView.rowOf[h] := [2, 5]
    Gui, 1:Add, Button, x+6 yp-5 w118 h26 Hidden gMapHereTop hwndh, Top floor = here
    ids.Push(h), MapView.rowOf[h] := [2, 0]
    Gui, 1:Add, Button, x+4 w132 h26 Hidden gMapHereBottom hwndh, Bottom floor = here
    ids.Push(h), MapView.rowOf[h] := [2, 0]
    Gui, 1:Add, Button, x+4 w112 h26 Hidden gMapHereSel hwndh, Selected = here
    ids.Push(h), MapView.rowOf[h] := [2, 0]
    MapView.ids := ids, MapView.dotX := "", MapView.dotY := ""
    OnMessage(0x201, "MapMouseDown")
    OnMessage(0x100, "MapKeyDown")
}

OnMap:
    if (MapView.open)
        MapPanelClose()
    else
        MapPanelOpen()
return

MapPanelOpen() {
    MapLoadItems()
    MapUndoPoint()
    WinGetPos, wx, wy,,, % "ahk_id " MainHwnd
    MapView.home := [wx, wy]
    MapGrab(FindGameWindow())
    for _, h in MapView.ids
        GuiControl, 1:Show, % h
    MapFillList()
    MapView.open := true, MapView.sel := 0, MapView.dirty := false
    GuiControl, 1:, MapBtn, << Map
    MapLayout()
    Hotkey, F12, MapShotBtn, On UseErrorLevel
    MapRender()
    MapStatus(MapShotNote())
    SetTimer, MapLiveDot, 300
}

; Sizes the picture, puts the status line and the two button rows under
; it, and fits the window round it. (The window works in DPI-scaled
; units, the picture in real pixels.)
MapLayout() {
    dpiF := A_ScreenDPI / 96
    pwG := Round(MapView.pw / dpiF), phG := Round(MapView.ph / dpiF)
    textW := Max(pwG, 540)
    GuiControl, 1:Move, MapPic, % "w" pwG " h" phG
    GuiControl, 1:Move, MapHint, % "w" textW
    GuiControlGet, pic, 1:Pos, MapPic
    y := picY + phG + 6
    GuiControl, 1:Move, MapStatus, % "y" y " w" textW
    for h, ro in MapView.rowOf          ; [row, text offset]
        GuiControl, 1:Move, % h, % "y" (y + 24 + (ro[1] - 1) * 32 + ro[2])
    Gui, 1:Show, NA AutoSize
    MapKeepOnScreen()
}

; What the status line says about the picture just taken.
MapShotNote() {
    if (!MapView.shot)
        return "Couldn't see MapleStory. Open it (Windowed or Borderless), then press New picture."
    if !IsObject(MapView.box)
        return "Couldn't find the minimap's frame: showing the whole minimap area."
    return "Minimap found (" MapView.box.w " x " MapView.box.h "). Pick a line or press 1 / 2 / 3."
}

MapPanelClose() {
    if (MapView.dirty)
        MapSave()
    SetTimer, MapAutoSave, Off
    SetTimer, MapLiveDot, Off
    for _, h in MapView.ids
        GuiControl, 1:Hide, % h
    MapView.open := false, MapView.sel := 0, MapView.dirty := false
    if (MapView.shot)
        DllCall("DeleteObject", "Ptr", MapView.shot), MapView.shot := 0
    Hotkey, F12, Off, UseErrorLevel
    GuiControl, 1:, MapBtn, Map >>
    Gui, 1:Show, NA AutoSize
    if IsObject(MapView.home)
        WinMove, % "ahk_id " MainHwnd,, % MapView.home[1], % MapView.home[2]
}

; While the panel is open: where your dot is, shown on the picture and
; used by the "here" buttons. It's read while the game is in front (the
; dot is searched for in the window in front); while the bot runs, the
; bot's own reading is used.
MapLiveDot() {
    if (!MapView.open) {
        SetTimer, MapLiveDot, Off
        return
    }
    if BotActive() {
        x := meX, y := meY
    } else {
        if (WinActive("ahk_id " MainHwnd) || (SetHwnd && WinActive("ahk_id " SetHwnd)))
            return
        if !FindMe()
            return
        x := meX, y := meY
        WinGet, gh, ID, A
        LastGameHwnd := gh
    }
    lastDotX := x, lastDotY := y
    if (x = MapView.dotX && y = MapView.dotY)
        return
    MapView.dotX := x, MapView.dotY := y
    GuiControl, 1:, MapDotText, % "Your dot: X " x ", Y " y
    MapRender()
}

MapHereTop:
    MapHere("TopFloorY")
return
MapHereBottom:
    MapHere("BottomFloorY")
return
MapHereSel:
    MapHere("")
return

; Puts a floor (key) or the selected item ("") where your dot is.
MapHere(key) {
    if (MapView.dotX = "") {
        MapStatus("Click into the game first (stand where you want it), so the panel can see your dot.")
        return
    }
    i := key = "" ? MapView.sel : 0
    if (key != "")
        for n, it in MapView.items
            if (it.f.key = key)
                i := n
    if (!i) {
        MapStatus("Pick a line or a Sol Janus first, then press Selected = here.")
        return
    }
    if (i != MapView.sel)
        MapSelect(i)
    MapSetValue(MapView.items[i], MapView.dotX, MapView.dotY)
}

; The bigger window must still fit on the screen.
MapKeepOnScreen() {
    SysGet, wa, MonitorWorkArea
    WinGetPos, wx, wy, ww, wh, % "ahk_id " MainHwnd
    nx := Max(waLeft, Min(wx, waRight - ww)), ny := Max(waTop, Min(wy, waBottom - wh))
    if (nx != wx || ny != wy)
        WinMove, % "ahk_id " MainHwnd,, %nx%, %ny%
}

; ---- What's on the map -----------------------------------------------
; One item per X / floor setting on the Map tab (core and class spots),
; then one per Sol Janus spot.
MapLoadItems() {
    items := [], extraColors := ["C084FC", "F472B6", "FB923C", "A3E635", "E879F9"], nExtra := 0
    for _, f in SettingsFields() {
        if (f.tab != "Map" || (f.type != "posx" && f.type != "posy"))
            continue
        fk := f.key
        if (fk = "LeftEnd" || fk = "RightEnd")
            color := "34D399"
        else if (fk = "ReturnX")
            color := "FBBF24"
        else if (fk = "ThunderSpotX")
            color := "22D3EE"
        else if (f.type = "posy")
            color := "60A5FA"
        else
            color := extraColors[Mod(nExtra++, extraColors.Length()) + 1]
        v := Setting(f.sec, f.key, f.def) + 0
        it := {kind: (f.type = "posx") ? "x" : "y", f: f, name: RegExReplace(f.label, " Y$"), color: color, value: v}
        if (fk = "LeftEnd" || fk = "RightEnd")
            it.edge := (fk = "LeftEnd") ? -1 : 1     ; its edge moves with it, Edge gap further out
        else
            it.unset := (v <= 0)
        items.Push(it)
    }
    Loop 3 {
        fx := FindField("Summons", "Janus" A_Index "X"), fy := FindField("Summons", "Janus" A_Index "Y")
        if !(fx && fy)
            continue
        vx := Setting(fx.sec, fx.key, fx.def) + 0, vy := Setting(fy.sec, fy.key, fy.def) + 0
        items.Push({kind: "pt", n: A_Index, fx: fx, fy: fy, name: ClassOpt.summonName " " A_Index
            , color: "F5F5F5", vx: vx, vy: vy, yZero: (vy <= 0)})
    }
    MapView.items := items
}

; New picture: grabs the top-left of the game window, finds the minimap's
; map area in it, and crops the picture to that (or, if there's no frame
; to find, to the area round your positions).
MapGrab(gameHwnd) {
    if (MapView.shot)
        DllCall("DeleteObject", "Ptr", MapView.shot), MapView.shot := 0
    MapView.box := ""
    areaW := Min(Scr.right, Scr.dotRight), areaH := Min(Scr.bottom, Scr.dotBottom)
    raw := 0
    if (gameHwnd) {
        VarSetCapacity(rc, 16, 0)
        DllCall("GetClientRect", "Ptr", gameHwnd, "Ptr", &rc)
        cliW := NumGet(rc, 8, "Int"), cliH := NumGet(rc, 12, "Int")
        if (cliW >= 40 && cliH >= 30) {
            ; at least 640 x 520, so a big minimap still fits
            grabW := Min(cliW, Max(areaW, 640)), grabH := Min(cliH, Max(areaH, 520))
            raw := MapGrabScreen(gameHwnd, grabW, grabH, bits)
            if (raw)
                MapView.box := MapFindBox(bits, grabW, grabH)
            areaW := Min(areaW, grabW), areaH := Min(areaH, grabH)
            if IsObject(MapView.box)
                areaW := grabW, areaH := grabH
        }
    }
    MapFitPicture(areaW, areaH)
    MapPlaceUnset()
    if (raw) {
        MapView.shot := MapScaleCopy(raw, MapView.x0, MapView.y0, MapView.cw, MapView.ch, MapView.pw, MapView.ph)
        DllCall("DeleteObject", "Ptr", raw)
    }
}

; Which part of the game window the picture shows (x0, y0, cw, ch) and
; how much it's blown up (scale): the minimap's map area if it was found,
; stretched to take in any position outside it; then as big as fits in
; the panel and on the screen, up to 4x.
MapFitPicture(areaW, areaH) {
    minX := 99999, minY := 99999, maxX := -1, maxY := -1
    for _, it in MapView.items {
        if (it.kind = "x") {
            e := it.edge ? it.value + it.edge * Map.edgeGap : it.value
            minX := Min(minX, it.value, e), maxX := Max(maxX, it.value, e)
        } else if (it.kind = "y" && !it.unset) {
            minY := Min(minY, it.value), maxY := Max(maxY, it.value)
        } else if (it.kind = "pt") {
            minX := Min(minX, it.vx), maxX := Max(maxX, it.vx)
            if (!it.yZero)
                minY := Min(minY, it.vy), maxY := Max(maxY, it.vy)
        }
    }
    if (lastDotX != "")
        minX := Min(minX, lastDotX), maxX := Max(maxX, lastDotX), minY := Min(minY, lastDotY), maxY := Max(maxY, lastDotY)
    box := MapView.box
    if IsObject(box) {
        x1 := box.x - 3, y1 := box.y - 3, x2 := box.x + box.w + 3, y2 := box.y + box.h + 3
        if (maxX >= 0)
            x1 := Min(x1, minX - 6), x2 := Max(x2, maxX + 7)
        if (maxY >= 0)
            y1 := Min(y1, minY - 6), y2 := Max(y2, maxY + 7)
    } else {                                  ; no frame found: the whole minimap search area
        x1 := Scr.left, y1 := Scr.top, x2 := areaW, y2 := areaH
        if (maxX >= 0)
            x2 := Max(x2, maxX + 7)
        if (maxY >= 0)
            y2 := Max(y2, maxY + 7)
    }
    x1 := Max(0, x1), y1 := Max(0, y1), x2 := Min(areaW, x2), y2 := Min(areaH, y2)
    cw := Max(40, x2 - x1), ch := Max(30, y2 - y1)
    dpiF := A_ScreenDPI / 96
    SysGet, wa, MonitorWorkArea
    fitW := Max(200, Min(Round(640 * dpiF), waRight - waLeft - Round(440 * dpiF)))
    fitH := Max(150, Min(Round(480 * dpiF), waBottom - waTop - Round(260 * dpiF)))
    scale := Min(4, fitW / cw, fitH / ch)
    MapView.x0 := x1, MapView.y0 := y1, MapView.cw := cw, MapView.ch := ch, MapView.scale := scale
    MapView.pw := Round(cw * scale), MapView.ph := Round(ch * scale)
}

; Floors not set yet start a third / two thirds down; a Sol Janus spot
; with Y = 0 ("climb to the top") is shown on the top floor.
MapPlaceUnset() {
    y0 := MapView.y0, ch := MapView.ch
    topY := ""
    for _, it in MapView.items
        if (it.kind = "y" && it.unset)
            it.value := y0 + Round(ch * (it.f.key = "TopFloorY" ? 0.33 : 0.66))
        else if (it.kind = "y" && it.f.key = "TopFloorY")
            topY := it.value
    for _, it in MapView.items
        if (it.kind = "pt" && it.yZero)
            it.vy := (topY != "") ? topY : y0 + 10
}

; New picture (F12): the minimap may have changed size (another map), so
; the picture is fitted again.
MapShotBtn:
    if (!MapView.open)
        return
    ; F12 in the game: that's the game window. Otherwise find it.
    gameHwnd := FindGameWindow()
    if (!gameHwnd && !WinActive("ahk_id " MainHwnd))
        gameHwnd := WinExist("A")
    MapGrab(gameHwnd)
    MapLayout()
    MapRender()
    MapStatus(MapShotNote())
return

; ---- The list --------------------------------------------------------
MapFillList() {
    Gui, 1:Default
    Gui, 1:ListView, MapList
    LV_Delete()
    for _, it in MapView.items
        LV_Add("", it.name, MapValueText(it))
}

; Where an end line's edge is: Edge gap outside it.
MapEdgeX(it) {
    return it.value + it.edge * Map.edgeGap
}

MapValueText(it) {
    if (it.kind = "x")
        return "X " it.value (it.edge ? " (edge " MapEdgeX(it) ")" : "")
    if (it.kind = "y")
        return it.unset ? "not set" : "Y " it.value
    return "X " it.vx ", " (it.yZero ? "top" : "Y " it.vy)
}

MapListPick:
    if (A_GuiEvent = "I" && InStr(ErrorLevel, "S", true) && !MapView.syncing)
        MapSelect(A_EventInfo, true)
return

MapPickJanus:
    Loop 3
        if (A_GuiControl = A_Index)
            for i, it in MapView.items
                if (it.kind = "pt" && it.n = A_Index)
                    MapSelect(i)
return

; Selects item i (0 = nothing) in the list and on the picture.
MapSelect(i, fromList := false) {
    MapView.sel := i
    if (!fromList) {
        Gui, 1:Default
        Gui, 1:ListView, MapList
        MapView.syncing := true
        LV_Modify(0, "-Select -Focus")
        if (i)
            LV_Modify(i, "Select Focus Vis")
        MapView.syncing := false
    }
    MapStatus()
    MapRender()
}

; The line under the picture: what's selected and how to move it, and a
; reminder while there are unsaved changes.
MapStatus(msg := "") {
    if (msg = "" && MapView.sel) {
        it := MapView.items[MapView.sel]
        if (it.kind = "x")
            msg := it.name ": X " it.value (it.edge ? ", edge X " MapEdgeX(it) : "") ". Drag it, click its spot, or Left / Right."
        else if (it.kind = "y")
            msg := it.name ": " MapValueText(it) ". Drag it, click its spot, or Up / Down."
        else
            msg := it.name ": " MapValueText(it) ". Click its spot, drag it, or the arrow keys."
    }
    GuiControl, 1:, MapStatus, % (MapView.dirty ? "Saving...   " : "") msg
}

; ---- Moving things ---------------------------------------------------
; Mouse in picture pixels.
MapCursor(ByRef mx, ByRef my) {
    VarSetCapacity(pt, 8, 0), VarSetCapacity(rc, 16, 0)
    DllCall("GetCursorPos", "Ptr", &pt)
    DllCall("ScreenToClient", "Ptr", MapView.pic, "Ptr", &pt)
    DllCall("GetClientRect", "Ptr", MapView.pic, "Ptr", &rc)
    cw := Max(1, NumGet(rc, 8, "Int")), ch := Max(1, NumGet(rc, 12, "Int"))
    mx := NumGet(pt, 0, "Int") * MapView.pw / cw, my := NumGet(pt, 4, "Int") * MapView.ph / ch
}

; Where item i is on the picture.
MapItemPx(it, ByRef px, ByRef py) {
    px := (it.kind = "pt") ? (it.vx - MapView.x0) * MapView.scale : (it.kind = "x") ? (it.value - MapView.x0) * MapView.scale : ""
    py := (it.kind = "pt") ? (it.vy - MapView.y0) * MapView.scale : (it.kind = "y") ? (it.value - MapView.y0) * MapView.scale : ""
}

; The item under the mouse (circles first), or 0.
MapHitTest(mx, my) {
    best := 0, bestD := 999, dpiF := A_ScreenDPI / 96
    for i, it in MapView.items {
        MapItemPx(it, px, py)
        if (it.kind = "pt")
            d := Sqrt((mx - px) ** 2 + (my - py) ** 2) - 6 * dpiF     ; circles win over lines
        else
            d := (it.kind = "x") ? Abs(mx - px) : Abs(my - py)
        if (d <= 7 * dpiF && d < bestD)
            best := i, bestD := d
    }
    return best
}

MapMouseDown(wParam, lParam, msg, hwnd) {
    if (!MapView.open || hwnd != MapView.pic)
        return
    MapCursor(mx, my)
    sel := MapView.sel
    selIsJanus := sel && MapView.items[sel].kind = "pt"
    hit := MapHitTest(mx, my)
    offX := 0, offY := 0
    ; With a Sol Janus picked, a click puts it there (unless it's on
    ; another Sol Janus). Otherwise a click on a line picks that line.
    if (hit && !(selIsJanus && MapView.items[hit].kind != "pt")) {
        if (hit != sel)
            MapSelect(hit)
        MapItemPx(MapView.items[hit], px, py)
        offX := (px != "") ? px - mx : 0, offY := (py != "") ? py - my : 0
    } else if (!sel) {
        MapStatus("Pick a line in the list or click one on the map first (or press Sol Janus 1 / 2 / 3).")
        return 0
    }
    ; The picked item follows the mouse while the button is held.
    lastX := "", lastY := ""
    Loop {
        MapCursor(mx, my)
        if (mx != lastX || my != lastY)
            MapMoveTo(mx + offX, my + offY), lastX := mx, lastY := my
        if !GetKeyState("LButton", "P")
            break
        Sleep 15
    }
    return 0
}

; Moves the selected item to picture position (px, py).
MapMoveTo(px, py) {
    it := MapView.items[MapView.sel]
    vx := MapView.x0 + Round(px / MapView.scale), vy := MapView.y0 + Round(py / MapView.scale)
    MapSetValue(it, vx, vy)
}

; Arrow keys: move the selected item by dx / dy minimap pixels.
MapNudge(dx, dy) {
    it := MapView.items[MapView.sel]
    if (it.kind = "x")
        MapSetValue(it, it.value + dx, "")
    else if (it.kind = "y")
        MapSetValue(it, "", it.value + dy)
    else
        MapSetValue(it, it.vx + dx, it.vy + dy)
}

MapSetValue(it, vx, vy) {
    if (vx != "")
        vx := Max(MapView.x0, Min(MapView.x0 + MapView.cw - 1, vx))
    if (vy != "")
        vy := Max(MapView.y0, Min(MapView.y0 + MapView.ch - 1, vy))
    if (it.kind = "x" && vx != "" && vx != it.value)
        it.value := vx
    else if (it.kind = "y" && vy != "" && (vy != it.value || it.unset))
        it.value := vy, it.unset := false
    else if (it.kind = "pt" && ((vx != "" && vx != it.vx) || (vy != "" && (vy != it.vy || it.yZero))))
        it.vx := (vx != "") ? vx : it.vx, it.vy := (vy != "") ? vy : it.vy, it.yZero := false
    else
        return
    MapView.dirty := true
    Gui, 1:Default
    Gui, 1:ListView, MapList
    LV_Modify(MapView.sel, "Col2", MapValueText(it))
    MapStatus()
    MapRender()
    SetTimer, MapAutoSave, -400          ; saved (and used) a moment after the last change
}

; Arrow keys (Shift = 5) and Esc on the map. These are read from the
; Elquines window's own key messages, not as hotkeys: hotkeys on the arrow
; keys would also catch every arrow key the bot presses, slow them down and
; can make Windows switch the keyboard hook off (F7 / F8 stop working).
; While the bot is running, the keys it presses would land here if this
; window is in front, so they're ignored then (dragging still works).
MapKeyDown(wParam, lParam, msg, hwnd) {
    static arrows := {37: [-1, 0], 38: [0, -1], 39: [1, 0], 40: [0, 1]}
    if (!MapView.open || !MapView.sel || BotActive())
        return
    if (DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") != MainHwnd)
        return
    if (wParam = 27) {                  ; Esc
        MapSelect(0)
        return 0
    }
    if !arrows.HasKey(wParam)
        return
    stepBy := GetKeyState("Shift") ? 5 : 1
    MapNudge(arrows[wParam][1] * stepBy, arrows[wParam][2] * stepBy)
    return 0
}

; ---- Save / undo -----------------------------------------------------
; Changes are saved on their own (MapAutoSave); Undo puts back what the
; positions were when the panel was opened.
MapAutoSave:
    if (MapView.open && MapView.dirty)
        MapSave()
return

MapUndoBtn:
    for _, kv in MapView.undo
        IniWrite, % kv[4], % kv[1], % kv[2], % kv[3]
    LoadSettings()
    MapLoadItems()
    MapPlaceUnset()
    MapFillList()
    MapView.dirty := false
    MapSave()
    MapSelect(0)
    MapStatus("Back to how it was when you opened the map (saved).")
return

; What every position is now, so Undo can put it back: [file, section, key, value].
MapUndoPoint() {
    MapView.undo := []
    for _, it in MapView.items
        for _, f in (it.kind = "pt") ? [it.fx, it.fy] : [it.f] {
            file := SettingFile(f.sec, f.key)
            MapView.undo.Push([file, f.sec, f.key, Setting(f.sec, f.key, f.def)])
        }
}

; Writes every line and spot to the settings and uses them at once.
MapSave() {
    topV := 0, bottomV := 0
    for _, it in MapView.items {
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
    MapView.dirty := false
    MapStatus()
}

; ---- Drawing ---------------------------------------------------------
; Draws the minimap picture with every line and Sol Janus spot on top
; (see-through, the picked one solid) and shows it in the panel.
MapRender() {
    static font := 0
    if (!MapView.open)
        return
    pw := MapView.pw, ph := MapView.ph
    dpiF := A_ScreenDPI / 96, lw := Max(2, Round(2 * dpiF))       ; sizes follow the display scale
    hdcScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hdc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    ; 24-bit: a 32-bit picture has an empty see-through channel, and
    ; Windows would show it black.
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt"), NumPut(pw, bi, 4, "Int"), NumPut(-ph, bi, 8, "Int")
    NumPut(1, bi, 12, "UShort"), NumPut(24, bi, 14, "UShort")
    hbm := DllCall("CreateDIBSection", "Ptr", hdc, "Ptr", &bi, "UInt", 0, "Ptr*", bits, "Ptr", 0, "UInt", 0, "Ptr")
    oldBm := DllCall("SelectObject", "Ptr", hdc, "Ptr", hbm, "Ptr")
    sdc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")      ; 1x1 colour swatch for see-through lines
    sbm := DllCall("CreateCompatibleBitmap", "Ptr", hdcScreen, "Int", 1, "Int", 1, "Ptr")
    oldS := DllCall("SelectObject", "Ptr", sdc, "Ptr", sbm, "Ptr")
    if (!font)
        font := DllCall("CreateFontW", "Int", -Round(12 * A_ScreenDPI / 96), "Int", 0, "Int", 0, "Int", 0, "Int", 700
            , "UInt", 0, "UInt", 0, "UInt", 0, "UInt", 1, "UInt", 0, "UInt", 0, "UInt", 5, "UInt", 0
            , "WStr", "Segoe UI", "Ptr")
    oldF := DllCall("SelectObject", "Ptr", hdc, "Ptr", font, "Ptr")

    if (MapView.shot) {
        bdc := DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
        oldB := DllCall("SelectObject", "Ptr", bdc, "Ptr", MapView.shot, "Ptr")
        DllCall("BitBlt", "Ptr", hdc, "Int", 0, "Int", 0, "Int", pw, "Int", ph, "Ptr", bdc, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
        DllCall("SelectObject", "Ptr", bdc, "Ptr", oldB)
        DllCall("DeleteDC", "Ptr", bdc)
    } else {
        MapFill(hdc, 0, 0, pw, ph, "1F2937")
        MapText(hdc, 10, ph // 2 - 8, "No picture yet - open MapleStory, then press New picture.", "9CA3AF", "")
    }

    ; Line labels go along the top, each in the first row where it doesn't
    ; cover another label (left to right).
    MapLabelRows(hdc, pw, dpiF)

    ; The picked item is drawn last, so it's on top.
    order := []
    for i in MapView.items
        if (i != MapView.sel)
            order.Push(i)
    if (MapView.sel)
        order.Push(MapView.sel)
    for _, i in order {
        it := MapView.items[i], on := (i = MapView.sel)
        MapItemPx(it, px, py)
        px := Round(px), py := Round(py)
        label := " " it.name (it.unset ? " (not set)" : "") " "
        tw := MapTextWidth(hdc, label)
        if (it.kind = "x") {
            if (it.edge) {               ; its edge: a thin red line, shaded up to the end line
                ex := Round((MapEdgeX(it) - MapView.x0) * MapView.scale)
                MapBlend(hdc, sdc, Min(ex, px), 0, Abs(px - ex), ph, "F87171", on ? 60 : 35)
                MapBlend(hdc, sdc, ex - lw // 2, 0, Max(1, lw // 2 + 1), ph, "F87171", on ? 230 : 150)
            }
            MapBlend(hdc, sdc, px - (on ? lw : 0) // 2, 0, on ? lw + 1 : lw, ph, it.color, on ? 255 : 150)
            MapLabel(hdc, it.lx, 3 + it.lrow * Round(17 * dpiF), label, it.color, on)
        } else if (it.kind = "y") {
            MapBlend(hdc, sdc, 0, py - (on ? lw : 0) // 2, pw, on ? lw + 1 : lw, it.color, on ? 255 : (it.unset ? 90 : 150))
            MapLabel(hdc, pw - tw - 4, (py > 20 * dpiF) ? py - Round(18 * dpiF) : py + 4, label, it.color, on)
        } else {
            r := Round((on ? 9 : 7) * dpiF)
            MapCircle(hdc, px, py, r, on ? "22D3EE" : "111827", "F5F5F5", Round((on ? 3 : 2) * dpiF))
            nw := MapTextWidth(hdc, it.n)
            MapText(hdc, px - nw // 2, py - Round(8 * dpiF), it.n, "111827", "")
            if (on)
                MapLabel(hdc, (px + r + 6 + tw > pw) ? px - r - 6 - tw : px + r + 6, py - Round(8 * dpiF), label, "22D3EE", true)
        }
    }

    ; Where your dot is now (yellow ring), for the "here" buttons.
    if (MapView.dotX != "") {
        dx := Round((MapView.dotX - MapView.x0) * MapView.scale), dy := Round((MapView.dotY - MapView.y0) * MapView.scale)
        if (dx >= 0 && dy >= 0 && dx < pw && dy < ph)
            MapCircle(hdc, dx, dy, Round(8 * dpiF), "FACC15", "111827", Round(3 * dpiF))
    }

    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldF)
    DllCall("SelectObject", "Ptr", sdc, "Ptr", oldS)
    DllCall("DeleteObject", "Ptr", sbm)
    DllCall("DeleteDC", "Ptr", sdc)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldBm)
    DllCall("DeleteDC", "Ptr", hdc)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    GuiControl, 1:, MapPic, % "HBITMAP:" hbm     ; the picture control owns it from here
    MapView.lastBitmap := hbm
}

; Picks a label row (it.lrow) and x (it.lx) for every vertical line.
MapLabelRows(hdc, pw, dpiF) {
    order := []
    for i, it in MapView.items {
        if (it.kind != "x")
            continue
        MapItemPx(it, px, py)
        it.px := Round(px)
        ; (not "k": that's K, the bot's keys - names here ignore case, and
        ; the globals are seen inside every function)
        at := order.Length() + 1
        while (at > 1 && MapView.items[order[at - 1]].px > it.px)
            at--
        order.InsertAt(at, i)
    }
    rows := []
    for _, i in order {
        it := MapView.items[i]
        tw := MapTextWidth(hdc, " " it.name " ")
        it.lx := (it.px + 4 + tw > pw) ? it.px - 4 - tw : it.px + 4
        r := 1
        Loop {
            if !rows.HasKey(r)
                rows[r] := []
            free := true
            for _, sp in rows[r]
                if (it.lx < sp[2] + 4 && it.lx + tw > sp[1] - 4)
                    free := false
            if (free)
                break
            r++
        }
        rows[r].Push([it.lx, it.lx + tw]), it.lrow := r - 1
    }
}

; "RRGGBB" text to the BGR number Windows drawing wants. (The text must be
; in a variable before the math: ("0x" hex) + 0 gives nothing in AHK v1.)
MapBGR(hex) {
    c := "0x" hex
    c += 0
    return ((c & 0xFF) << 16) | (c & 0xFF00) | ((c >> 16) & 0xFF)
}

MapFill(hdc, x, y, w, h, hex) {
    VarSetCapacity(rc, 16, 0)
    NumPut(x, rc, 0, "Int"), NumPut(y, rc, 4, "Int"), NumPut(x + w, rc, 8, "Int"), NumPut(y + h, rc, 12, "Int")
    br := DllCall("CreateSolidBrush", "UInt", MapBGR(hex), "Ptr")
    DllCall("FillRect", "Ptr", hdc, "Ptr", &rc, "Ptr", br)
    DllCall("DeleteObject", "Ptr", br)
}

; A see-through rectangle (alpha 0-255).
MapBlend(hdc, sdc, x, y, w, h, hex, alpha) {
    if (alpha >= 255)
        return MapFill(hdc, x, y, w, h, hex)
    MapFill(sdc, 0, 0, 1, 1, hex)
    DllCall("msimg32\AlphaBlend", "Ptr", hdc, "Int", x, "Int", y, "Int", w, "Int", h
        , "Ptr", sdc, "Int", 0, "Int", 0, "Int", 1, "Int", 1, "UInt", alpha << 16)
}

MapCircle(hdc, cx, cy, r, ringHex, fillHex, penW) {
    pen := DllCall("CreatePen", "Int", 0, "Int", penW, "UInt", MapBGR(ringHex), "Ptr")
    br := DllCall("CreateSolidBrush", "UInt", MapBGR(fillHex), "Ptr")
    oldP := DllCall("SelectObject", "Ptr", hdc, "Ptr", pen, "Ptr")
    oldBr := DllCall("SelectObject", "Ptr", hdc, "Ptr", br, "Ptr")
    DllCall("Ellipse", "Ptr", hdc, "Int", cx - r, "Int", cy - r, "Int", cx + r + 1, "Int", cy + r + 1)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldP)
    DllCall("SelectObject", "Ptr", hdc, "Ptr", oldBr)
    DllCall("DeleteObject", "Ptr", pen)
    DllCall("DeleteObject", "Ptr", br)
}

; Text in colour fg, on a bg box ("" = no box).
MapText(hdc, x, y, txt, fg, bg) {
    DllCall("SetTextColor", "Ptr", hdc, "UInt", MapBGR(fg))
    if (bg = "") {
        DllCall("SetBkMode", "Ptr", hdc, "Int", 1)
    } else {
        DllCall("SetBkMode", "Ptr", hdc, "Int", 2)
        DllCall("SetBkColor", "Ptr", hdc, "UInt", MapBGR(bg))
    }
    DllCall("TextOutW", "Ptr", hdc, "Int", x, "Int", y, "WStr", txt, "Int", StrLen(txt))
}

MapTextWidth(hdc, txt) {
    VarSetCapacity(sz, 8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hdc, "WStr", txt, "Int", StrLen(txt), "Ptr", &sz)
    return NumGet(sz, 0, "Int")
}

; A line's name tag: coloured text on dark, or dark on colour when picked.
MapLabel(hdc, x, y, txt, hex, on) {
    MapText(hdc, x, y, txt, on ? "111827" : hex, on ? hex : "111827")
}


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

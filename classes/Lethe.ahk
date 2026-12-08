; =====================================================================
;  Lethe - class file for Elquines
;
;  Only what's special about Lethe is here: its labels and default keys,
;  and its lap. Everything else (window, settings, map, floors, dot,
;  summons, alarms...) comes from lib\Core.ahk.
; =====================================================================

; Lethe's settings are Lethe.ini, next to Elquines.ahk. The .exe carries
; a copy and puts it back if it's missing.
Lethe_Install() {
    if (A_IsCompiled && !FileExist(A_ScriptDir "\Lethe.ini"))
        FileInstall, Lethe.ini, %A_ScriptDir%\Lethe.ini, 0
}

; summonName: what the summon is called in messages.
; dropAfterSummon: false = carry on from the summon spot.
; rows: no extra settings beyond the core. override: renamed core settings.
Lethe_Info() {
    return {summonName: "Sol Janus"
        , dropAfterSummon: false
        , rows: {}
        , override: {"Keys/Attack": {label: "Impel", def: "e"}
            , "Skills/Start1": {label: "Summons", def: "r", help: "Pressed 3 times (about 1.5 s) when the bot starts and every time it resumes (R). The movement keys are let go first so the presses count."}
            , "Skills/Extra1Name": {def: "Q skill (20s)"}, "Skills/Extra1Key": {def: "q"}
            , "Skills/Extra2Name": {def: "W skill (20s)"}, "Skills/Extra2Key": {def: "w"}
            , "Skills/Extra3Name": {def: "A skill (1 min)"}, "Skills/Extra3Key": {def: "a"}
            , "Skills/Extra4Name": {def: "S skill (1 min)"}, "Skills/Extra4Key": {def: "s"}}}
}

; One lap, repeated forever. Origin, the start keys (Summons / R) and the
; extra skills (Q/W/A/S) are handled by the core. Sol Janus is placed on the
; way: whenever the lap passes one of its spots (Summons tab), and at the
; end of the lap for any spot it didn't pass.
Lethe_Run() {
    Loop {
        CastOriginIfReady()
        JanusLapStart()

        ; --- 1. Walk to the left end, attacking (climbs up on the way) ---
        WalkLeftTo(Map.leftEnd)
        NudgeRightTo(Map.leftNudge)
        Sleep 50

        ; --- 2. Walk right to the drop spot, then teleport down to the bottom ---
        WalkRightTo(Map.dropX, false, Lim.longWalk)
        DropDown()
        Sleep 300
        AttackStep()

        ; --- 3. Walk to the right end, climbing back up on the way ---
        if !FindMe()
            HoldKey(K.Right, 800)
        WalkRightTo(Map.rightEnd, true, Lim.longWalk)
        NudgeLeftTo(Map.rightNudge)

        ; --- 4. Back left to the end of the lap ---
        if !FindMe()
            HoldKey(K.Left, 800)
        WalkLeftTo(Map.returnX, true, Lim.longWalk)

        ; --- Sol Janus spots the lap didn't pass ---
        JanusLapEnd()
    }
}

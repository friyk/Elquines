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
            , "Keys/Janus": {label: "Sol Janus"}
            , "Cooldowns/Janus": {label: "Sol Janus", help: "Seconds before Sol Janus is placed again."}
            , "Skills/Start1": {label: "Summons", def: "r", help: "Pressed once when the bot starts and every time it resumes (R)."}
            , "Skills/Extra1Name": {def: "Q skill (20s)"}, "Skills/Extra1Key": {def: "q"}
            , "Skills/Extra2Name": {def: "W skill (20s)"}, "Skills/Extra2Key": {def: "w"}
            , "Skills/Extra3Name": {def: "A skill (1 min)"}, "Skills/Extra3Key": {def: "a"}
            , "Skills/Extra4Name": {def: "S skill (1 min)"}, "Skills/Extra4Key": {def: "s"}}}
}

; One lap, repeated forever. Origin, the start keys (Summons / R) and the
; extra skills (Q/W/A/S) are handled by the core.
Lethe_Run() {
    Loop {
        CastOriginIfReady()

        ; --- 1. Walk to the left end, attacking (climbs up on the way) ---
        WalkLeftTo(Map.leftEnd)
        NudgeRightTo(Map.leftNudge)
        Sleep 50

        ; --- Sol Janus 1 (Summons tab, spot 1), when ready ---
        if (Ready.janus) {
            PlaceJanus(1)
            StartCooldown("janus")
            janusSpot2 := true
        }

        ; --- 2. Walk right to the drop spot, then teleport down to the bottom ---
        WalkRightTo(Map.dropX, false, Lim.longWalk)
        DropDown()
        Sleep 300
        AttackStep()

        ; --- Sol Janus 2 (spot 2) in the same lap as spot 1 ---
        if (janusSpot2) {
            PlaceJanus(2)
            janusSpot2 := false
            janusSpot3 := true
        }

        ; --- 3. Walk to the right end, climbing back up on the way ---
        if !FindMe()
            HoldKey(K.Right, 800)
        WalkRightTo(Map.rightEnd, true, Lim.longWalk)
        NudgeLeftTo(Map.rightNudge)

        ; --- Sol Janus 3 (spot 3) ---
        if (janusSpot3) {
            PlaceJanus(3)
            janusSpot3 := false
        }

        ; --- 4. Back left to the end of the lap ---
        if !FindMe()
            HoldKey(K.Left, 800)
        WalkLeftTo(Map.returnX, true, Lim.longWalk)
    }
}

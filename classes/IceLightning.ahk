; =====================================================================
;  Ice/Lightning - class file for Elquines
;
;  Only what's special about Ice/Lightning is here: its extra skills and
;  buffs (settings rows, timers), labels/defaults, and its lap. Everything
;  else (window, settings, map, floors, dot, Janus spots, alarms...) comes
;  from lib\Core.ahk.
; =====================================================================

; Unpacks Ice/Lightning's example settings (used for the first run).
IceLightning_Install() {
    FileInstall, classes\IceLightning.example.ini, %A_ScriptDir%\Assets\IceLightning.example.ini, 1
}

; summonName: what the summon is called in messages.
; dropAfterSummon: true = drop to the bottom floor after placing Janus.
; rows: extra settings, added where the core list has @keys1, @cd1, ...
; override: renamed core settings / different defaults.
IceLightning_Info() {
    keys1 =
    (LTrim
    Keys|Keys|Orb|Orb|okey|r|K|Orb|Cast while walking, whenever its cooldown is ready.
    Keys|Keys|Thunder|Thunder|okey|w|K|Thunder|Cast from the bottom floor at the Thunder spot.
    Keys|Keys|Snow|Snow|okey|a|K|Snow|Cast at the skill spot on the left.
    Keys|Keys|Spear|Spear|okey|d|K|Spear|Cast at the skill spot on the left.
    Keys|Keys|Shower|Shower|okey|PgDn|K|Shower|Cast from the upper platform at the Shower spot.
    Keys|Keys|IceAge|Ice Age|okey|f|K|IceAge|Cast from the platform on the way back.
    Keys|Keys|Blizzard|Blizzard|okey|t|K|Blizzard|Cast on its own timer, wherever you are.
    )
    keys2 =
    (LTrim
    Keys|||Buffs|head
    Keys|Keys|Infinity|Infinity|okey|4|K|Infinity|Infinity and Infinity 2 take turns.
    Keys|Keys|Infinity2|Infinity 2|okey|5|K|Infinity2|Infinity and Infinity 2 take turns.
    Keys|Keys|Spider|Spider|okey|2|K|Spider|Spider, then Seren, then Spider again.
    Keys|Keys|Seren|Seren|okey|1|K|Seren|Spider, then Seren, then Spider again.
    )
    cd1 =
    (LTrim
    Cooldowns|Cooldowns|Orb|Orb|sec|5|CD|orb|Seconds before Orb is used again.
    Cooldowns|Cooldowns|Thunder|Thunder|sec|38|CD|thunder|Seconds before Thunder is used again.
    Cooldowns|Cooldowns|Snow|Snow|sec|114|CD|snow|Seconds before Snow is used again.
    Cooldowns|Cooldowns|Spear|Spear|sec|30|CD|spear|Seconds before Spear is used again.
    Cooldowns|Cooldowns|Shower|Shower|sec|57|CD|shower|Seconds before Shower is used again.
    Cooldowns|Cooldowns|IceAge|Ice Age|sec|57|CD|iceage|Seconds before Ice Age is used again.
    Cooldowns|Cooldowns|Blizzard|Blizzard|sec|30|CD|blizzard|Blizzard is cast this often.
    )
    cd2 =
    (LTrim
    Cooldowns|||Buffs|head
    Cooldowns|Cooldowns|Infinity|Infinity gap|sec|128|CD|infinity|Time between Infinity and Infinity 2 (they take turns).
    Cooldowns|Cooldowns|SpiderToSeren|Spider to Seren|sec|50|CD|spiderToSeren|After Spider, wait this long, then Seren.
    Cooldowns|Cooldowns|SerenToSpider|Seren to Spider|sec|190|CD|serenToSpider|After Seren, wait this long, then Spider.
    )
    mapRows =
    (LTrim
    Map|Map|SkillSpotX|Spear / Snow spot|posx|48|Map|skillSpotX|Where Spear and Snow are cast.
    Map|Map|ShowerSpotX|Shower spot|posx|120|Map|showerSpotX|Where Shower is cast (from the upper platform).
    Map|Map|IceAgeSpotX|Ice Age spot|posx|150|Map|iceAgeSpotX|Where Ice Age is cast on the way back.
    )
    return {summonName: "Janus"
        , dropAfterSummon: true
        , rows: {keys1: keys1, keys2: keys2, cd1: cd1, cd2: cd2, map: mapRows}
        , override: {"Keys/Janus": {label: "Janus", def: "9"}
            , "Cooldowns/Janus": {label: "Janus", help: "Seconds before Janus is placed again."}
            , "Map/ThunderSpotX": {label: "Thunder spot", help: "Where the bot drops to the bottom floor and casts Thunder."}
            , "Skills/StartKeyDelay": {def: "5"}
            , "Keys/RandomKey": {def: "z"}
            , "Keys/Pet": {def: ","}}}
}

; Before Origin at start: start the buff timers and arm the class skills.
IceLightning_BeforeStart() {
    Infinity()
    Spider()
    for skill, keyName in {thunder: "Thunder", snow: "Snow", spear: "Spear", shower: "Shower", iceage: "IceAge"}
        Ready[skill] := (K[keyName] != "")
    Blizzard()
}

; One lap, repeated forever.
IceLightning_Run() {
    Loop {
        ; --- Origin, cast where you stand ---
        CastOriginIfReady()

        ; --- Walk to the left end, attacking ---
        WalkLeftTo(Map.leftEnd)
        NudgeRightTo(Map.leftNudge)
        Sleep 50

        ; --- Janus #1 (left platform) ---
        if (Ready.janus) {
            PlaceJanus(1)
            StartCooldown("janus")
            janusSpot2 := true
        }

        ; --- Spear and Snow at the left skill spot ---
        if (Ready.spear) {
            WalkRightTo(Map.skillSpotX, false, Lim.walk)
            Cast(K.Spear, 3, Tm.skillMin, Tm.skillMax)
            Sleep 455
            StartCooldown("spear")
        }
        if (Ready.snow) {
            WalkRightTo(Map.skillSpotX, false, Lim.walk)
            Cast(K.Snow, 3, Tm.skillMin, Tm.skillMax)
            Sleep 500
            StartCooldown("snow")
        }

        ; --- Thunder from the bottom floor ---
        WalkRightTo(Map.dropX, false, Lim.longWalk)
        if (Ready.thunder) {
            DropDown()
            Sleep 300
            Cast(K.Thunder, 1, Tm.skillMin, Tm.skillMax)
            Sleep 500
            StartCooldown("thunder")
        } else {
            AttackStep()
        }

        ; --- Janus #2 (middle) ---
        if (janusSpot2) {
            PlaceJanus(2)
            janusSpot2 := false
            janusSpot3 := true
        }

        ; --- Shower from the upper platform ---
        WalkRightTo(Map.showerSpotX, true, Lim.longWalk)
        if (Ready.shower) {
            ClimbUp(Lim.climb)
            Sleep 300
            Cast(K.Shower, 3, Tm.skillMin, Tm.skillMax)
            Sleep 455
            StartCooldown("shower")
            DropDown()
            Sleep 100
        }

        ; --- Walk to the right end ---
        if !FindMe()
            HoldKey(K.Right, 800)
        WalkRightTo(Map.rightEnd, true, Lim.walk)
        NudgeLeftTo(Map.rightNudge)

        ; --- Janus #3 (right platform) ---
        if (janusSpot3) {
            PlaceJanus(3)
            janusSpot3 := false
        }

        ; --- Ice Age on the way back ---
        if !FindMe()
            HoldKey(K.Left, 800)
        WalkLeftTo(Map.iceAgeSpotX)
        if (Ready.iceage) {
            KeyUp(K.Left), KeyUp(K.Teleport)
            Sleep 100
            ClimbUp(Lim.climbIceAge)
            Sleep 100
            Cast(K.IceAge, 3, Tm.skillMin, Tm.skillMax)
            Sleep 500
            StartCooldown("iceage")
            DropDown()
            Sleep 100
        }

        ; --- Back to the start of the lap ---
        WalkLeftTo(Map.returnX, true)
    }
}

; ---- Buff timers (run on their own schedule, interrupting the lap) ----
BuffCast(key, waitAfter := 500) {
    if (key = "")
        return
    ReleaseHeldKeys()
    Sleep 500
    Cast(key, 3, Tm.buffMin, Tm.buffMax)
    Sleep % waitAfter
}

Infinity() {
    BuffCast(K.Infinity)
    SetTimer, Infinity2, % -CD.infinity
}
Infinity2() {
    BuffCast(K.Infinity2, 1000)
    SetTimer, Infinity, % -CD.infinity
}
Spider() {
    BuffCast(K.Spider)
    SetTimer, Seren, % -CD.spiderToSeren
}
Seren() {
    BuffCast(K.Seren)
    SetTimer, Spider, % -CD.serenToSpider
}
Blizzard() {
    BuffCast(K.Blizzard)
    SetTimer, Blizzard, % -CD.blizzard
}

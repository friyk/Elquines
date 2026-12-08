; =====================================================================
;  Elquines  (AutoHotkey v1.1)
;
;  Run this file (or Elquines.exe). Pick your class in the dropdown at
;  the top of the window; each class has its own settings file
;  (Lethe.ini, IceLightning.ini, ...).
;
;  Adding a class:
;    1. Copy classes\Lethe.ahk to classes\<Id>.ahk and rename its
;       functions to <Id>_Install / <Id>_Info / <Id>_Run.
;    2. Add <Id>.ini next to this file (its settings, e.g. a copy of Lethe.ini).
;    3. Add it to the Classes list below and #Include it at the bottom.
; =====================================================================

#NoEnv
#SingleInstance, Force
#InstallKeybdHook
#MaxThreadsPerHotkey 1
SendMode Input
CoordMode, Pixel, Client

; vX.Y: X goes up when a class is added, Y for every other change
; (UI, settings files, repo layout, bug fixes). Matches the GitHub release tag.
global AppVersion := "v2.10"

; id = file names (classes\<id>.ahk, <id>.ini), name = shown in the dropdown.
global Classes := [{id: "Lethe", name: "Lethe"}
    , {id: "IceLightning", name: "Ice/Lightning"}]

#Include %A_ScriptDir%\lib\Core.ahk
#Include %A_ScriptDir%\classes\Lethe.ahk
#Include %A_ScriptDir%\classes\IceLightning.ahk

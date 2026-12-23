.pragma library

// SettingsNav — the one map of SYS.CFG: tabs, their sections, and the aliases that keep old deep links
// ("look/desktop", "windows/effects", "cfg open hypr") working. The sidebar, the compact header, the section
// strips, Ctrl+K groups, Alt+1..7 and the cfg IPC all read this table, so they can never disagree.
// Plan: docs/superpowers/plans/2026-12-20-settings-ia.md

var TABS = [
    { v: "home",    t: "HOME",    icon: "bento",  sections: [] },
    { v: "look",    t: "THEME",   icon: "eyedropper", sections: [ { v: "colours", t: "COLOURS" }, { v: "shape", t: "SHAPE" }, { v: "motion", t: "MOTION" } ] },
    { v: "bar",     t: "BAR",     icon: "bars",   sections: [ { v: "layout", t: "LAYOUT" }, { v: "ink", t: "INK LINE" }, { v: "modules", t: "MODULES" }, { v: "notch", t: "NOTCH & PILL" },
                                                              { v: "hide", t: "AUTO-HIDE" }, { v: "visualiser", t: "VISUALISER" }, { v: "clock", t: "CLOCK" } ] },
    { v: "desktop", t: "DESKTOP", icon: "monitor", sections: [ { v: "wallpaper", t: "WALLPAPER" }, { v: "widgets", t: "WIDGETS" }, { v: "dock", t: "DOCK & PET" }, { v: "backdrops", t: "BACKDROPS" } ] },
    { v: "windows", t: "WINDOWS", icon: "agents", sections: [ { v: "layout", t: "LAYOUT" }, { v: "look", t: "LOOK" }, { v: "frames", t: "FRAMES" } ] },
    { v: "panels",  t: "PANELS",  icon: "panels",  sections: [ { v: "launcher", t: "LAUNCHER" }, { v: "control", t: "CONTROL CENTER" }, { v: "music", t: "MUSIC" } ] },
    { v: "system",  t: "SYSTEM",  icon: "gear",   sections: [ { v: "screen", t: "SCREEN & LOCK" }, { v: "privacy", t: "PRIVACY" }, { v: "history", t: "HISTORY" },
                                                              { v: "advanced", t: "ADVANCED" }, { v: "about", t: "ABOUT" } ] }
]

// a themed bar style hides the classic bar, so only its shared sections stay
var THEMED_BAR_SECTIONS = ["layout", "clock"]

// old tab ids -> tab[/section]
var TAB_ALIAS = {
    modules: "bar/modules", geometry: "look/shape", theme: "look", style: "look", pen: "look",
    hyprland: "windows/layout", hypr: "windows/layout", hud: "windows", frames: "windows/frames",
    lab: "system/advanced", reset: "system/history", launcher: "panels/launcher", music: "panels/music",
    widgets: "desktop/widgets", wallpaper: "desktop/wallpaper", inkline: "bar/ink"
}
// old tab/section -> new tab/section
var SECTION_ALIAS = {
    "bar/appearance": "bar/layout", "bar/surface": "bar/layout", "bar/prism": "bar/notch", "bar/pill": "bar/notch",
    "look/colour": "look/colours", "look/glass": "look/shape", "look/desktop": "desktop/wallpaper",
    "windows/frame": "windows/frames", "windows/effects": "windows/look",
    "system/reset": "system/history", "system/tools": "system/advanced"
}

function tabOf(v) {
    for (var i = 0; i < TABS.length; i++) if (TABS[i].v === v) return TABS[i]
    return null
}

// "tab", "tab/section" or any old alias -> { tab, section } ("" section = the tab's first)
function resolve(path) {
    var p = String(path || "").trim().toLowerCase()
    var i = p.indexOf("/")
    var tab = i >= 0 ? p.slice(0, i) : p, sec = i >= 0 ? p.slice(i + 1) : ""
    if (!tabOf(tab) && TAB_ALIAS[tab]) {
        var a = TAB_ALIAS[tab], j = a.indexOf("/")
        tab = j >= 0 ? a.slice(0, j) : a
        if (!sec && j >= 0) sec = a.slice(j + 1)
    }
    if (!tabOf(tab) && !sec) {                 // a bare section name ("dock", "privacy") when only one tab has it
        var hit = []
        for (var m = 0; m < TABS.length; m++) for (var q = 0; q < TABS[m].sections.length; q++) if (TABS[m].sections[q].v === tab) hit.push(TABS[m].v)
        if (hit.length === 1) { sec = tab; tab = hit[0] }
    }
    if (!tabOf(tab)) return { tab: "home", section: "" }
    var s = SECTION_ALIAS[tab + "/" + sec]
    if (s) { var k = s.indexOf("/"); tab = s.slice(0, k); sec = s.slice(k + 1) }
    var t = tabOf(tab), ok = false
    for (var n = 0; n < t.sections.length; n++) if (t.sections[n].v === sec) ok = true
    return { tab: tab, section: ok ? sec : "" }
}

function normTab(t) { return resolve(String(t || "").split("/")[0]).tab }

function sectionsFor(tab, classicBar) {
    var t = tabOf(tab)
    if (!t) return []
    if (tab === "bar" && classicBar === false) return t.sections.filter(function (s) { return THEMED_BAR_SECTIONS.indexOf(s.v) >= 0 })
    return t.sections
}

function tabTitle(v) { var t = tabOf(normTab(v)); return t ? t.t : "HOME" }
function sectionTitle(tab, sec) {
    var t = tabOf(tab)
    if (!t) return ""
    for (var i = 0; i < t.sections.length; i++) if (t.sections[i].v === sec) return t.sections[i].t
    return String(sec || "").toUpperCase()
}

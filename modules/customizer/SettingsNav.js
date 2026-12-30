.pragma library

// SettingsNav — the one map of SYS.CFG: tabs, their sections, and the aliases that keep old deep links
// ("look/desktop", "windows/effects", "cfg open hypr") working. The sidebar, the compact header, the section
// strips, Ctrl+K groups, Alt+1..7 and the cfg IPC all read this table, so they can never disagree.
// Every page has one job, and its first card is what you came for; rarer cards start closed under it.
// Plan: docs/superpowers/plans/2026-12-20-settings-ia.md

var TABS = [
    { v: "home",    t: "HOME",    icon: "bento",  sections: [] },
    { v: "look",    t: "THEME",   icon: "eyedropper", sections: [ { v: "colours", t: "COLOURS & TEXT" }, { v: "shape", t: "CORNERS & GLASS" }, { v: "shadows", t: "SHADOWS" }, { v: "motion", t: "MOTION" }, { v: "ink", t: "INK" } ] },
    { v: "bar",     t: "BAR",     icon: "bars",   sections: [ { v: "layout", t: "LAYOUT" }, { v: "style", t: "STYLE" }, { v: "modules", t: "MODULES" }, { v: "notch", t: "NOTCH & PILL" }, { v: "frame", t: "SCREEN FRAME" } ] },
    { v: "desktop", t: "DESKTOP", icon: "monitor", sections: [ { v: "wallpaper", t: "WALLPAPER" }, { v: "widgets", t: "WIDGETS" }, { v: "dock", t: "DOCK, PET & ASH" } ] },
    { v: "windows", t: "WINDOWS", icon: "agents", sections: [ { v: "layout", t: "LAYOUT" }, { v: "look", t: "LOOK" }, { v: "frames", t: "BORDERS" } ] },
    { v: "panels",  t: "PANELS",  icon: "panels",  sections: [ { v: "launcher", t: "LAUNCHER" }, { v: "control", t: "CONTROL CENTER" }, { v: "music", t: "MUSIC" }, { v: "games", t: "GAMES" }, { v: "radio", t: "RADIO" }, { v: "news", t: "NEWS" } ] },
    { v: "system",  t: "SYSTEM",  icon: "gear",   sections: [ { v: "screen", t: "LOCK & PRIVACY" }, { v: "history", t: "UNDO & RESET" }, { v: "about", t: "ABOUT" } ] }
]

// a themed bar style hides the classic bar, so only its shared sections stay (MODULES then holds just the clock)
var THEMED_BAR_SECTIONS = ["layout", "modules", "frame"]

// old tab ids -> tab[/section][#card]: the card is opened and scrolled to
var TAB_ALIAS = {
    modules: "bar/modules", geometry: "look/shape", theme: "look", style: "look", pen: "look",
    hyprland: "windows/layout", hypr: "windows/layout", hud: "windows", frames: "windows/frames",
    lab: "system/about", reset: "system/history", launcher: "panels/launcher", music: "panels/music", games: "panels/games", radio: "panels/radio", news: "panels/news",
    widgets: "desktop/widgets", wallpaper: "desktop/wallpaper", inkline: "bar/style#Ink line and pictures",
    hide: "bar/layout#Auto-hide", clock: "bar/modules#Clock", visualiser: "bar/modules#Audio visualiser", shadow: "look/shadows",
    backdrops: "look/ink", privacy: "system/screen#Activity privacy", recording: "system/screen#Screen recording"
}
// old tab/section -> new tab/section[#card]
var SECTION_ALIAS = {
    "bar/appearance": "bar/layout", "bar/surface": "bar/layout", "bar/prism": "bar/notch#Prism", "bar/pill": "bar/notch#Activity pill",
    "bar/ink": "bar/style#Ink line and pictures", "bar/hide": "bar/layout#Auto-hide", "bar/visualiser": "bar/modules#Audio visualiser", "bar/clock": "bar/modules#Clock",
    "look/colour": "look/colours", "look/glass": "look/shape", "look/desktop": "desktop/wallpaper", "desktop/backdrops": "look/ink",
    "windows/frame": "windows/frames", "windows/effects": "windows/look", "windows/borders": "windows/frames",
    "system/privacy": "system/screen#Activity privacy", "system/reset": "system/history", "system/tools": "system/about", "system/advanced": "system/about"
}

function tabOf(v) {
    for (var i = 0; i < TABS.length; i++) if (TABS[i].v === v) return TABS[i]
    return null
}

function split(path) {
    var h = path.indexOf("#"), card = h >= 0 ? path.slice(h + 1) : ""
    if (h >= 0) path = path.slice(0, h)
    var i = path.indexOf("/")
    return { tab: i >= 0 ? path.slice(0, i) : path, sec: i >= 0 ? path.slice(i + 1) : "", card: card }
}

// "tab", "tab/section" or any old alias -> { tab, section, card } ("" section = the tab's first, "" card = its top)
function resolve(path) {
    var p = split(String(path || "").trim().toLowerCase())
    var tab = p.tab, sec = p.sec, card = ""
    if (!tabOf(tab) && TAB_ALIAS[tab]) {
        var a = split(TAB_ALIAS[tab])
        tab = a.tab
        if (!sec) { sec = a.sec; card = a.card }
    }
    if (!tabOf(tab) && !sec) {                 // a bare section name ("dock", "notch") when only one tab has it
        var hit = []
        for (var m = 0; m < TABS.length; m++) for (var q = 0; q < TABS[m].sections.length; q++) if (TABS[m].sections[q].v === tab) hit.push(TABS[m].v)
        if (hit.length === 1) { sec = tab; tab = hit[0] }
    }
    if (!tabOf(tab)) return { tab: "home", section: "", card: "" }
    var s = SECTION_ALIAS[tab + "/" + sec]
    if (s) { var k = split(s); tab = k.tab; sec = k.sec; card = k.card }
    var t = tabOf(tab), ok = false
    for (var n = 0; n < t.sections.length; n++) if (t.sections[n].v === sec) ok = true
    return { tab: tab, section: ok ? sec : "", card: ok ? card : "" }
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

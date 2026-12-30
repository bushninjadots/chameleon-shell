.pragma library

// CommandPalette — pure fuzzy matcher and provider rankers for Inkform Command Palette.
// Prefixes: `=` (calculator + units), `:` (emoji + glyphs), `>` / `cmd:` (settings + shell actions), `n+ ` (quick note), `n ` (notes), `w ` (windows), `a ` (agents), `t ` (timeline).

function fuzzyScore(q, text) {
    if (!text) return -1
    var s = String(text).toLowerCase()
    var ql = String(q || "").toLowerCase()
    if (!ql) return 0
    if (s === ql) return 1000
    if (s.indexOf(ql) === 0) return 800 - Math.min(80, s.length - ql.length)
    var idx = s.indexOf(ql)
    if (idx > 0) return (/[\s\-_.]/.test(s[idx - 1]) ? 650 : 450) - Math.min(80, idx)
    var qi = 0, score = 0, last = -2
    for (var i = 0; i < s.length && qi < ql.length; i++) {
        if (s[i] === ql[qi]) {
            if (i === last + 1) score += 18
            else if (i === 0 || /[\s\-_.]/.test(s[i - 1])) score += 14
            else score += 4
            last = i
            qi++
        }
    }
    return qi === ql.length ? (180 + score - Math.min(60, s.length)) : -1
}

function parsePrefix(rawQuery) {
    var raw = String(rawQuery || "")
    var trimmed = raw.replace(/^\s+/, "")
    if (trimmed.indexOf("=") === 0) return { mode: "calc", term: trimmed.slice(1).trim() }
    if (trimmed.indexOf(":") === 0) return { mode: "emoji", term: trimmed.slice(1).trim() }
    if (trimmed.indexOf(">") === 0) return { mode: "actions", term: trimmed.slice(1).trim() }
    if (trimmed.toLowerCase().indexOf("cmd:") === 0) return { mode: "actions", term: trimmed.slice(4).trim() }
    if (/^n\+\s+/i.test(trimmed)) return { mode: "noteAdd", term: trimmed.replace(/^n\+\s+/i, "").trim() }
    // the space matters: a bare letter is still the start of an app's name
    if (/^n\s+/i.test(trimmed)) return { mode: "notes", term: trimmed.slice(1).trim() }
    if (/^w\s+/i.test(trimmed)) return { mode: "windows", term: trimmed.slice(1).trim() }
    if (/^a\s+/i.test(trimmed)) return { mode: "agents", term: trimmed.slice(1).trim() }
    if (/^t\s+/i.test(trimmed)) return { mode: "timeline", term: trimmed.slice(1).trim() }
    return null
}

function shellActions() {
    return [
        { id: "ctx-auto", name: "Context: Auto", sub: "Switch automatically by app, battery, DND & media", keywords: "context profile auto smart", action: "context", arg: "auto" },
        { id: "ctx-coding", name: "Context: Coding", sub: "Elevate Herdr alerts & quiet track popups", keywords: "context coding dev work", action: "context", arg: "coding" },
        { id: "ctx-gaming", name: "Context: Gaming", sub: "Low motion, suspend blur/shadows & quiet alerts", keywords: "context gaming performance", action: "context", arg: "gaming" },
        { id: "ctx-focus", name: "Context: Focus", sub: "Quiet non-critical alerts & popups", keywords: "context focus study", action: "context", arg: "focus" },
        { id: "ctx-battery", name: "Context: Battery", sub: "Power-saving mode: low motion & throttled polls", keywords: "context battery eco power", action: "context", arg: "battery" },
        { id: "ctx-music", name: "Context: Music", sub: "Expand playback in dynamic activity island", keywords: "context music audio media", action: "context", arg: "music" },
        { id: "ctx-pres", name: "Context: Presentation", sub: "Hide all toasts and overlays while sharing", keywords: "context presentation screen share", action: "context", arg: "presentation" },
        { id: "ctx-off", name: "Context: Off", sub: "Restore saved shell settings", keywords: "context off normal reset", action: "context", arg: "off" },
        { id: "act-dnd", name: "Toggle Do Not Disturb", sub: "Silence incoming notification popups", keywords: "dnd notifications quiet", action: "dnd", arg: "" },
        { id: "act-timeline", name: "Activity History", sub: "Notifications, clipboard, screenshots, notes and agents by time", keywords: "timeline unified history activity", action: "timeline", arg: "" },
        { id: "act-stash", name: "Stash", sub: "Put files and text aside, drag them out later", keywords: "stash shelf files hold drop keep phone", action: "stash", arg: "" },
        { id: "act-lens", name: "Search by Picture", sub: "Select part of the screen: read its text, translate or look it up", keywords: "lens google image picture ocr text qr screen", action: "lens", arg: "" },
        { id: "act-songid", name: "What Song Is This", sub: "Listens to what the computer plays and names it", keywords: "song id shazam identify music recognise", action: "songid", arg: "" },
        { id: "act-privacy", name: "Privacy", sub: "Microphone, screen sharing, clipboard and who is using them", keywords: "privacy mic microphone camera panic share", action: "privacy", arg: "" },
        { id: "act-control", name: "Control Centre", sub: "Wi-Fi, Bluetooth, sound, calendar and the computer", keywords: "control center centre bento quick settings wifi bluetooth volume calendar", action: "control", arg: "" },
        { id: "act-notifs", name: "Notifications", sub: "What you missed", keywords: "notifications history missed alerts", action: "notifs", arg: "" },
        { id: "act-overview", name: "Workspaces", sub: "All your windows, workspace by workspace", keywords: "workspaces overview windows desktops", action: "overview", arg: "" },
        { id: "act-notes-side", name: "Toggle Notes", sub: "To-dos, notes, days and scratch beside the focused window", keywords: "notes scratchpad todo side", action: "notesSide", arg: "" },
        { id: "act-notes", name: "Open Notes, Wide", sub: "The list and a note side by side", keywords: "notes stage calendar", action: "notes", arg: "" },
        { id: "act-cfg", name: "Open settings", sub: "Looks, bar, wallpaper, windows and panels", keywords: "sys.cfg customizer presets settings config theme bar", action: "settings", arg: "" },
        { id: "act-edit", name: "Toggle Bar Edit Mode", sub: "Drag, reorder & customize bar modules", keywords: "edit bar layout modules", action: "editBar", arg: "" },
        { id: "act-rec", name: "Toggle Screen Recording", sub: "Start or stop screen capture", keywords: "record video screen capture", action: "record", arg: "" },
        { id: "act-wall", name: "Open Wallpaper Switcher", sub: "Browse wallpapers & Matugen schemes", keywords: "wallpaper background theme", action: "wallpaper", arg: "" },
        { id: "act-setups", name: "Workspace Setups & Sessions", sub: "Launch setups or save/restore window sessions", keywords: "setups sessions workspace layout", action: "setups", arg: "" },
        { id: "act-skins", name: "Skins", sub: "Save how your desktop looks and switch between them", keywords: "skins look theme desktop save switch setup chameleon", action: "skins", arg: "" },
        { id: "act-herdr", name: "Open Herdr Agent Hub", sub: "Inspect active coding agents & jump to pane", keywords: "herdr agents terminal claude", action: "herdr", arg: "" },
        { id: "act-deck", name: "Open Command Deck", sub: "Keys, tools & curated terminal commands", keywords: "deck shortcuts keys commands", action: "deck", arg: "" },
        { id: "act-power", name: "Open Power Menu", sub: "Lock, suspend, reboot or shutdown", keywords: "power lock sleep reboot", action: "power", arg: "" },
        { id: "act-backdrop-ribbons", name: "Flow: Ribbons", sub: "Change the ink backdrop", keywords: "flow silk backdrop ribbons ink background", action: "backdrop", arg: "ribbons" },
        { id: "act-backdrop-sea", name: "Flow: Silk Sea", sub: "Change the ink backdrop", keywords: "flow silk backdrop sea ocean waves", action: "backdrop", arg: "sea" },
        { id: "act-backdrop-threads", name: "Flow: Fine Threads", sub: "Change the ink backdrop", keywords: "flow silk backdrop threads hairlines", action: "backdrop", arg: "threads" },
        { id: "act-backdrop-aurora", name: "Flow: Aurora Curtains", sub: "Change the ink backdrop", keywords: "flow silk backdrop aurora curtains", action: "backdrop", arg: "aurora" },
        { id: "act-backdrop-contours", name: "Flow: Ink Contours", sub: "Change the ink backdrop", keywords: "flow silk backdrop contours topo isolines", action: "backdrop", arg: "contours" },
        { id: "act-backdrop-vortex", name: "Flow: Currents", sub: "Change the ink backdrop", keywords: "flow silk backdrop currents vortex swirl", action: "backdrop", arg: "vortex" },
        { id: "act-backdrop-off", name: "Flow: Off", sub: "Change the ink backdrop", keywords: "flow silk backdrop off none disable", action: "backdrop", arg: "off" },
        { id: "act-inkLevel-full", name: "Ink: Full", sub: "Set the ink of the whole shell", keywords: "ink full level amount all", action: "inkLevel", arg: "full" },
        { id: "act-inkLevel-light", name: "Ink: Light", sub: "Set the ink of the whole shell", keywords: "ink light level amount performance fewer half", action: "inkLevel", arg: "light" },
        { id: "act-inkLevel-off", name: "Ink: Off", sub: "Set the ink of the whole shell", keywords: "ink off level amount none disable", action: "inkLevel", arg: "off" },
        { id: "act-pointerInk-off", name: "Pointer Wake: Off", sub: "Change pointer particles", keywords: "pointer wake ink particles off disable", action: "pointerInk", arg: "off" },
        { id: "act-pointerInk-subtle", name: "Pointer Wake: Subtle", sub: "Change pointer particles", keywords: "pointer wake particles ink subtle", action: "pointerInk", arg: "subtle" },
        { id: "act-pointerInk-lively", name: "Pointer Wake: Lively", sub: "Change pointer particles", keywords: "pointer wake particles ink lively", action: "pointerInk", arg: "lively" },
        { id: "act-glyph-morph", name: "Glyph: Morph (Live)", sub: "Cycle continuously between all Arrival forms", keywords: "glyph orb arrival ring shape morph auto", action: "inkGlyph", arg: "morph" },
        { id: "act-glyph-crescent", name: "Glyph: Crescent (C-Arc)", sub: "Classic open Arrival ring shape", keywords: "glyph orb arrival ring shape crescent c-arc", action: "inkGlyph", arg: "crescent" },
        { id: "act-glyph-halo", name: "Glyph: Halo (Ouroboros)", sub: "Closed living-ink ring shape", keywords: "glyph orb arrival ring shape halo closed", action: "inkGlyph", arg: "halo" },
        { id: "act-glyph-eclipse", name: "Glyph: Eclipse (Twin Arcs)", sub: "Opposing ink arcs on offset orbits", keywords: "glyph orb arrival ring shape eclipse twin", action: "inkGlyph", arg: "eclipse" },
        { id: "act-glyph-trilobe", name: "Glyph: Trilobe (3-Fold)", sub: "Sculpted 3-petal Arrival logogram", keywords: "glyph orb arrival ring shape trilobe petal", action: "inkGlyph", arg: "trilobe" },
        { id: "act-glyph-spiral", name: "Glyph: Spiral (Brush)", sub: "Coiled calligraphic ink spiral", keywords: "glyph orb arrival ring shape spiral brush", action: "inkGlyph", arg: "spiral" },
        { id: "act-glyph-fracture", name: "Glyph: Fracture", sub: "Seven broken ink arcs", keywords: "glyph orb arrival ring shape fracture", action: "inkGlyph", arg: "fracture" },
        { id: "act-glyph-bloom", name: "Glyph: Bloom", sub: "Nine swept petals", keywords: "glyph orb arrival ring shape bloom", action: "inkGlyph", arg: "bloom" },
        { id: "act-glyph-vortex", name: "Glyph: Vortex", sub: "Three curling blades", keywords: "glyph orb arrival ring shape vortex", action: "inkGlyph", arg: "vortex" },
        { id: "act-glyph-binary", name: "Glyph: Binary", sub: "Interlocked elliptical rings", keywords: "glyph orb arrival ring shape binary", action: "inkGlyph", arg: "binary" },
        { id: "act-glyph-logogram", name: "Glyph: Logogram", sub: "Forked brush mark inside a broken seal", keywords: "glyph orb arrival ring shape logogram", action: "inkGlyph", arg: "logogram" },
        { id: "act-glyph-nebula", name: "Glyph: Nebula", sub: "Broken belt of drifting ink grains", keywords: "glyph orb arrival ring shape nebula", action: "inkGlyph", arg: "nebula" },
        { id: "act-timer-15", name: "Focus Timer: 15m", sub: "Start a focus countdown", keywords: "focus timer pomodoro 15m 15 minutes", action: "timer", arg: "15:Focus 15m" },
        { id: "act-timer-25", name: "Focus Timer: 25m", sub: "Start a focus countdown", keywords: "focus timer pomodoro 25m 25 minutes", action: "timer", arg: "25:Focus 25m" },
        { id: "act-timer-45", name: "Focus Timer: 45m", sub: "Start a focus countdown", keywords: "focus timer pomodoro 45m 45 minutes", action: "timer", arg: "45:Focus 45m" },
        { id: "act-widgetsEdit", name: "Widgets: Toggle Edit Mode", sub: "Move and resize desktop widgets", keywords: "widgets desktop edit move resize", action: "widgetsEdit", arg: "" },
        { id: "act-widgetAdd-clock", name: "Widget: Add Clock Orb", sub: "Add to the focused monitor", keywords: "widget desktop add clock orb monolith", action: "widgetAdd", arg: "clock" },
        { id: "act-widgetAdd-media", name: "Widget: Add Media Orb", sub: "Add to the focused monitor", keywords: "widget desktop add media music orb", action: "widgetAdd", arg: "media" },
        { id: "act-widgetAdd-lyrics", name: "Widget: Add Live Lyrics", sub: "The words of the song that plays, in time", keywords: "widget desktop add lyrics words song music karaoke", action: "widgetAdd", arg: "lyrics" },
        { id: "act-widgetAdd-games", name: "Widget: Add Continue Playing", sub: "Your last game, one click away", keywords: "widget desktop add games continue playing last cover launcher", action: "widgetAdd", arg: "games" },
        { id: "act-widgetAdd-week", name: "Widget: Add Your Week", sub: "How long you played and listened, day by day", keywords: "widget desktop add your week hours games music artists history recap", action: "widgetAdd", arg: "week" },
        { id: "act-widgetAdd-songs", name: "Widget: Add Your Songs", sub: "How often you played each song", keywords: "widget desktop add your songs music stats plays most played count tracks", action: "widgetAdd", arg: "songs" },
        { id: "act-widgetAdd-wiki", name: "Widget: Add Artist Wiki", sub: "A page about whoever is playing", keywords: "widget desktop add artist band wiki wikipedia biography members records discography music", action: "widgetAdd", arg: "wiki" },
        { id: "act-widgetAdd-telemetry", name: "Widget: Add Vitals Arc", sub: "Add to the focused monitor", keywords: "widget desktop add vitals cpu ram telemetry", action: "widgetAdd", arg: "telemetry" },
        { id: "act-widgetAdd-herdr", name: "Widget: Add Herdr Agents", sub: "Add to the focused monitor", keywords: "widget desktop add herdr agents pulse", action: "widgetAdd", arg: "herdr" },
        { id: "act-widgetAdd-gitinfo", name: "Widget: Add Git Info", sub: "Show repository status", keywords: "widget git info repository branch", action: "widgetAdd", arg: "gitinfo" },
        { id: "act-widgetAdd-github", name: "Widget: Add GitHub", sub: "Show GitHub contributions", keywords: "widget github contributions heatmap", action: "widgetAdd", arg: "github" },
        { id: "act-widgetAdd-sysactivity", name: "Widget: Add System Activity", sub: "Show desktop activity", keywords: "widget activity system heatmap", action: "widgetAdd", arg: "sysactivity" },
        { id: "act-widgetsPreset-coding", name: "Widgets: Coding Layout", sub: "Apply the six-widget coding layout", keywords: "widgets coding desktop preset", action: "widgetPreset", arg: "coding" },
        { id: "act-git-refresh", name: "Git: Refresh Activity", sub: "Update Git activity now", keywords: "git refresh repository contributions", action: "gitRefresh", arg: "" },
        { id: "act-widgetsPreset-minimal", name: "Widgets: Minimal Layout", sub: "Clock orb on the focused monitor", keywords: "widgets desktop preset minimal clean", action: "widgetPreset", arg: "minimal" },
        { id: "act-widgetsPreset-creator", name: "Widgets: Creator Layout", sub: "Clock, Media & Notes stack on desktop", keywords: "widgets desktop preset creator notes media", action: "widgetPreset", arg: "creator" },
        { id: "act-widgetsPreset-cockpit", name: "Widgets: Cockpit Layout", sub: "Clock, Vitals, Herdr & Media on desktop", keywords: "widgets desktop preset cockpit full hud", action: "widgetPreset", arg: "cockpit" },
        { id: "act-widgetsClear", name: "Widgets: Clear Monitor", sub: "Remove all widgets on the focused monitor", keywords: "widgets desktop clear remove all", action: "widgetsClear", arg: "" },
        { id: "act-bentoStyle-monolith", name: "Control Center: Monolith", sub: "Change the Control Center layout", keywords: "bento control center monolith style", action: "bentoStyle", arg: "monolith" },
        { id: "act-bentoStyle-grid", name: "Control Center: Classic Grid", sub: "Change the Control Center layout", keywords: "bento control center grid cards style", action: "bentoStyle", arg: "grid" },
        { id: "act-music", name: "Full-Screen Music Player", sub: "The song as a picture, with lyrics, queue and equaliser", keywords: "music player audio inkform equaliser equalizer lyrics queue", action: "music", arg: "" },
        { id: "act-wallStudio", name: "Open Wallpaper Studio", sub: "View images full screen, upscale and set wallpapers", keywords: "wallpaper studio upscale gallery image viewer photos pictures", action: "wallStudio", arg: "" },
        { id: "act-lock", name: "Lock Screen", sub: "Lock this session", keywords: "lock screen lockscreen arrival", action: "lock", arg: "" },
        { id: "act-drives", name: "USB & Removable Drives", sub: "Mount, open or safely eject removable disks", keywords: "usb drives mount eject disk storage", action: "drives", arg: "" },
        { id: "act-kblayout", name: "Cycle Keyboard Layout", sub: "Switch active keyboard layout", keywords: "keyboard layout keymap xkb language", action: "kbLayout", arg: "" },
        { id: "act-tasks", name: "Open Task Manager", sub: "Inspect processes, CPU/RAM usage and end or kill apps", keywords: "task manager processes kill cpu ram htop btop", action: "tasks", arg: "" },
        { id: "act-displays", name: "Display & Monitor Switcher", sub: "Extend, mirror, external only, resolution & refresh rate", keywords: "displays monitors screens extend mirror hz scale", action: "displays", arg: "" },
        { id: "act-colorpick", name: "Color Picker (Eyedropper)", sub: "Sample screen pixel to HEX, RGB, HSL & OKLCH", keywords: "color picker eyedropper hex oklch rgb hyprpicker", action: "colorpick", arg: "" },
        { id: "act-appdock", name: "Toggle Floating App Dock", sub: "Show or hide bottom pinned & running app dock", keywords: "app dock launcher bottom panel", action: "appDock", arg: "" },
        { id: "act-clock-orb", name: "Clock: Arrival Orb", sub: "Desktop clock with Matugen wallpaper C-ring", keywords: "clock widget style orb arrival matugen", action: "clockStyle", arg: "orb" },
        { id: "act-clock-editorial", name: "Clock: Editorial Poster", sub: "Oversized stacked typography over wallpaper", keywords: "clock widget style editorial poster big typography", action: "clockStyle", arg: "editorial" },
        { id: "act-clock-analog", name: "Clock: Orbital Analog", sub: "Precision GPU orbital chrono dial", keywords: "clock widget style analog dial chrono", action: "clockStyle", arg: "analog" },
        { id: "act-clock-split", name: "Clock: Split-Flap", sub: "Mechanical twin flip cards with day bar", keywords: "clock widget style split flap retro", action: "clockStyle", arg: "split" },
        { id: "act-clock-dotmatrix", name: "Clock: Dot-Matrix LED", sub: "Glowing 5x7 dot-matrix clock with day progress", keywords: "clock widget style dot matrix led relay", action: "clockStyle", arg: "dotmatrix" },
        { id: "act-clock-vertical", name: "Clock: Vertical Pillar", sub: "Tall side-edge editorial time pillar", keywords: "clock widget style vertical pillar edge", action: "clockStyle", arg: "vertical" },
        { id: "act-clock-liquid", name: "Clock: Liquid Numerals", sub: "Outlined digits filled to the day's progress", keywords: "clock widget style liquid numerals fill day", action: "clockStyle", arg: "liquid" },
        { id: "act-widgetAdd-visualizer", name: "Widget: Add Audio Visualiser", sub: "Add Matugen audio visualiser to focused monitor", keywords: "widget desktop add audio visualiser spectrum visualizer", action: "widgetAdd", arg: "visualizer" },
        { id: "act-visuals", name: "Open Visualiser Screen", sub: "Visuals that move with your music, over the whole screen", keywords: "visualiser visualizer music full screen milkdrop projectm winamp visuals", action: "visuals", arg: "" },
        { id: "act-vis-radial", name: "Visualiser: Orbital Halo", sub: "Circular Matugen-reactive orbital audio ring", keywords: "visualiser visualizer widget style radial halo orb", action: "visStyle", arg: "radial" },
        { id: "act-vis-horizon", name: "Visualiser: Mirrored Skyline", sub: "Wide mirrored audio reflection over glass", keywords: "visualiser visualizer widget style horizon skyline mirror", action: "visStyle", arg: "horizon" },
        { id: "act-vis-strands", name: "Visualiser: Silk Strands", sub: "Flowing Matugen silk spectrum strands", keywords: "visualiser visualizer widget style strands silk", action: "visStyle", arg: "strands" },
        { id: "act-vis-bars", name: "Visualiser: Spectrum Bars", sub: "Crisp segmented audio spectrum bars", keywords: "visualiser visualizer widget style bars eq", action: "visStyle", arg: "bars" },
        { id: "act-vis-scope", name: "Visualiser: Oscilloscope", sub: "Live waveform oscilloscope line in Matugen ink", keywords: "visualiser visualizer widget style scope waveform", action: "visStyle", arg: "scope" },
        { id: "act-vis-liquid", name: "Visualiser: Liquid Waveform", sub: "One smooth pooled spectrum surface", keywords: "visualiser visualizer widget style liquid waveform pool", action: "visStyle", arg: "liquid" },
        { id: "act-vis-helix", name: "Visualiser: Ink Helix", sub: "A DNA helix drawn in ink that moves with the music", keywords: "visualiser visualizer widget style helix dna ink inkform inkhelix", action: "visStyle", arg: "helix" },
        { id: "act-wvis-original", name: "Widgets Visual: Original", sub: "Every widget on this display back to its original look", keywords: "widget visual original reset look desktop", action: "widgetVisual", arg: "original" },
        { id: "act-wvis-stencil", name: "Widgets Visual: Stencil", sub: "Bold cut numerals and split ticks on this display", keywords: "widget visual stencil desktop look", action: "widgetVisual", arg: "stencil" },
        { id: "act-wvis-halftone", name: "Widgets Visual: Halftone", sub: "Dot-built numerals; dot size encodes values", keywords: "widget visual halftone dots desktop look", action: "widgetVisual", arg: "halftone" },
        { id: "act-wvis-technical", name: "Widgets Visual: Technical", sub: "Tabular labels, registration ticks, measured lines", keywords: "widget visual technical blueprint desktop look", action: "widgetVisual", arg: "technical" },
        { id: "act-wvis-wireframe", name: "Widgets Visual: Wireframe", sub: "Outline glyphs and open markers", keywords: "widget visual wireframe outline desktop look", action: "widgetVisual", arg: "wireframe" },
        { id: "act-wvis-inkform", name: "Widgets Visual: Inkform", sub: "Tapered ink underlines and contours", keywords: "widget visual inkform ink desktop look", action: "widgetVisual", arg: "inkform" },
        { id: "act-wvis-holographic", name: "Widgets Visual: Holographic", sub: "Offset spectral edges on a solid core", keywords: "widget visual holographic spectral desktop look", action: "widgetVisual", arg: "holographic" },
        { id: "act-wvis-editorial", name: "Widgets Visual: Editorial", sub: "Prominent light values, compact captions", keywords: "widget visual editorial magazine desktop look", action: "widgetVisual", arg: "editorial" },
        { id: "act-wvis-liquid-chrome", name: "Widgets Visual: Liquid Chrome", sub: "Reflective bands inside large glyphs", keywords: "widget visual liquid chrome metal desktop look", action: "widgetVisual", arg: "liquid-chrome" },
        { id: "act-wvis-brutalist", name: "Widgets Visual: Brutalist", sub: "Heavy type, chunky blocks", keywords: "widget visual brutalist heavy desktop look", action: "widgetVisual", arg: "brutalist" },
        { id: "act-wvis-particle", name: "Widgets Visual: Particle", sub: "Point clusters around key values", keywords: "widget visual particle points desktop look", action: "widgetVisual", arg: "particle" },
        { id: "act-keybinds", name: "Keyboard Shortcuts", sub: "Every shortcut, in the Command Deck", keywords: "keybinds shortcuts cheat sheet hotkeys keys help", action: "keybinds", arg: "" },
        { id: "act-safeReset", name: "Safe-Mode Bar Reset", sub: "Restore visible top bar & normal context if hidden", keywords: "safe mode reset rescue restore bar recovery", action: "safeReset", arg: "" },
        { id: "act-widgetAdd-weather", name: "Widget: Add Weather Card", sub: "Add Matugen forecast card to focused monitor", keywords: "widget desktop add weather forecast temp", action: "widgetAdd", arg: "weather" }
    ]
}

function parseTimerAction(term) {
    var match = /^(?:focus|timer)\s+(\d{1,3})\s*(?:m|min|mins|minutes)?(?:\s+(.+))?$/i.exec(String(term || "").trim())
    if (!match) return null
    var mins = parseInt(match[1], 10)
    if (mins < 1 || mins > 240) return null
    var label = (match[2] || "").trim()
    return {
        smart: true, palette: "action", kind: "TIMER",
        name: "Start Timer: " + mins + "m" + (label ? " · " + label : ""),
        sub: "COUNTDOWN IN DYNAMIC ACTIVITY ISLAND", action: "timer",
        arg: label ? mins + ":" + label : String(mins), score: 1200
    }
}

function rankActions(term) {
    var q = String(term || "").trim().toLowerCase()
    var timer = parseTimerAction(term)
    var list = shellActions(), out = timer ? [timer] : []
    for (var i = 0; i < list.length; i++) {
        var a = list[i]
        var sc = q ? Math.max(fuzzyScore(q, a.name), fuzzyScore(q, a.keywords) * 0.85, fuzzyScore(q, a.sub) * 0.7) : (100 - i)
        if (sc >= 0) out.push({ smart: true, palette: "action", kind: "CMD", name: a.name, sub: a.sub, action: a.action, arg: a.arg, score: sc })
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out
}

function rankSettings(term, entries) {
    var q = String(term || "").trim().toLowerCase()
    var list = Array.isArray(entries) ? entries : []
    var out = [], seen = {}
    for (var i = 0; i < list.length; i++) {
        var e = list[i]
        if (!e || !e.label) continue
        var k = String(e.tab || "") + "|" + String(e.card || "") + "|" + e.label
        if (seen[k]) continue
        var sc = q ? Math.max(fuzzyScore(q, e.label), fuzzyScore(q, e.card || "") * 0.8, fuzzyScore(q, e.keywords || "") * 0.7) : 10
        if (sc >= 0) {
            seen[k] = true
            out.push({ smart: true, palette: "setting", kind: "SET", name: e.label, sub: String(e.tab || "").toUpperCase() + (e.card ? " · " + e.card : ""), payload: e, score: sc })
        }
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out
}

function rankNotes(term, items) {
    var q = String(term || "").trim().toLowerCase()
    var list = Array.isArray(items) ? items : [], out = []
    for (var i = 0; i < list.length; i++) {
        var n = list[i]
        if (!n || !n.text) continue
        var sc = q ? Math.max(fuzzyScore(q, n.text), fuzzyScore(q, n.body || "") * 0.75) : (500 - i)
        if (sc >= 0) {
            out.push({
                smart: true, palette: "note", kind: n.kind === "todo" ? "TODO" : "NOTE",
                name: n.text,
                sub: String(n.kind || "scratch").toUpperCase() + (n.day ? " · " + n.day : "") + (n.done ? " · DONE" : ""),
                payload: n, score: sc
            })
        }
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out
}

function rankWindows(term, clients) {
    var q = String(term || "").trim().toLowerCase()
    var list = Array.isArray(clients) ? clients : [], out = []
    for (var i = 0; i < list.length; i++) {
        var c = list[i]
        if (!c || c.mapped === false || c.hidden) continue
        var title = String(c.title || c.class || "")
        if (!title) continue
        var ws = c.workspace && c.workspace.id !== undefined ? c.workspace.id : "?"
        var sc = q ? Math.max(fuzzyScore(q, title), fuzzyScore(q, c.class || "") * 0.85) : (200 - i)
        if (sc >= 0) {
            out.push({
                smart: true, palette: "window", kind: "WIN",
                name: title,
                sub: "WS " + ws + (c.class ? " · " + c.class : ""),
                payload: c, score: sc
            })
        }
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out
}

function rankAgents(term, agentsMap) {
    var q = String(term || "").trim().toLowerCase()
    var list = agentsMap && typeof agentsMap === "object" ? Object.keys(agentsMap).map(function (k) { return agentsMap[k] }) : []
    var out = []
    for (var i = 0; i < list.length; i++) {
        var a = list[i]
        if (!a) continue
        var label = (a.spaceName || a.address || "agent") + " · " + (a.appName || a.app || "agent")
        var sc = q ? Math.max(fuzzyScore(q, label), fuzzyScore(q, a.title || "") * 0.85) : (a.state === "needs" ? 900 : 300 - i)
        if (sc >= 0) {
            out.push({
                smart: true, palette: "agent", kind: "AGENT",
                name: label,
                sub: String(a.state || "idle").toUpperCase() + (a.title ? " · " + a.title : ""),
                payload: a, score: sc
            })
        }
    }
    out.sort(function (a, b) { return b.score - a.score })
    return out
}

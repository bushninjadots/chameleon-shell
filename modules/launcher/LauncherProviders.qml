pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.modules.visuals
import qs.components
import "./CommandPalette.js" as CP
import "./CalcLogic.js" as Calc
import "./EmojiData.js" as Emoji
import "../customizer/SettingsIndex.js" as SettingsIndex

// LauncherProviders — aggregates Command Palette providers (actions, settings, notes, windows, agents, timeline)
// for Launcher.qml without growing Launcher.qml past its 350-line ceiling.
Scope {
    id: root
    required property var launcher

    readonly property var prefix: launcher.clipMode ? null : CP.parsePrefix(launcher.query)
    property bool _winHeld: false
    readonly property bool wantWindows: Ui.launcherOpen && root.prefix !== null && root.prefix.mode === "windows"
    onWantWindowsChanged: {
        if (wantWindows === _winHeld) return
        _winHeld = wantWindows
        Hypr.windowUsers = Math.max(0, Hypr.windowUsers + (wantWindows ? 1 : -1))
    }
    Component.onDestruction: if (_winHeld) Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)
    UsersDemand { service: HerdrService; active: Ui.launcherOpen && root.prefix !== null && root.prefix.mode === "agents" }

    function rows(rawQuery) {
        if (launcher.clipMode) return null
        const p = CP.parsePrefix(rawQuery)
        if (!p) return null
        if (p.mode === "calc") {
            if (!p.term) return [{ smart: true, palette: "calc", kind: "CALC", name: qsTr("Type math or unit conversion…"),
                                   sub: qsTr("E.G. = (1920*0.65)  ·  48PX To rem  ·  25C To f"), value: "" }]
            const res = Calc.evaluate(p.term)
            if (res && res.ok) return [{ smart: true, palette: "calc", kind: "CALC", name: res.formatted, sub: res.detail + " · ENTER TO COPY",
                                         value: res.formatted, payload: { copy: res.formatted } }]
            return [{ smart: true, kind: "INFO", name: qsTr("Expression incomplete or invalid"), sub: p.term, value: "" }]
        }
        if (p.mode === "emoji") {
            // curated + Nerd Font glyphs first, then the full emojis.json index the launcher already loaded
            const list = Emoji.rankEmoji(p.term, launcher.emojis || [])
            return list.length ? list : [{ smart: true, kind: "INFO", name: qsTr("No emoji matched"), sub: p.term, value: "" }]
        }
        if (p.mode === "actions") {
            const merged = CP.rankActions(p.term).concat(CP.rankSettings(p.term, SettingsIndex.entries))
            merged.sort((a, b) => b.score - a.score)
            return merged.length ? merged.slice(0, 20)
                : [{ smart: true, kind: "INFO", name: qsTr("No matching commands or settings"), sub: p.term, value: "" }]
        }
        if (p.mode === "noteAdd") {
            return [{
                smart: true, palette: "noteAdd", kind: "NOTE",
                name: p.term ? qsTr("Save note: %1").arg(p.term) : qsTr("Type note or [] to-do…"),
                sub: qsTr("Enter saves to inkform notes"), value: p.term
            }]
        }
        if (p.mode === "notes") {
            const list = CP.rankNotes(p.term, NotesService.items).slice(0, 20)
            return list.length ? list : [{ smart: true, kind: "INFO", name: qsTr("No notes matched"), sub: p.term, value: "" }]
        }
        if (p.mode === "windows") {
            const list = CP.rankWindows(p.term, Hypr.clients || []).slice(0, 20)
            return list.length ? list : [{ smart: true, kind: "INFO", name: qsTr("No open windows matched"), sub: p.term, value: "" }]
        }
        if (p.mode === "agents") {
            const list = CP.rankAgents(p.term, HerdrService.agents || {}).slice(0, 20)
            return list.length ? list : [{ smart: true, kind: "INFO", name: qsTr("No active Herdr agents"), sub: p.term, value: "" }]
        }
        if (p.mode === "timeline") {
            return [{
                smart: true, palette: "timeline", kind: "TIME",
                name: p.term ? qsTr("Search timeline: %1").arg(p.term) : qsTr("Open the activity history"),
                sub: qsTr("Notifications · Clipboard · Screenshots · Notes · Herdr"), value: p.term
            }]
        }
        return null
    }

    function ambientRows(q) {
        if (!q || q.length < 2) return []
        const acts = CP.rankActions(q).filter(r => r.score >= 550)
        const notes = CP.rankNotes(q, NotesService.items).filter(r => r.score >= 550)
        return acts.concat(notes).slice(0, 3)
    }

    function execute(item) {
        if (!item || !item.palette) return
        if (item.palette === "calc" || item.palette === "emoji") {
            const txt = item.palette === "emoji" ? String(item.payload?.glyph || "") : String(item.payload?.copy || "")
            if (!txt) return
            Ui.launcherOpen = false
            Quickshell.execDetached(["wl-copy", "--", txt])
            InputWatchService.osdRequested("COPY", 1, true, txt)
            return
        }
        if (item.palette === "noteAdd") {
            if (!item.value) return
            const r = NotesService.capture(item.value, "line")
            if (r && r.ok) Ui.launcherOpen = false
            else InputWatchService.osdRequested("NOTE", 0, false, qsTr("Not saved"))
            return
        }
        Ui.launcherOpen = false
        if (item.palette === "setting" && item.payload) {
            Ui.settingsTab = SettingsIndex.tabName(item.payload.tab).toLowerCase()
            Ui.settingsQuery = item.payload.label
            Ui.settingsOpen = true
            return
        }
        if (item.palette === "note" && item.payload) {
            Ui.noteOpenId = item.payload.id
            Ui.notesOpen = true
            return
        }
        if (item.palette === "window" && item.payload && item.payload.address) {
            const addr = "address:" + item.payload.address
            if (Hypr.lua) Hyprland.dispatch("hl.dsp.focus({ window = " + JSON.stringify(addr) + " })")
            else Hyprland.dispatch("focuswindow " + addr)
            return
        }
        if (item.palette === "agent" && item.payload && item.payload.address) {
            HerdrService.jumpToAgent(item.payload.address, true)
            return
        }
        if (item.palette === "timeline") {
            Ui.timelineQuery = item.value || ""
            Ui.timelineOpen = true
            return
        }
        if (item.palette === "action") {
            const act = item.action, arg = item.arg
            if (act === "context") ShellState.set("layout", "contextProfile", arg)
            else if (act === "backdrop") ShellState.set("layout", "inkBackdrop", arg)
            else if (act === "inkLevel") ShellState.set("layout", "inkLevel", arg)
            else if (act === "pointerInk") ShellState.set("layout", "pointerInk", arg)
            else if (act === "inkGlyph") ShellState.set("layout", "inkGlyph", arg)
            else if (act === "timer") {
                const parts = String(arg || "").split(":")
                const mins = parseInt(parts[0], 10)
                const label = parts.slice(1).join(":").trim() || ("Focus " + mins + "m")
                if (mins >= 1 && mins <= 240) TimeService.addTimer(mins, label)
            } else if (act === "widgetsEdit") WidgetLayoutService.editMode = !WidgetLayoutService.editMode
            else if (act === "gitRefresh") GitActivityService.refresh(true)
            else if (act === "widgetAdd" || act === "widgetPreset" || act === "widgetsClear") {
                const m = Hyprland.focusedMonitor || Quickshell.screens[0]
                if (!m) return
                const bounds = { x: 24, y: 56, w: (m.width || 1920) - 48, h: (m.height || 1080) - 80 }
                if (act === "widgetsClear") WidgetLayoutService.clear(m.name)
                else if (act === "widgetPreset") WidgetLayoutService.applyPreset(m.name, arg || "minimal", bounds)
                else WidgetLayoutService.add(m.name, arg || "clock", bounds)
            } else if (act === "bentoStyle") ControlCenterService.setStyle(arg)
            else if (act === "music") Ui.musicOpen = true
            else if (act === "visuals") VisualsState.toggle(Hyprland.focusedMonitor?.name || "")
            else if (act === "wallStudio") Ui.wallStudioOpen = true
            else if (act === "lock") Quickshell.execDetached([Quickshell.shellDir + "/tools/lock.sh", "--pour"])
            else if (act === "dnd") NotificationService.setDnd(!NotificationService.dnd)
            else if (act === "timeline") { Ui.timelineQuery = ""; Ui.timelineOpen = true }
            else if (act === "notesSide") Ui.toggleNotesSide()
            else if (act === "notes") Ui.notesOpen = true
            else if (act === "settings") Ui.settingsOpen = true
            else if (act === "editBar") Ui.editMode = !Ui.editMode
            else if (act === "record") CaptureService.recordToggle("screen")
            else if (act === "wallpaper") Ui.wallpaperOpen = true
            else if (act === "setups") Ui.setupsOpen = true
            else if (act === "skins") Ui.skinsOpen = true
            else if (act === "herdr") HerdrService.toggleRequested(HerdrService.ipcOwner)
            else if (act === "deck") Ui.openDeck("TOOLS", "")
            else if (act === "power") Ui.powerOpen = true
            else if (act === "drives") Ui.drivesOpen = true
            else if (act === "kbLayout") InputWatchService.cycleLayout()
            else if (act === "stash") StashService.toggle(null, Hyprland.focusedMonitor?.name || "")
            else if (act === "lens") LensService.openLens()
            else if (act === "songid") { Ui.launcherMode = "apps"; Ui.launcherOpen = true; CaptureService.songId() }
            else if (act === "control") Ui.controlCentreAsked()
            else if (act === "privacy") Ui.privacyOpen = true
            else if (act === "notifs") Ui.notificationsOpen = true
            else if (act === "overview") Ui.workspaceOverviewOpen = true
            else if (act === "tasks") Ui.tasksOpen = true
            else if (act === "displays") Ui.displaysOpen = true
            else if (act === "colorpick") ColorPickService.pick()
            else if (act === "appDock") ShellState.set("layout", "appDock.enabled", !((ShellState.layout.appDock || {}).enabled === true))
            else if (act === "clockStyle") WidgetLayoutService.setFocusedClockStyle(arg || "orb")
            else if (act === "visStyle") WidgetLayoutService.setFocusedVisStyle(arg || "horizon")
            else if (act === "widgetVisual") WidgetLayoutService.applyVisualToOutput(WidgetLayoutService.focusedOutput, "visual", arg || "original")
            else if (act === "keybinds") Ui.openDeck("KEYS", "")
            else if (act === "safeReset") Ui.safeBarReset()
        }
    }
}

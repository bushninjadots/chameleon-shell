pragma Singleton
import QtQuick
import Quickshell
import "../modules/customizer/SettingsIndex.js" as SettingsIndex

// Ui — transient, non-persisted UI state shared across windows.
Singleton {
    id: ui
    property bool settingsOpen: false
    property real settingsX: -1          // SYS.CFG window position; -1 = home (top-left inset)
    property real settingsY: -1
    property real settingsW: -1          // SYS.CFG size; -1 = auto
    property real settingsH: -1
    property string settingsQuery: ""   // Ctrl+K search query (transient)
    property int settingsIndex: 0
    property int settingsRegistryRev: 0
    property string settingsSearchError: ""
    readonly property var settingsSearchResults: { void(settingsRegistryRev); return SettingsIndex.search(settingsQuery) }
    function registerSettingsEntry(entry) { if (SettingsIndex.add(entry)) settingsRegistryRev++ }
    function unregisterSettingsEntry(item) { if (SettingsIndex.remove(item)) settingsRegistryRev++ }
    function registerSettingsControl(item, kind, label) {
        if (!item || !label) return
        let p = item.parent, cardItem = null, tab = ""
        while (p && (!cardItem || !tab)) {
            if (!cardItem && p.settingsCard !== undefined) cardItem = p
            if (!tab && p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        if (cardItem && tab) registerSettingsEntry({tab: tab, section: SettingsIndex.sectionOf(item), card: cardItem.title || cardItem.settingsCard, label: label, kind: kind, keywords: (cardItem.title || "") + " " + label, item: item, cardItem: cardItem})
    }
    property string settingsJumpCard: ""     // a card title to open once its page shows (old deep links, SettingsNav)
    function settingsCardEntry(title) { return SettingsIndex.cardEntry(title) }
    property bool settingsAdvanced: false   // reveal raw Hyprland / niche geometry
    property bool settingsTipsSeen: false   // first-run tips dismissed
    property string settingsFocusModule: ""     // a module key the BAR tab opens expanded (right-click on pinned apps)
    property string settingsTab: "home"         // a tab id or "tab/section" (modules/customizer/SettingsNav.js; old names and bare section names map too)
    property bool editMode: false
    property int notchTickerNotifUsers: 0
    property int topTickerNotif: 0      // notches at the top that tell it: one at the bottom then does not say the same again (NotchTicker)
    property int topTickerMusic: 0
    readonly property bool notchOwnsNotifications: notchTickerNotifUsers > 0
    // the one open island popup (modules/island): "<output>/<barId>/<moduleKey>", "" = none
    property string islandPopup: ""
    // bar surfaces opening or closing right now (components/SpringTravel): work that can wait is done once this is 0
    property int moving: 0
    // bar keyboard mode (chameleon-4ss): the bar that holds the keyboard, "" = none: the output name for the top bar,
    // "<output>/bottom|left|right" otherwise (modules/bar/BarKeys.js; F6 / Shift+F6 rotate, chameleon-89x).
    // Entered by `chameleon barKeys` (IPC / keybind); Escape, a click elsewhere or opening a popup leaves it.
    property string barKeys: ""
    // chameleon-3un: focus return. A popup opened from the bar keyboard and closed with Escape hands the keyboard back
    // to the bar, focused on the module that opened it (after the popup's own focus grab is gone).
    property var keyReturnItem: null
    property string keyReturnTarget: ""
    // safe-mode bar rescue (IPC safeReset + the launcher's "Safe-Mode Bar Reset"): a visible islands top bar, context off
    function safeBarReset() {
        ShellState.set("layout", "bars.top.enabled", true)
        ShellState.set("layout", "bars.top.mode", "normal")
        ShellState.set("layout", "bars.top.shape", "islands")
        ShellState.set("layout", "contextProfile", "off")
        WidgetLayoutService.editMode = false
        InputWatchService.osdRequested("SAFE", 1, true, "Put back")
    }
    function returnKeys(bar, item) {
        if (!bar || !item) return
        keyReturnItem = item
        keyReturnTarget = bar.keyTarget !== undefined ? bar.keyTarget : (bar.outputName || "") + (bar.isBottom ? "/bottom" : "")   // rails too (89x)
        keyReturnTimer.restart()
    }
    property Timer keyReturnTimer: Timer { interval: 120; onTriggered: if (!editMode && !launcherOpen && !deckOpen && !wallpaperOpen && !wallStudioOpen) barKeys = keyReturnTarget }
    // edit-mode selection: { key, section, moduleKey, barId, x, w, screen } (x/w in bar-window coords)
    property var selected: null
    property bool addOpen: false
    property bool prismEditOpen: false   // edit mode: the prism panel (modules/editor/PrismEditPanel.qml)
    property string prismEditSide: "center"   // "left" | "center" | "right": which island ◈ opens in PrismCard
    property var prismItem: null         // the centre prism island (PrismStrip), for Cham's climb (pet/PetPerchHost.qml)
    signal controlCentreAsked()          // from the launcher; modules/overview/OverviewIpc.qml opens it on the focused bar
    signal petClimbAsked(string where)   // IPC petClimb / petBar: Cham goes up now ("prism" | "bar"; pet/PetPerchHost.qml)
    signal petCamoAsked()                // IPC petCamo: Cham tries (and fails) to camouflage now (pet/PetCamoFail.qml)
    property var barIslands: []          // the top bars' SectionStrips, so Cham can find a free gap to live in
    function registerIsland(item, on) {
        const l = barIslands.filter(x => x && x !== item)
        if (on) l.push(item)
        barIslands = l
    }
    property int prismRolls: 0           // counts the centre prism's rolls (Cham swings when it rolls under him)
    // perimeter drag & direct-manipulation notch state (transient, edit-mode only)
    property var drag: null             // { key, fromBar, fromSection, screen, x, y, w, h }
    property var selectedNotch: null    // { barId, index, screen }
    property string selectedReach: "one"   // what the open inspector changes: one | bar | every (BarModuleSlot outlines them)
    property var selectedCorner: null   // { cornerId, screen, x, y, w, h }
    property var notchDrag: null        // { barId, index, pos, width, depth, slope, radius, curve, targetEdge }
    property var barRects: ({})         // "<output>:<barId>" → { x, y, w, h, edge, barH, notches }
    property var cornerSizes: ({})      // "<output>:<cornerId>" → { w, h }
    signal dragFinished(var dragInfo)
    function startDrag(info) { selected = null; selectedNotch = null; selectedCorner = null; drag = info }
    function updateDrag(sx, sy) { if (drag) drag = Object.assign({}, drag, { x: sx, y: sy }) }
    function finishDrag() { const d = drag; drag = null; if (d) dragFinished(d) }
    function clearDrag() { drag = null }
    function reportBarRect(key, rect) {
        if (!key) return
        if (!rect) {
            if (!barRects[key]) return
            const next = Object.assign({}, barRects); delete next[key]; barRects = next
            return
        }
        if (JSON.stringify(barRects[key]) === JSON.stringify(rect)) return
        const next = Object.assign({}, barRects); next[key] = rect; barRects = next
    }
    function reportCornerSize(key, w, h) {
        if (!key) return
        if (!(w > 0 && h > 0)) {
            if (!cornerSizes[key]) return
            const next = Object.assign({}, cornerSizes); delete next[key]; cornerSizes = next
            return
        }
        const cur = cornerSizes[key]
        if (cur && Math.abs(cur.w - w) < 0.5 && Math.abs(cur.h - h) < 0.5) return
        const next = Object.assign({}, cornerSizes); next[key] = { w: w, h: h }; cornerSizes = next
    }
    property bool wallpaperOpen: false
    property bool wallStudioOpen: false
    property string wallStudioPage: ""      // the page open beside the preview: upscale, batch, compose, folder, download, figure
    // Command Deck (modules/deck): open flag, active tab (KEYS | TOOLS | COMMANDS) and a query to start with
    property bool deckOpen: false
    property string deckTab: "TOOLS"
    property string deckQuery: ""
    // the desk pet's floor (modules/DeskPet.qml, 120px): bottom-right neighbours lift only while he is near that corner
    property bool petNearCorner: true                // DeskPet writes it when he settles (not per frame)
    property bool frameMusicPreview: false           // the swell's preview beat (FrameMusicSection); never persisted
    property bool petPreview: false                  // transient preview (tools/smoke.sh); never persisted
    readonly property real petZoneLift: (ShellState.hud.pet || {}).enabled === true && petNearCorner ? 128 : 0
    // right-hand floating panels share one gap: below the bar's reserved strip and from the screen edge
    readonly property int panelGap: 6
    // where a panel under the top bar starts. Its layer begins below the room the bar keeps for itself; a bar in the screen frame
    // (or one windows may cover) keeps none, so the panel steps over it.
    readonly property real panelTop: panelGap + (ShellState.barInFrame("top") || ShellState.bar("top").exclusiveZone === false ? ShellState.topBarReservedHeight : 0)
    readonly property int panelInset: 14
    // open panels by name and screen: { screen, x1, x2 } (components/CornerClaim.qml); the toasts keep clear of them
    property var cornerPanels: ({})
    function claimCorner(key, span) {
        const next = Object.assign({}, cornerPanels)
        if (span) next[key] = span; else delete next[key]
        cornerPanels = next
    }
    function petLift(scr) { return scr && scr === Quickshell.screens[0] ? petZoneLift : 0 }   // the pet lives on screens[0] only
    function openDeck(tab, query) {
        if (deckOpen && deckTab === tab && !query) { deckOpen = false; return }
        deckTab = tab || "TOOLS"; deckQuery = query || ""; deckOpen = true
    }
    property bool notificationsOpen: false
    property var notificationsFrom: null      // the bell that opened the list: { side, at, clear } (NotificationsModule), or null: the top right corner
    property bool timelineOpen: false
    property string timelineQuery: ""
    property string noteDay: ""          // Bento notes: "yyyy-MM-dd" writes to that day (TimeService), "" = scratchpad; Calendar card day clicks set it
    property bool launcherOpen: false
    property bool workspaceOverviewOpen: false
    property string darkRoom: ""               // the output the dark room is open on (WorkspaceOverview), inside the screen frame
    property real notificationsGrabClosedAt: 0      // NotifHistory focus-grab close time: the bell's second click closes, not reopens
    property bool musicOpen: false               // Inkform Music full-screen player (modules/MusicSurface)
    property string launcherMode: "apps"        // apps | clip
    property bool launcherLensPending: false    // reopen the launcher with Lens results when the read finishes
    property bool powerOpen: false
    property bool privacyOpen: false
    property bool setupsOpen: false
    property bool skinsOpen: false               // the skins (modules/skins): saved looks of the whole desktop
    property bool drivesOpen: false
    property bool tasksOpen: false
    property bool displaysOpen: false
    property bool colorPickerOpen: false
    property var pinnedSnips: []
    function pinSnip(path, at) {     // at: { screen, rect, from }: flows from `from` to `rect` on that screen
        const clean = String(path || "").trim()
        if (!clean) return
        const next = (pinnedSnips || []).filter(s => s && s.path !== clean)
        next.push({ id: "snip-" + Date.now() + "-" + Math.floor(Math.random() * 1000), path: clean, at: at || null })
        pinnedSnips = next.length > 4 ? next.slice(next.length - 4) : next
    }
    function unpinSnip(id) { pinnedSnips = (pinnedSnips || []).filter(s => s && s.id !== id) }
    function clearSnips() { pinnedSnips = [] }
    // the notes: one page (modules/notes/NotesPage) that opens beside the focused window (notesSideOpen, Super+T) or wide in the
    // middle (notesOpen), and turns from one into the other; and the quick note, one slim line (noteCaptureOpen, Super+Shift+T)
    property bool notesOpen: false
    property bool noteCaptureOpen: false
    property bool noteCaptureAlive: false    // the quick note is mapped (open, or its ink still on its way)
    property bool noteCaptureWarm: false     // NotesHost's idle timer ran: the capture window is built (unmapped) and kept for the first open
    property int noteCaptureBuilds: 0        // how many capture windows were built this session (a check: opening must not build another)
    property var noteCaptureAnchor: null     // the NotesModule that opened the capture (its screen and second-click toggle); null = the focused screen
    property string noteDraft: ""            // the text of the page's line when it closed without Enter, or handed over by the quick note
    property string noteCaptureDraft: ""     // quick capture's unsaved text when it closed without Enter; the next open restores it
    property real noteCaptureGrabClosedAt: 0  // NotesCapture focus-grab close time: the module's second click closes, not reopens
    property bool notesSideOpen: false
    property bool notesAlive: false          // the page's window exists (open, or its last ink still moving): NotesHost keeps it
    property string noteOpenId: ""           // the page opens this item, then clears it
    property var noteSideEditorDraft: null   // the open note's { id, title, body } when the store refused its save at a close; the next open restores it (its note gone: the text goes to the line)
    property real notesSideGrabClosedAt: 0   // NotesWindow focus-grab close time: the module's right click closes, not reopens
    function toggleNotesSide() {
        if (!notesSideOpen && Date.now() - notesSideGrabClosedAt < 400) return
        notesSideOpen = !notesSideOpen
    }
    property var noteModules: []             // live NotesModules, so `chameleon noteCapture` finds the focused screen's
    function registerNoteModule(item, on) {
        noteModules = noteModules.filter(x => x && x !== item).concat(on ? [item] : [])
        if (!on && noteCaptureAnchor === item) { noteCaptureOpen = false; noteCaptureAnchor = null }
    }
    // module: the clicked NotesModule; null = the one on screenName (IPC), else the top-right fallback. Same anchor = close.
    function toggleNoteCapture(module, screenName) {
        // a click on the module while the capture is open first clears its focus grab (closing it): that click must not reopen it
        if (module && !noteCaptureOpen && noteCaptureAnchor === module && Date.now() - noteCaptureGrabClosedAt < 400) return
        const target = module || noteModules.find(m => m && m.effectiveVisible && m.bar && m.bar.screen
                                                       && m.bar.screen.name === screenName) || null
        const closing = noteCaptureOpen && noteCaptureAnchor === target
        noteCaptureAnchor = target
        noteCaptureOpen = !closing
    }

    // Live preview flags (transient, never persisted)
    property bool previewBarReveal: false
    property string previewRevealBarId: ""
    property string previewExpanderKey: ""
    property bool previewNotch: false
    property string previewNotchBarId: ""
    // Live TAB islands per screen/bar ("<output>:<barId>" → [{ x0, x1, depth, shape }]), reported by DynamicBar,
    // drawn by that screen's ScreenBezelLayer as extrusions of its cutout. Runtime only, never persisted.
    property var frameTabs: ({})
    property var _tabParts: ({})            // "<output>:<barId>" → { partId: bay }
    function setFrameTab(barKey, partId, bay) {
        const parts = Object.assign({}, _tabParts[barKey] || {})
        if (bay) parts[partId] = bay; else delete parts[partId]
        _tabParts = Object.assign({}, _tabParts, { [barKey]: parts })
        const list = Object.keys(parts).map(k => parts[k])
        if (JSON.stringify(list) === JSON.stringify(frameTabs[barKey] || [])) return
        const next = Object.assign({}, frameTabs)
        if (list.length) next[barKey] = list; else delete next[barKey]
        frameTabs = next
    }

    // "<output>:<barId>" → the steps of a bar that is part of the screen frame, drawn by ScreenBezelLayer (StepShape steps, screen px)
    property var frameSteps: ({})
    function setFrameSteps(barKey, list) {
        const map = Object.assign({}, frameSteps)
        if (list && list.length) map[barKey] = list; else if (map[barKey]) delete map[barKey]; else return
        frameSteps = map
    }
    // "<output>:<barId>" → the button of the workspace shown there, so a stepped border can follow it (components/StepHost.qml)
    property var stepTargets: ({})
    function setStepTarget(barKey, item) { if ((stepTargets[barKey] || null) !== item) stepTargets = Object.assign({}, stepTargets, { [barKey]: item }) }

    // Live fused-notch bays ("<output>:<barId>" → [{ pos, width, depth, slope, radius }]), reported only while
    // a bar's notch motion is non-static. The bezel morphs its cutout from these; its reserved depth stays put.
    property var frameNotches: ({})
    function setFrameNotches(barKey, list) {
        const next = list || []
        const prev = frameNotches[barKey] || []     // per-frame during a morph: compare fields, no JSON round-trips
        const keysOf = ["edge", "pos", "width", "depth", "slope", "radius", "curve"]   // NotchFit.plateBays fields
        if (next.length === prev.length && next.every((b, i) => keysOf.every(k => b[k] === prev[i][k]))) return
        const map = Object.assign({}, frameNotches)
        if (next.length) map[barKey] = next; else delete map[barKey]
        frameNotches = map
    }

    // "<output>" → the widgets that hang from the screen frame there, per edge (FrameRoom.bays), while there are any
    property var framePanels: ({})
    function setFramePanels(output, bays) {
        const map = Object.assign({}, framePanels)
        if (bays) map[output] = bays; else if (map[output]) delete map[output]; else return
        framePanels = map
    }

    // The screen frame while it moves with music (see FrameMusicLayer): "<output>" → true, and that screen's ScreenBezelLayer
    // leaves the line to it. frameLinks: "<output>:<barId>" → { part: { x0, x1, amount } | { x0, x1, depth, slope } }, what the
    // frame joins there: "popout" / "bento" = an open panel's mouth, "bar" = a bar that floats off the frame.
    readonly property bool frameMoves: ShellState.bezelWidth > 0 && (ShellState.geometry.frameMusic || {}).enabled === true   // the swell is the frame: no frame, no swell
    // the frame's own effects, with or without the swell (components/FrameFx.qml): any of them needs the moving frame's window
    readonly property bool frameLives: frameMoves || ShellState.bezelWidth > 0 && ["drops", "living", "lightning", "songSpark", "coverColors", "alerts", "batteryDrain"].some(k => (ShellState.geometry.frameMusic || {})[k] === true)
    property var frameSwell: ({})
    function setFrameSwell(output, on) { if ((frameSwell[output] === true) !== on) frameSwell = Object.assign({}, frameSwell, { [output]: on }) }
    // frameSwells: output → its FrameMusicSwell, so an open panel's outline can move with it (components/PanelSwell.qml).
    property var frameSwells: ({})
    function setFrameSwellItem(output, item) { frameSwells = Object.assign({}, frameSwells, { [output]: item }) }
    // framePoints: output → the item whose numbers the frame's lower edge rises to while the dark room is open
    // (modules/overview/room/RoomSwell.qml: xs and rises in px, reach), so the frame itself draws them
    property var framePoints: ({})
    readonly property bool framePointed: ShellState.bezelWidth > 0 && Object.values(framePoints).some(Boolean)
    function setFramePoints(output, item) { if ((framePoints[output] || null) !== item) framePoints = Object.assign({}, framePoints, { [output]: item }) }
    // px a panel's outline may swell outward; popups keep this much of their window free round the panel
    readonly property real swellRoom: frameMoves && !Theme.reducedMotion ? Math.min(18, Number(ShellState.geometry.frameMusic.depth ?? 142) * 0.45) : 0
    // where the frame and a panel growing out of it meet, px off the bar's edge (a bar in the frame only)
    readonly property real swellMouth: swellRoom * 0.75
    // x: the outline item's left edge on the screen; amount: how far the panel is open, 0..1
    function panelSwell(bar, x, side, far, amount) {
        const source = bar && swellRoom > 0 ? frameSwells[bar.outputName || ""] : null
        return source ? { source: source, x: x, side: side, far: far, amount: Math.max(0, Math.min(1, amount)), bottom: bar.isBottom === true, mouth: bar.bezelMerged ? swellMouth : 0 } : null
    }
    property var frameLinks: ({})
    function setFrameLink(barKey, part, value) {
        const parts = Object.assign({}, frameLinks[barKey] || {})
        if (!value && !parts[part]) return
        if (value) parts[part] = value; else delete parts[part]
        frameLinks = Object.assign({}, frameLinks, { [barKey]: parts })
    }

    onEditModeChanged: {
        if (editMode) { keyReturnTimer.stop(); keyReturnItem = null; barKeys = ""; islandPopup = "" }
        else { selected = null; selectedNotch = null; selectedCorner = null; drag = null; notchDrag = null; addOpen = false; prismEditOpen = false; previewExpanderKey = "" }
    }
    // every Control Center button now on a bar (BentoModule): shortcuts open it from one of these
    property var bentoDoors: []
    function bentoDoor(item, on) { bentoDoors = bentoDoors.filter(d => d && d !== item).concat(on ? [item] : []) }
    // One keyboard-owning overlay at a time: opening one closes the others, so a menu can't linger half-hidden under
    // another or keep the keyboard (audit V-2). SYS.CFG, music and the wallpaper studio stay out of this set: they are
    // work surfaces the overlays are opened from.
    readonly property var exclusiveOverlays: ["powerOpen", "launcherOpen", "setupsOpen", "skinsOpen",
        "privacyOpen", "notificationsOpen", "timelineOpen", "deckOpen", "workspaceOverviewOpen", "wallpaperOpen", "notesOpen", "notesSideOpen", "noteCaptureOpen"]
    function _only(name) { for (const k of ui.exclusiveOverlays) if (k !== name && ui[k]) ui[k] = false }
    onPowerOpenChanged: if (powerOpen) _only("powerOpen")
    onLauncherOpenChanged: if (launcherOpen) _only("launcherOpen")
    onSetupsOpenChanged: if (setupsOpen) _only("setupsOpen")
    onSkinsOpenChanged: if (skinsOpen) _only("skinsOpen")
    onPrivacyOpenChanged: if (privacyOpen) _only("privacyOpen")
    onNotificationsOpenChanged: if (notificationsOpen) _only("notificationsOpen"); else notificationsFrom = null
    onTimelineOpenChanged: if (timelineOpen) _only("timelineOpen")
    onDeckOpenChanged: if (deckOpen) _only("deckOpen")
    onWorkspaceOverviewOpenChanged: if (workspaceOverviewOpen) _only("workspaceOverviewOpen")
    onWallpaperOpenChanged: if (wallpaperOpen) _only("wallpaperOpen")
    onNotesOpenChanged: if (notesOpen) _only("notesOpen")
    onNotesSideOpenChanged: if (notesSideOpen) _only("notesSideOpen")
    onNoteCaptureOpenChanged: if (noteCaptureOpen) _only("noteCaptureOpen")
    onSettingsOpenChanged: if (!settingsOpen) { previewBarReveal = false; previewExpanderKey = ""; previewNotch = false }
}

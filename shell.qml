//@ pragma Env QT_IMAGEIO_MAXALLOC=1024
// ^ MB one decoded picture may take: Qt's 256 refuses anything over 64 megapixels, as a 4x upscale is. Entry point; run: qs -p ~/.config/quickshell/chameleon
// IPC and keybind commands: README.md § IPC Commands. Every write goes through ShellState.setFromIpc.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.modules
import qs.modules.overview
import qs.modules.deck
import qs.modules.lens
import qs.modules.sleeper
import qs.modules.stash
import qs.modules.inkfx
import qs.modules.notes
import qs.modules.widgets
import "modules/bar/BarPick.js" as BarPick
import "services/state/StateValidator.js" as V
import "services/state/IpcParse.js" as Ipc
import "modules/WindowFocusRules.js" as WFR
import "modules/bento/BentoLogic.js" as BentoLogic
ShellRoot {
    id: shell
    // IPC write path: validation errors come back as "ERR: …"; nothing here may throw into the log
    function write(file, path, value) { return ShellState.setFromIpc(file, path, value) }
    // auto-reload on file save only when developing (CHAMELEON_DEV=1); otherwise edits need a restart
    settings.watchFiles: Quickshell.env("CHAMELEON_DEV") === "1"
    Variants { id: bars; model: Quickshell.screens; DynamicBar { required property var modelData; screen: modelData; barId: "top"; edge: "top" } }
    Variants { id: lowBars; model: Quickshell.screens; DynamicBar { required property var modelData; screen: modelData; barId: "bottom"; edge: "bottom" } }
    readonly property var frameModes: WFR.modes(ShellState.geometry, ShellState.windowLineless)
    LazyLoader { active: (shell.frameModes.active !== "none" || shell.frameModes.showUnfocused || WFR.litEdge(ShellState.geometry).on) && !ContextProfile.suspendOverlays; Variants { model: Quickshell.screens; WindowFocusOverlay { required property var modelData; screen: modelData } } }
    LazyLoader { active: ShellState.bezelWidth > 0; Variants { model: Quickshell.screens; ScreenBezelLayer { required property var modelData; screen: modelData } } }
    LazyLoader { active: (Ui.frameLives || Ui.framePointed) && !ContextProfile.suspendOverlays; Variants { model: Quickshell.screens; FrameMusicLayer { required property var modelData; screen: modelData } } }
    PenSurfaces { id: pen }     // pen.dev sandbox surfaces (themed bars, Inkwell, desk HUD, procedural wallpaper, …)
    RuntimeCustomizer { id: customizer }
    // quit or reload: unsaved notes and the last notifications are written before the windows (and their editors) go
    Component.onDestruction: { NotesService.flushNow(); NotificationService.flushNow() }
    // install the blur layer rule at startup (touching the Hypr singleton)
    Component.onCompleted: {
        Hypr.lua; DeckKeys.busy; DeckChains.chains   // the Command Deck: changed shortcuts after a Hyprland reload, and chains that start by themselves
        BatteryWatch.check()            // starts the low-battery watcher (event driven)
        NightLightService.enabled; EqualiserService.on   // restore a night light and the equaliser that were on before a shell restart
        StateDoctor.boot()              // settings health check + good-state snapshot (services/StateDoctor.qml)
        SystemActivityService.streak    // start 60s daily activity tracking eagerly from login
        LockModeSync.light              // tells the standalone lock whether theme.mode "auto" resolved to light
        if (ShellState.bezelWidth > 0) Qt.callLater(() => Hypr.syncBezelGaps())
    }
    // any change to the bezel cutout re-syncs Hyprland's per-edge gaps_out (debounced like other IPC writes)
    readonly property string bezelGapKey: [ShellState.bezelWidth, ShellState.bezelCutTop, ShellState.bezelCutBottom,
                                           ShellState.bezelInnerGap, ShellState.frameModeOf("top"), ShellState.frameModeOf("bottom")].join(",")
    onBezelGapKeyChanged: bezelGapTimer.restart()
    Timer { id: bezelGapTimer; interval: 200; onTriggered: Hypr.syncBezelGaps() }
    LiveBarEditor {}
    PerimeterHost {}
    WallpaperSwitcher {}
    LazyLoader { active: Ui.wallStudioOpen; source: Qt.resolvedUrl("modules/WallpaperStudio.qml") }   // by URL: a broken panel can't stop the shell (audit CL-1)
    CommandDeck {}
    Launcher {}
    PowerMenu {}
    PrivacyPanel {}
    SetupsPanel {}
    CaptureToast { id: captureToast }
    LensOverlay {}
    InkFlightHost {}            // pictures crossing the screen as ink: screenshots, the Stash, pins
    StashInk {}
    Osd { id: osdWin }
    DropInk { id: dropInkFx }   // Inkform on the dropdown terminal (dropdown.sh)
    WindowInk {}                // and on app windows (theme.windowInk)
    LazyLoader { active: WallpaperService.shaderJob !== null; Variants { model: Quickshell.screens; WallpaperTransition {} } }
    CaffeineInhibitor {}        // caffeine: idle inhibitor surface while CaffeineService is on
    NotificationsDrawer {}
    LazyLoader { active: Ui.timelineOpen; source: Qt.resolvedUrl("modules/TimelineDrawer.qml") }
    LazyLoader { active: (ShellState.hud.pet || {}).enabled === true || Ui.petPreview || StashService.feedMode; source: Qt.resolvedUrl("modules/DeskPet.qml") }
    LazyLoader { active: StashService.opened; source: Qt.resolvedUrl("modules/stash/StashDrawer.qml") }
    LazyLoader { active: (ShellState.hud.sleeper || {}).desktop !== false && !InkLevel.off && !ContextProfile.suspendOverlays; AshHost {} }
    LazyLoader { active: AlbumInk.on; Variants { model: Quickshell.screens; AlbumInkLayer { required property var modelData; screen: modelData } } }
    LazyLoader { active: WidgetLayoutService.editMode || WidgetLayoutService.hasAny; Variants { model: Quickshell.screens; DesktopWidgetsLayer { required property var modelData; screen: modelData } } }
    NotesHost {}                // Inkform Notes: quick capture (and the stage) loaded by URL
    EssentialsHost {} HotCorners { onOverviewAsked: commands.overviewFull() }           // Polkit, USB drives, hardware OSDs & everyday desktop overlays
    IpcHandler {
        id: commands; target: "chameleon"
        // short names from the build prompt map to the shipped presets
        // preset arms the same 10 s auto-revert as a SYS.CFG look preview (KEEP CHANGES on the toast);
        // presetKeep applies for good, for scripts that must not be reverted
        function preset(name: string): string { return customizer.applyLook(name, true) }
        function presetKeep(name: string): string { return customizer.applyLook(name, false) }
        function wallpaper(): void { Ui.wallpaperOpen = !Ui.wallpaperOpen }
        function wallStudio(): void { Ui.wallStudioOpen = !Ui.wallStudioOpen }
        function wallStudioFile(path: string): void { WallpaperStudioService.openFile(path) }
        // Command Deck: Super+H → keys, Super+Shift+T → deck tools; `deck KEYS|TOOLS|COMMANDS|HISTORY`
        function keys(): void { Ui.openDeck("KEYS", "") }
        // chameleon-4ss: walk the top bar with the keyboard (Tab / Shift+Tab, Space / Enter, Escape leaves)
        function barKeys(): string { const b = shell.focusedBar(); const tgt = (b && b.activeBar && !b.isRuler) ? b.keyTarget : (b && b.keyRing ? (b.keyRing()[0] || "") : ""); Ui.barKeys = Ui.barKeys || !tgt ? "" : tgt; return Ui.barKeys ? "ON " + Ui.barKeys : "OFF" }
        function deck(tab: string): void { Ui.openDeck(DeckService.tabs.indexOf(tab) >= 0 ? tab : "TOOLS", "") }
        // open the deck already filtered, e.g. `deckFind git` (a word; qs ipc splits arguments on commas)
        function deckFind(query: string): void { Ui.openDeck("TOOLS", query) }
        // capture suite: `record screen|region` toggles; `lens` reads a region; `songid` names what is playing
        function record(mode: string): void { CaptureService.recordToggle(mode === "region" ? "region" : "screen") }
        function lens(): void { LensService.openLens() }
        function songid(): void { Ui.launcherMode = "apps"; Ui.launcherOpen = true; CaptureService.songId() }
        function inkwell(): void { pen.toggleInkwell() }   function reactor(): void { pen.toggleInkwell() }   // Alt+M: open or close Inkwell, the music player, on the focused screen; `reactor` is the old music dial's name
        function visuals(): void { pen.toggleVisuals() }   // the visualiser screen, on the focused screen
        function updates(): string { return "repo=" + UpdatesService.repo + " aur=" + UpdatesService.aur + " ok=" + (UpdatesService.ok ? 1 : 0) }
        function launcher(): void { if (Ui.launcherOpen && Ui.launcherMode === "apps") Ui.launcherOpen = false; else { Ui.launcherMode = "apps"; Ui.launcherOpen = true } }
        function clipboard(): void { if (Ui.launcherOpen && Ui.launcherMode === "clip") Ui.launcherOpen = false; else { Ui.launcherMode = "clip"; Ui.launcherOpen = true } }
        function power(): void { Ui.powerOpen = !Ui.powerOpen }
        // screenshots: capture region | window | screen
        function capture(mode: string): void { captureToast.capture(mode) }
        // brightness keys: `chameleon osd brightness` after brightnessctl (volume shows on its own)
        function dropInk(mode: string, geo: string): void { dropInkFx.play(mode, geo) }   // dropdown terminal ink: open|close, "x,y,w,h"
        function osd(kind: string): void {
            if (kind === "brightness") osdWin.showLum()   // brightness.sh gamma level (Osd watches its state file)
            else osdWin.show("VOL", AudioService.volume, AudioService.muted)
        }
        // apply + persist one Hyprland option, e.g. `hypr general:gaps_in 4`
        function hypr(option: string, value: string): string {
            const parsed = Ipc.parseHyprOption(option, value)
            if (parsed.error) return parsed.error
            const options = { [option]: parsed.value }
            Hypr.setOptions(options); Hypr.persist(options)
            return "OK"
        }
        // set / setb64 / unset reply "OK" or "ERR: …" and never mutate state on a bad file, path, payload or value.
        // set takes JSON, or a bare word kept as a string (`set layout bars.top.shape notch`).
        function set(file: string, path: string, json: string): string {
            const p = Ipc.parseSetArg(json)
            return p.error || shell.write(file, path, p.value)
        }
        // same as set, but the JSON is base64 (qs ipc splits arguments on commas): `… setb64 layout bars.top.left $(echo -n '["clock"]' | base64 -w0)`
        function setb64(file: string, path: string, b64: string): string {
            const p = Ipc.parseB64Arg(b64)
            return p.error || shell.write(file, path, p.value)
        }
        function unset(file: string, path: string): string { return shell.write(file, path, undefined) }
        function get(file: string, path: string): string { const err = V.checkPath(file, path); if (err) return err; const v = ShellState.get(file, path); return v === undefined ? "ERR: no value at " + file + "." + path : JSON.stringify(v) }
        function resetSafe(): void { ShellState.resetSafe(); Hypr.refreshRuntime() }
        // settings health: findings one per line; restore the newest snapshot that differs; save one now
        function doctor(): string { return StateDoctor.report() }
        function restoreGood(): void { StateDoctor.restoreGood() }
        function snapshot(): void { StateDoctor.snapshot("manual") }
        function netDemand(): string { return "rate=" + NetworkService.rateUsers + " scan=" + NetworkService.scanUsers }
        function edit(): void { Ui.editMode = !Ui.editMode }
        function notifications(): void { Ui.notificationsOpen = !Ui.notificationsOpen }
        // Super+Tab: compact bar overview → again grows it to the full one → again closes (no bar trigger: straight to full)
        function workspaces(): void { const b = shell.focusedBar(), t = shell._ov(b); if (Ui.workspaceOverviewOpen) Ui.workspaceOverviewOpen = false
            else if (t && !(b.popouts.open && b.popouts.current === "overview")) b.popouts.toggle("overview", t.item, t.host, true)
            else { if (t) b.popouts.close(); Ui.workspaceOverviewOpen = true } }
        function overviewFull(): void { const b = shell.focusedBar(); if (!Ui.workspaceOverviewOpen && b && b.popouts && b.popouts.open) b.popouts.close()   // no stale bar popout under the canvas
            Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen }
        function music(): void { Ui.musicOpen = !Ui.musicOpen }           // Inkform Music (modules/MusicSurface)
        function dnd(state: string): string { const p = Ipc.parseDnd(state); if (p.error) return p.error; NotificationService.setDnd(p.value === "toggle" ? !NotificationService.dnd : p.value); return "OK" }
        function dndState(): string { return NotificationService.dnd ? "1" : "0" }
        function privacy(): void { Ui.privacyOpen = !Ui.privacyOpen }
        function setups(): void { Ui.setupsOpen = !Ui.setupsOpen }
        // the old drawer calls, kept for existing binds: NET → Bento Wi-Fi view, VOL → Bento audio view (a themed bar: the Control Hub panel)
        function connections(): void { const b = shell.bentoBar(); if (b) b.toggleBento("wifi") }
        function mixer(): void { const b = shell.bentoBar(); if (b) b.toggleBento("audio") }
        // Bento Control Center on the focused screen's bar: `bento home|wifi|bt|audio` toggles that view
        function stash(): void { StashService.toggle(null, Hyprland.focusedMonitor?.name || "") }
        function notes(): void { if (Ui.notesOpen) Ui.notesOpen = false; else Ui.notesSideOpen = !Ui.notesSideOpen }   // Super+T: the notes
        function noteCapture(): void { Ui.toggleNoteCapture(null, Hyprland.focusedMonitor?.name || "") }   // the quick note beside the focused window (Super+Shift+T)
        function pet(): string { Ui.petPreview = false; const on = (ShellState.hud.pet || {}).enabled !== true; return ShellState.set("hud", "pet.enabled", on) || (on ? "ON" : "OFF") }
        // transient preview for tools/smoke.sh: shows the pet without writing hud.pet.enabled
        // Cham climbs to the prism now instead of waiting for his random turn (tries for 15 s while he is busy)
        function petClimb(): string { if (!Ui.prismItem) return "ERR: no centre prism"; Ui.petClimbAsked("prism"); return "OK" }
        // Cham moves into a free gap of the top bar for a while
        function petBar(): string { Ui.petClimbAsked("bar"); return "OK" }
        // Cham runs the prism like a hamster wheel
        function petHamster(): string { if (!Ui.prismItem) return "ERR: no centre prism"; Ui.petClimbAsked("hamster"); return "OK" }
        // roll/jump/pin any prism island without hovering it (side: left|center|right|all)
        function prismRoll(side: string, dir: int): string { const ps = shell.prisms(side), d = dir >= 0 ? 1 : -1; if (!ps.length) return "ERR: no prism '" + side + "'"; ps.forEach((p, i) => p.rollWave ? p.rollWave(d, ps.length > 1 ? (d > 0 ? i : ps.length - 1 - i) * 45 : 0) : p.roll(d)); return "OK" }
        function prismFace(side: string, idx: string): string { const ps = shell.prisms(side); if (!ps.length) return "ERR: no prism '" + side + "'"; ps.forEach(p => idx === "home" ? p.pickFace(p.home) : p.pickFace(Number(idx) || 0)); return "OK" }
        function prismPin(side: string): string { const ps = shell.prisms(side); if (!ps.length) return "ERR: no prism '" + side + "'"; ps.forEach(p => { p.facePinned = !p.facePinned }); return ps[0].facePinned ? "PINNED" : "UNPINNED" }
        function popout(name: string): string { const b = shell.focusedBar(); if (!b || !b.popouts) return "ERR: no bar"; b.popouts.toggleNamed(name, false); return "OK" }
        function petCamo(): string { Ui.petCamoAsked(); return "OK" }
        function frameMusic(): string { const on = !Ui.frameMoves; if (on && !(ShellState.bezelWidth > 0)) customizer.setScreenFrame(true); return ShellState.set("geometry", "frameMusic.enabled", on) || (on ? "ON" : "OFF") }
        function petPreview(): string { Ui.petPreview = !Ui.petPreview; return Ui.petPreview ? "ON PREVIEW" : "OFF PREVIEW" }
        // keyboard / IPC: grow out of the Bento module wherever it sits (its island), like a click on it
        function bento(view: string): string { if (!BentoLogic.isView(view)) return "ERR: unknown view '" + view + "' (expected \"\" or " + BentoLogic.views.join("|") + ")"; const b = shell.bentoBar(); if (!b) return "ERR: no bar or corner here has a place for the Control Center"; if (!b.bentoView && b.syncBentoHost) b.syncBentoHost(); b.toggleBento(view); return "OK" }
    }
    // Register once at the shell root; OverviewModule is instantiated once per screen/bar.
    OverviewIpc { host: shell }
    function _ov(b) { return b && b.popouts ? b.popouts.triggers.find(e => e.name === "overview") : null }
    // the bar the Control Center opens from: the top one, else whichever bar, side or corner on this screen has its button
    function bentoBar() {
        const b = shell.focusedBar(), own = BarPick.door(Ui.bentoDoors, b)
        if (own && own.claim) own.claim()
        return own ? own.bar : ((ShellState.layout || {}).barStyle || "classic") === "classic" && b && b.activeBar !== false ? b : null
    }
    function focusedBar() { return BarPick.focused(bars.instances, lowBars.instances, Hyprland.focusedMonitor) }
    function prisms(side) {
        const b = shell.focusedBar(), sec = n => b && typeof b.sectionItem === "function" ? b.sectionItem(n)?.prism : null
        const map = { left: sec("left"), center: b?.centerPill || sec("center"), right: sec("right") }
        const s = (side || "center").toLowerCase()
        return (s === "all" ? [map.left, map.center, map.right] : [map[s]]).filter(p => p && typeof p.roll === "function")
    }
}

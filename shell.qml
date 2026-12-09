// Chameleon Shell — entry point.   Run:  qs -p ~/.config/quickshell/chameleon
// IPC (also for keybinds):
//   qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
//   qs ipc -p … call chameleon set geometry global.cornerRadius 18      (value is JSON: 18, "glass", true, [..])
//   qs ipc -p … call chameleon bento home | connections | mixer          (panels on the focused screen)
//   qs ipc -p … call chameleon deck TOOLS | keys                           (Command Deck, modules/deck)
//   qs ipc -p … call chameleon doctor | restoreGood | snapshot            (settings health, state/snapshots)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.modules
import qs.modules.deck
import qs.modules.lens
import qs.modules.stash
import "services/state/StateValidator.js" as V
import "modules/WindowFocusRules.js" as WFR
import "modules/bento/BentoLogic.js" as BentoLogic
import "modules/hub/HubRoute.js" as HubRoute
ShellRoot {
    id: shell
    // IPC write path: validation errors come back as "ERR: …"; nothing here may throw into the log
    function write(file, path, value) {
        const defs = ({ layout: ShellState.defaultLayout, geometry: ShellState.defaultGeometry, theme: ShellState.defaultTheme, hud: ShellState.defaultHud, hypr: ShellState.defaultHypr })[file]
        const typeErr = value === undefined || !defs ? "" : V.checkIpcType(defs, path, value); if (typeErr) return typeErr
        try { return ShellState.setExternal(file, path, value) || "OK" } catch (e) { return "ERR: " + e }
    }
    // auto-reload on file save only when developing (CHAMELEON_DEV=1); otherwise edits need a restart
    settings.watchFiles: Quickshell.env("CHAMELEON_DEV") === "1"
    Variants {
        id: bars
        model: Quickshell.screens
        DynamicBar {
            required property var modelData
            screen: modelData
            barId: "top"
            edge: "top"
        }
    }
    Variants {
        model: Quickshell.screens
        DynamicBar {
            required property var modelData
            screen: modelData
            barId: "bottom"
            edge: "bottom"
        }
    }
    // chameleon-4ss (2): the window-frame overlay and the screen bezel exist only while their settings ask for them
    readonly property var frameModes: WFR.modes(ShellState.geometry)
    LazyLoader {
        active: shell.frameModes.active !== "none" || shell.frameModes.showUnfocused
        Variants { model: Quickshell.screens; WindowFocusOverlay { required property var modelData; screen: modelData } }
    }
    LazyLoader {
        active: ShellState.bezelWidth > 0
        Variants { model: Quickshell.screens; ScreenBezelLayer { required property var modelData; screen: modelData } }
    }
    PenSurfaces { id: pen }     // pen.dev sandbox surfaces (themed bars, reactor, desk HUD, procedural wallpaper, …)
    RuntimeCustomizer { id: customizer }
    // install the blur layer rule at startup (touching the Hypr singleton)
    Component.onCompleted: {
        Hypr.lua
        BatteryWatch.check()            // starts the low-battery watcher (event driven)
        NightLightService.enabled       // restores a night light that was on before a shell restart
        StateDoctor.boot()              // settings health check + good-state snapshot (services/StateDoctor.qml)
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
    WallpaperCarouselSwitcher {}
    LazyLoader { active: Ui.wallStudioOpen; WallpaperStudio {} }
    CommandDeck {}
    Launcher {}
    PowerMenu {}
    PrivacyPanel {}
    LazyLoader { active: Ui.windowSwitcherOpen; WindowSwitcher {} }
    LazyLoader { active: Ui.updatesPanelOpen; UpdatesPanel {} }
    SetupsPanel {}
    CaptureToast { id: captureToast }
    LensOverlay {}
    Osd { id: osdWin }
    // shader wallpaper switches (PIXELS / DISSOLVE / GLITCH): one layer per screen, only while one plays
    LazyLoader {
        active: WallpaperService.shaderJob !== null
        Variants { model: Quickshell.screens; WallpaperTransition {} }
    }
    CaffeineInhibitor {}        // caffeine: idle inhibitor surface while CaffeineService is on
    Timer { id: osdBri; interval: 120; onTriggered: osdWin.show("LUM", BrightnessService.brightness, false) }
    NotificationsDrawer {}
    // desk pet: created only while hud.pet.enabled (off by default; SYS.CFG toggle or `chameleon pet`)
    LazyLoader { active: (ShellState.hud.pet || {}).enabled === true || StashService.feedMode; DeskPet {} }
    LazyLoader { active: StashService.opened; StashDrawer {} }
    IpcHandler {
        target: "chameleon"
        // short names from the build prompt map to the shipped presets
        // preset arms the same 10 s auto-revert as a SYS.CFG look preview (KEEP CHANGES on the toast);
        // presetKeep applies for good, for scripts that must not be reverted
        function preset(name: string): string { return shell.applyLook(name, true) }
        function presetKeep(name: string): string { return shell.applyLook(name, false) }
        function wallpaper(): void { Ui.wallpaperOpen = !Ui.wallpaperOpen }
        function wallStudio(): void { Ui.wallStudioOpen = !Ui.wallStudioOpen }
        // Command Deck: Super+H → keys, Super+Shift+T → deck tools; `deck KEYS|TOOLS|COMMANDS`
        function keys(): void { Ui.openDeck("KEYS", "") }
        // chameleon-4ss: walk the top bar with the keyboard (Tab / Shift+Tab, Space / Enter, Escape leaves)
        function barKeys(): string { const b = shell.focusedBar(); const tgt = (b && b.activeBar && !b.isRuler) ? b.keyTarget : (b && b.keyRing ? (b.keyRing()[0] || "") : ""); Ui.barKeys = Ui.barKeys || !tgt ? "" : tgt; return Ui.barKeys ? "ON " + Ui.barKeys : "OFF" }
        function deck(tab: string): void { Ui.openDeck(["KEYS", "TOOLS", "COMMANDS"].indexOf(tab) >= 0 ? tab : "TOOLS", "") }
        // open the deck already filtered, e.g. `deckFind git` (a word; qs ipc splits arguments on commas)
        function deckFind(query: string): void { Ui.openDeck("TOOLS", query) }
        // capture suite: `record screen|region` toggles; `lens` reads a region; `songid` names what is playing
        function record(mode: string): void { CaptureService.recordToggle(mode === "region" ? "region" : "screen") }
        function lens(): void { LensService.openLens() }
        function songid(): void { Ui.launcherMode = "apps"; Ui.launcherOpen = true; CaptureService.songId() }
        function reactor(): void { pen.toggleReactor() }   // Alt+M: pin the Corner Reactor dial on the focused screen
        function switcher(): void { Ui.windowSwitcherOpen = !Ui.windowSwitcherOpen }
        function updates(): string { return "repo=" + UpdatesService.repo + " aur=" + UpdatesService.aur + " ok=" + (UpdatesService.ok ? 1 : 0) }
        function updatesPanel(): void { Ui.updatesPanelOpen = !Ui.updatesPanelOpen }
        function launcher(): void {
            if (Ui.launcherOpen && Ui.launcherMode === "apps") Ui.launcherOpen = false
            else { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
        }
        function clipboard(): void {
            if (Ui.launcherOpen && Ui.launcherMode === "clip") Ui.launcherOpen = false
            else { Ui.launcherMode = "clip"; Ui.launcherOpen = true }
        }
        function power(): void { Ui.powerOpen = !Ui.powerOpen }
        // screenshots: capture region | window | screen
        function capture(mode: string): void { captureToast.capture(mode) }
        // brightness keys: `chameleon osd brightness` after brightnessctl (volume shows on its own)
        function osd(kind: string): void {
            if (kind === "brightness") { BrightnessService.refresh(); osdBri.restart() }
            else osdWin.show("VOL", AudioService.volume, AudioService.muted)
        }
        // apply + persist one Hyprland option, e.g. `hypr general:gaps_in 4`
        function hypr(option: string, value: string): string {
            const parsed = V.parseHyprOption(option, value)
            if (parsed.error) return parsed.error
            const options = { [option]: parsed.value }
            Hypr.setOptions(options); Hypr.persist(options)
            return "OK"
        }
        // set / setb64 / unset reply "OK" or "ERR: …" and never mutate state on a bad file, path, payload or value.
        // set takes JSON, or a bare word kept as a string (`set layout bars.top.shape notch`).
        function set(file: string, path: string, json: string): string {
            const p = V.parseSetArg(json)
            return p.error || shell.write(file, path, p.value)
        }
        // same as set, but the JSON is base64 (qs ipc splits arguments on commas): `… setb64 layout bars.top.left $(echo -n '["clock"]' | base64 -w0)`
        function setb64(file: string, path: string, b64: string): string {
            const p = V.parseB64Arg(b64)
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
        function overviewFull(): void { Ui.workspaceOverviewOpen = !Ui.workspaceOverviewOpen }
        function hub(): void { Ui.controlHubOpen = !Ui.controlHubOpen }   // full-screen Control Hub (modules/hub)
        function music(): void { Ui.musicOpen = !Ui.musicOpen }           // Inkform Music (modules/MusicSurface)
        function dnd(state: string): string { const p = V.parseDnd(state); if (p.error) return p.error; NotificationService.setDnd(p.value === "toggle" ? !NotificationService.dnd : p.value); return "OK" }
        function dndState(): string { return NotificationService.dnd ? "1" : "0" }
        function privacy(): void { Ui.privacyOpen = !Ui.privacyOpen }
        function setups(): void { Ui.setupsOpen = !Ui.setupsOpen }
        // the old drawer calls, kept for existing binds: NET → Bento Wi-Fi view, VOL → Bento audio view (a themed bar: the Control Hub panel)
        function connections(): void { const b = shell.focusedBar(); if (HubRoute.useHub(ShellState.layout, b)) Ui.openHub("wifi"); else b.toggleBento("wifi") }
        function mixer(): void { const b = shell.focusedBar(); if (HubRoute.useHub(ShellState.layout, b)) Ui.openHub("audio"); else b.toggleBento("audio") }
        // Bento Control Center on the focused screen's bar: `bento home|wifi|bt|audio` toggles that view
        function stash(): void { StashService.toggle(null, Hyprland.focusedMonitor?.name || "") }
        function pet(): string { const on = (ShellState.hud.pet || {}).enabled !== true; return ShellState.set("hud", "pet.enabled", on) || (on ? "ON" : "OFF") }
        // keyboard / IPC: grow out of the Bento module wherever it sits (its island), like a click on it
        function bento(view: string): string { if (!BentoLogic.isView(view)) return "ERR: unknown view '" + view + "' (expected \"\" or " + BentoLogic.views.join("|") + ")"; const b = shell.focusedBar(); if (HubRoute.useHub(ShellState.layout, b)) { Ui.openHub(HubRoute.hubView(view)); return "OK" } if (!b.bentoView && b.syncBentoHost) b.syncBentoHost(); b.toggleBento(view); return "OK" }
    }
    // Register once at the shell root; OverviewModule is instantiated once per screen/bar.
    IpcHandler {
        target: "overview"
        function toggle(): void { const b = shell.focusedBar(), t = shell._ov(b); if (t) b.popouts.toggle("overview", t.item, t.host, false) }
        function open(): void { const b = shell.focusedBar(), t = shell._ov(b); if (t && (!b.popouts.open || b.popouts.current !== "overview")) b.popouts.toggle("overview", t.item, t.host, false) }
        function close(): void { const b = shell.focusedBar(); if (b && b.popouts && b.popouts.open && b.popouts.current === "overview") b.popouts.close() }
        function style(next: string): string { const t = shell._ov(shell.focusedBar()); return t && t.item ? t.item.overviewStyle : "pins" }
    }
    function applyLook(name, guarded) {
        const alias = { whisper: "whisper-minimal", islands: "rounded-islands", minimal: "minimal-islands", neon: "neon-noir" }
        const id = Object.prototype.hasOwnProperty.call(alias, name) ? alias[name] : name
        let result = ""
        const apply = () => { result = ShellState.applyPreset(id); if (result === "OK") Hypr.refreshRuntime() }
        if (!guarded) { apply(); return result }
        customizer.risky("Apply " + id + " preset", apply)
        if (result !== "OK") {   // nothing applied: drop only this entry, keep any earlier pending change's countdown
            customizer.pendingChanges = customizer.pendingChanges.slice(0, -1)
            if (!customizer.pendingChanges.length) customizer.keep()
        }
        return result
    }
    function _ov(b) { return b && b.popouts ? b.popouts.triggers.find(e => e.name === "overview") : null }
    function focusedBar() {
        const m = Hyprland.focusedMonitor
        return bars.instances.find(i => m && i.screen && i.screen.name === m.name) || bars.instances[0]
    }
}

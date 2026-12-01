// Chameleon Shell — entry point.   Run:  qs -p ~/.config/quickshell/chameleon
//
// IPC (also for keybinds):
//   qs ipc -p ~/.config/quickshell/chameleon call chameleon preset minimal-islands
//   qs ipc -p … call chameleon set geometry global.cornerRadius 18      (value is JSON: 18, "glass", true, [..])
//   qs ipc -p … call chameleon get layout bars.top.shape
//   qs ipc -p … call chameleon resetSafe                                  (panic recovery)
//   qs ipc -p … call chameleon drawer | connections | mixer                (bar drawers on the focused screen)
//   qs ipc -p … call chameleon deck TOOLS | keys                           (Command Deck, modules/deck)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services
import qs.modules
import qs.modules.deck
import "services/state/StateValidator.js" as V

ShellRoot {
    id: shell
    // IPC write path: validation errors come back as "ERR: …"; nothing here may throw into the log
    function write(file, path, value) {
        try { return ShellState.set(file, path, value) || "OK" } catch (e) { return "ERR: " + e }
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
    Variants {
        model: Quickshell.screens
        DecalLayer {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        HudFramesLayer {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        WindowFocusOverlay {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens
        ScreenBezelLayer {
            required property var modelData
            screen: modelData
        }
    }

    RuntimeCustomizer {}
    // install the blur layer rule at startup (touching the Hypr singleton)
    Component.onCompleted: {
        Hypr.lua
        if (hudPerimeter) Qt.callLater(() => Hypr.hudGaps(true))
        else if (ShellState.bezelWidth > 0) Qt.callLater(() => Hypr.syncBezelGaps())
    }
    readonly property bool hudPerimeter: ShellState.barValue("top", "hud") === "max" || (ShellState.geometry && ShellState.geometry.hudLayout === "docked-perimeter")
    // any change to the bezel cutout re-syncs Hyprland's per-edge gaps_out (debounced like other IPC writes)
    readonly property string bezelGapKey: [ShellState.bezelWidth, ShellState.bezelCutTop, ShellState.bezelCutBottom,
                                           ShellState.bezelInnerGap, ShellState.frameModeOf("top"), ShellState.frameModeOf("bottom")].join(",")
    onBezelGapKeyChanged: bezelGapTimer.restart()
    Timer { id: bezelGapTimer; interval: 200; onTriggered: shell.hudPerimeter ? Hypr.hudGaps(true) : Hypr.syncBezelGaps() }
    onHudPerimeterChanged: Qt.callLater(() => { Hypr.hudGaps(shell.hudPerimeter); if (!shell.hudPerimeter) bezelGapTimer.restart() })
    Component.onDestruction: Hypr.hudGaps(false)
    LiveBarEditor {}
    WallpaperSwitcher {}
    CommandDeck {}
    Launcher {}
    PowerMenu {}
    PrivacyPanel {}
    SetupsPanel {}
    CaptureToast { id: captureToast }
    Osd { id: osdWin }
    Timer { id: osdBri; interval: 120; onTriggered: osdWin.show("LUM", BrightnessService.brightness, false) }
    NotificationsDrawer {}
    // desk pet: created only while hud.pet.enabled (off by default; SYS.CFG toggle or `chameleon pet`)
    LazyLoader { active: (ShellState.hud.pet || {}).enabled === true; DeskPet {} }

    IpcHandler {
        target: "chameleon"
        // short names from the build prompt map to the shipped presets
        function preset(name: string): string {
            const alias = { whisper: "whisper-minimal", islands: "rounded-islands", cockpit: "tactical-cockpit",
                            monochrome: "monochrome-wireframe", minimal: "minimal-islands", max: "hud-max" }
            return ShellState.applyPreset(Object.prototype.hasOwnProperty.call(alias, name) ? alias[name] : name)
        }
        function wallpaper(): void { Ui.wallpaperOpen = !Ui.wallpaperOpen }
        // Command Deck: Super+H → keys, Super+Shift+T → deck tools; `deck KEYS|TOOLS|COMMANDS`
        function keys(): void { Ui.openDeck("KEYS", "") }
        function deck(tab: string): void { Ui.openDeck(["KEYS", "TOOLS", "COMMANDS"].indexOf(tab) >= 0 ? tab : "TOOLS", "") }
        // open the deck already filtered, e.g. `deckFind git` (a word; qs ipc splits arguments on commas)
        function deckFind(query: string): void { Ui.openDeck("TOOLS", query) }
        // capture suite: `record screen|region` toggles; `lens` reads a region; `songid` names what is playing
        function record(mode: string): void { CaptureService.recordToggle(mode === "region" ? "region" : "screen") }
        function lens(): void { Ui.launcherLensPending = true; CaptureService.lens("") }
        function songid(): void { Ui.launcherMode = "apps"; Ui.launcherOpen = true; CaptureService.songId() }
        // pending updates: "repo=<n> aur=<n> ok=<0|1>" (checks only run while something shows them)
        function updates(): string { return "repo=" + UpdatesService.repo + " aur=" + UpdatesService.aur + " ok=" + (UpdatesService.ok ? 1 : 0) }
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
        // hud <frame-id|all|multi|max|off> <on|off> — e.g. `hud sys_diag on`, `hud all off`, `hud max on`
        function hud(what: string, state: string): void {
            const on = state === "on" || state === "true" || state === "1"
            const ids = ["sys_diag", "net_link", "audio_spec", "optical_gauge", "workspace_matrix"]
            if (what === "all") ids.forEach(i => ShellState.set("hud", "frames." + i + ".visible", on))
            else if (what === "multi") ShellState.set("hud", "multiWindow", on)
            else if (what === "max") ShellState.set("geometry", "global.hud", on ? "max" : "off")
            else if (ids.indexOf(what) !== -1) ShellState.set("hud", "frames." + what + ".visible", on)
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
        function get(file: string, path: string): string { return JSON.stringify(ShellState.get(file, path)) }
        function resetSafe(): void { ShellState.resetSafe() }
        // network polling demand (CH-A08): "rate=<rateUsers> scan=<scanUsers>"; both 0 = no rate sampling, no 15s probes
        function netDemand(): string { return "rate=" + NetworkService.rateUsers + " scan=" + NetworkService.scanUsers }
        function edit(): void { Ui.editMode = !Ui.editMode }
        function notifications(): void { Ui.notificationsOpen = !Ui.notificationsOpen }
        // do not disturb: `dnd on|off|toggle`; `dndState` prints 1 or 0 (game-mode.sh, focus-mode.sh)
        function dnd(state: string): void {
            NotificationService.setDnd(state === "toggle" ? !NotificationService.dnd : (state === "on" || state === "1" || state === "true"))
        }
        function dndState(): string { return NotificationService.dnd ? "1" : "0" }
        function privacy(): void { Ui.privacyOpen = !Ui.privacyOpen }
        function setups(): void { Ui.setupsOpen = !Ui.setupsOpen }
        // open/close the media & telemetry drawer on the focused screen
        function drawer(): void { const b = shell.focusedBar(); if (b) b.drawerOpen = !b.drawerOpen }
        // the old drawer calls, kept for existing binds: NET → Bento Wi-Fi view, VOL → Bento audio view
        function connections(): void { const b = shell.focusedBar(); if (b) b.toggleBento("wifi") }
        function mixer(): void { const b = shell.focusedBar(); if (b) b.toggleBento("audio") }
        // Bento Control Center on the focused screen's bar: `bento home|wifi|bt|audio` toggles that view
        function pet(): string { const on = (ShellState.hud.pet || {}).enabled !== true; return ShellState.set("hud", "pet.enabled", on) || (on ? "ON" : "OFF") }
        function bento(view: string): string { const b = shell.focusedBar(); if (!b) return "ERR: no bar"; b.toggleBento(view); return "OK" }
    }
    function focusedBar() {
        const m = Hyprland.focusedMonitor
        return bars.instances.find(i => m && i.screen && i.screen.name === m.name) || bars.instances[0]
    }
}

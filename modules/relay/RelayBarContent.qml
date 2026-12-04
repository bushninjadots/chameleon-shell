import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.services
import "RelayGeom.js" as RG

// RelayBarContent — the Overcast Relay console bar (pen.dev sandbox relaybar.js), as a plain Item so RelayBar's
// PanelWindow hosts it and tools/relay-check.mjs can mount it offscreen. Silhouette: two hairline wings step down
// into a centre console; two segmented meter banks (workspaces left, CPU load right) meet at a V-dip carrying a live
// waveform. Keybind tags sit under the banks. Bar states recolour line, meters and tags:
//   idle · playing (wave alive) · charging (hatch + charge run) · focus lock (DND: signal, badge) · critical (battery
//   < 15 % on battery: warning ink, [!] badge with stripes, pulsing line).
// This file owns geometry, data, service holds and the hover card; the parts read it as `host`.
// edge (PenBar.resolve(layout, "relay")): top · bottom (the same console mirrored, holo cards hang upward) · left /
// right (RelayRail: the console transposed into a vertical column, cards project sideways). barH = thickness.
// Telemetry opens the Control Hub: POWER → home, SYS / MEM → system, NET → wifi, MUSIC → music (Ui.openHub).
Item {
    id: root

    property var screen: null
    property string edge: "top"                       // top | bottom | left | right
    property real barH: 94                             // thickness (PenBar relay 72..130)
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool atBottom: edge === "bottom"
    readonly property bool atRight: edge === "right"
    // the bar strip inside this item: along the top / bottom / left / right side, cards use the rest
    readonly property real stripX: atRight ? width - barH : 0
    readonly property real stripY: atBottom ? height - barH : 0
    readonly property bool live: visible && width > 0 && (Window.window ? Window.window.visible : false)
    readonly property bool motion: live && !Theme.reducedMotion
    readonly property var g: RG.frame(Math.max(760, width), barH, atBottom)
    function yAt(y, h) { return RG.Y(g, y, h) }      // mirrored item top (bottom edge)

    function a(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }
    function pad2(n) { return RG.pad2(n) }

    // ── data ──
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int activeWs: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id
                                  : Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property int wsCount: {
        let n = 6
        for (const w of Hyprland.workspaces.values) if (w.id > n && w.id <= 10) n = w.id
        return n
    }
    readonly property var wsWindows: {
        const m = ({})
        for (const c of (Hypr.clients || [])) { const id = c && c.workspace ? c.workspace.id : 0; m[id] = (m[id] || 0) + 1 }
        return m
    }
    function windowsOn(id) { return wsWindows[id] || 0 }
    readonly property string node: {
        const w = Hypr.activeWindow
        const n = w ? (w["class"] || w.initialClass || w.title || "") : ""
        return n ? String(n).toUpperCase() : "STANDBY"
    }
    readonly property bool batteryPresent: BatteryWatch.present
    readonly property real battery: BatteryWatch.pct
    readonly property bool charging: batteryPresent && BatteryWatch.device.state === UPowerDeviceState.Charging
    readonly property real cpu: SystemStats.cpu
    readonly property string barState: RG.barState({ batteryPresent: batteryPresent, battery: battery, charging: charging,
                                                     dnd: NotificationService.dnd, playing: MprisService.playing })
    readonly property bool critical: barState === "critical"
    readonly property bool focusLock: barState === "focus"

    // ── state inks (sandbox --rl-line / --rl-dim / --rl-on / --rl-on2) ──
    readonly property color lineInk: critical ? Theme.warning : focusLock ? Theme.signal : a(Theme.text, 0.7)
    readonly property color dimInk: a(Theme.text, 0.2)
    readonly property color onInk: critical ? Theme.warning : Theme.signal
    readonly property color on2Ink: critical ? Theme.warning : focusLock ? Theme.signal : Theme.nominal

    // ── clock ── (data, not motion: ticks whenever the bar is on screen, reduced motion or not)
    property date now: new Date()
    Timer {
        interval: 1000; repeat: true; running: root.live; triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // CPU history for the SYS card: 24 samples = 48 s at SystemStats' 2 s tick
    property var cpuHist: []
    Connections {
        target: SystemStats
        function onCpuChanged() { if (root.live) root.cpuHist = root.cpuHist.concat([SystemStats.cpu]).slice(-24) }
    }

    // ── service holds: only while the bar is on screen (cards: only while that card is open) ──
    RelayHold { target: SystemStats; when: root.live }
    RelayHold { target: Hypr; key: "windowUsers"; when: root.live }
    RelayHold { target: MprisService; when: root.live }
    RelayHold { target: AudioService; key: "spectrumUsers"; when: root.motion && MprisService.playing }
    RelayHold { target: NetworkService; key: "rateUsers"; when: root.live && root.cardKey === "net" }
    RelayHold { target: LyricsService; when: root.live && root.cardKey === "audio" }

    // ── boot: the wing draws itself, cells pop in, wings scan in (sandbox .boot, 2.4 s) ──
    property real boot: 1
    readonly property real bootMs: boot * 2400
    function bootIn(delay, dur) { return Math.max(0, Math.min(1, (bootMs - delay) / dur)) }
    NumberAnimation { id: bootAnim; target: root; property: "boot"; from: 0; to: 1 }
    function runBoot() {
        const ms = Theme.animMs(2400)
        if (ms <= 0) { bootAnim.stop(); boot = 1; return }
        bootAnim.duration = ms
        bootAnim.restart()
    }
    onLiveChanged: if (live) runBoot()

    // ── holographic detail card ──
    property string cardKey: ""
    property real cardX: 0
    property real cardY: 0
    readonly property real cardW: 230
    function showCard(key, item) {
        hideTimer.stop()
        if (vertical) {                              // beside the rail, vertically centred on the readout (RelayCard clamps)
            const q = item.mapToItem(root, atRight ? 0 : item.width, item.height / 2)
            cardX = atRight ? Math.max(0, stripX - 14 - cardW) : Math.min(width - cardW, barH + 14)
            cardY = q.y
        } else {
            const p = item.mapToItem(root, item.width / 2, atBottom ? 0 : item.height)
            cardX = RG.clamp(p.x - cardW / 2, 0, Math.max(0, width - cardW))
            cardY = atBottom ? p.y - 14 : p.y + 14
        }
        cardKey = key
    }
    function keepCard() { hideTimer.stop() }
    function hideCard() { hideTimer.restart() }
    Timer { id: hideTimer; interval: 220; onTriggered: root.cardKey = "" }

    function toggleLauncher() {
        if (Ui.launcherOpen && Ui.launcherMode === "apps") Ui.launcherOpen = false
        else { Ui.launcherMode = "apps"; Ui.launcherOpen = true }
    }

    // input region for the window mask: the bar strip + the open card
    readonly property Item barHit: barHitItem
    readonly property Item cardHit: cardHitItem
    Item {
        id: barHitItem
        x: root.stripX; y: root.stripY
        width: root.vertical ? root.barH : root.width
        height: root.vertical ? root.height : root.barH
    }
    Item {
        id: cardHitItem
        x: card.x; y: card.y
        width: card.visible ? card.width : 0
        height: card.visible ? card.height : 0
    }

    // legibility veil behind the hairlines (sandbox .relaybar::before), dark at the screen edge
    Rectangle {
        x: root.vertical ? root.stripX - (root.atRight ? 0 : 8) : -8
        y: root.vertical ? -8 : root.stripY - (root.atBottom ? 0 : 8)
        width: root.vertical ? root.barH + 8 : root.width + 16
        height: root.vertical ? root.height + 16 : root.barH + 8
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
            GradientStop { position: 0; color: root.a(Theme.base, root.atBottom || root.atRight ? 0 : 0.78) }
            GradientStop { position: 1; color: root.a(Theme.base, root.atBottom || root.atRight ? 0.78 : 0) }
        }
    }

    Loader {                                          // top / bottom console
        active: !root.vertical
        y: root.stripY
        width: root.width; height: root.barH
        sourceComponent: Item {
            RelayWingLine { host: root; width: root.width; height: root.barH }
            RelayWave { host: root; width: root.width; height: root.barH }
            RelayBanks { host: root; width: root.width; height: root.barH }
            RelayCentre { host: root; width: root.width; height: root.barH }
            RelayWingLeft {
                host: root
                x: 0; y: root.yAt(root.g.yW + 8, height)
                width: Math.max(0, root.g.cL - root.g.sl - 14)
                height: childrenRect.height
                opacity: root.bootIn(1000, 900)
            }
            RelayWingRight {
                host: root
                x: root.g.cR + root.g.sl + 14; y: root.yAt(root.g.yW + 8, height)
                width: Math.max(0, root.width - x)
                height: childrenRect.height
                opacity: root.bootIn(1000, 900)
            }
        }
    }
    Loader {                                          // left / right console
        active: root.vertical
        x: root.stripX
        width: root.barH; height: root.height
        sourceComponent: RelayRail { host: root; width: root.barH; height: root.height }
    }
    RelayCard { id: card; host: root }
    // tools/pen-port-check.mjs: find a part by objectName (rd-pwr, rd-sys, rd-net, rd-mem, rd-msg, relay-music)
    function part(name, item) {
        item = item || root
        for (const c of item.children) { if (c.objectName === name) return c; const f = part(name, c); if (f) return f }
        return null
    }
}

import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import "CyberMath.js" as CM

// CyberBarContent — the Neon Noir HUD rail (port of the pen.dev sandbox cyberbar.js), as a plain Item so it can be
// hosted by CyberBar's PanelWindow and mounted offscreen by tools/pen-cyber-check.mjs.
// Left: NX sigil (launcher), slanted sectors, decoded target title. Right: NET scope, CPU LEDs, volume dial, PWR cells,
// MSG counter, multi-mode clock, CTRL. Pull the rail down (or double-click an empty stretch) for the telemetry deck.
// Narrow screens drop NET → PWR → CPU → MSG, then shorten / hide the title (sandbox fit()).
// Telemetry opens the Control Hub: NET → wifi, CPU → system, VOL (click without drag) → audio, PWR → home.
// atBottom: the rail sits at the bottom of the item and everything that hung below it (socket, tether, deck) mirrors upward.
Item {
    id: rail
    property var screen: null
    property bool active: true                 // host: the window is mapped
    property real thick: 40
    property bool atBottom: false              // host: bar on the bottom edge
    readonly property real railY: atBottom ? height - thick : 0
    property real socketWidth: 0               // a host may report an island to wrap (sandbox socket); 0 = none
    readonly property real deckH: 196
    readonly property bool live: visible && active
    readonly property bool motion: live && !Theme.reducedMotion
    property bool deckOpen: false
    property real deckT: 0
    property real deckV: 0
    property real pullD: 0
    property real pullX: width / 2
    readonly property real reach: thick + (deckT > 0.002 ? deckT * (deckH + 12) : 0)
    readonly property Item hitArea: hit
    readonly property alias log: eventLog
    implicitHeight: thick + deckH + 24

    Item { id: hit; y: rail.atBottom ? rail.height - rail.reach : 0; width: rail.width; height: rail.reach }
    function modFor(key) { return ({ net: netMod, cpu: cpuMod, vol: vol, pwr: pwrMod, msg: msgMod })[key] || null }
    function hubHot(view) { return Ui.controlHubOpen && Ui.controlHubView === view }

    // ---- demand: SystemStats + Hypr window list only while shown ----
    property bool _stats: false
    property bool _wins: false
    function syncHolds() {
        if (rail.live !== rail._stats) { SystemStats.users += rail.live ? 1 : -1; rail._stats = rail.live }
        if (rail.live !== rail._wins) { Hypr.windowUsers += rail.live ? 1 : -1; rail._wins = rail.live }
    }
    property bool _ready: false
    onLiveChanged: { syncHolds(); if (live && _ready) boot() }
    Component.onCompleted: { syncHolds(); _ready = true; if (live) boot() }
    Component.onDestruction: {
        if (_stats) SystemStats.users -= 1
        if (_wins) Hypr.windowUsers -= 1
        _stats = false; _wins = false
    }

    property var cpuHist: []
    Connections { target: SystemStats; enabled: rail.live; function onCpuChanged() { rail.cpuHist = CM.pushHist(rail.cpuHist, SystemStats.cpu, 24) } }
    CyberLog { id: eventLog; live: rail.live }

    function boot() {
        frame.boot()
        for (const m of [logoMod, sectorsMod, targetMod, netMod, cpuMod, volMod, pwrMod, msgMod, clockMod, ctrlMod]) m.boot()
        eventLog.log("SYS", "HUD RAIL ONLINE")
    }
    function setDeck(v) {
        rail.deckOpen = v
        travel.go(v ? 1 : 0)
        if (v) { eventLog.log("SYS", "TELEMETRY DECK OPEN"); rail.forceActiveFocus() }
    }
    Keys.onEscapePressed: if (rail.deckOpen) rail.setDeck(false)
    SpringTravel { id: travel; target: rail; property: "deckT"; velocityProperty: "deckV" }
    NumberAnimation { id: pullBack; target: rail; property: "pullD"; to: 0; duration: Theme.animMs(260); easing.type: Easing.OutCubic }

    // ---- target title ----
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property int wsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property var win: Hypr.activeWindow
    readonly property string targetText: win && win.workspace && win.workspace.id === wsId
        ? String(win["class"] || "window").toUpperCase() + " :: " + String(win.title || "")
        : "SECTOR " + CM.pad2(wsId) + " :: IDLE"
    CyberDecoder { id: titleDec; target: rail.targetText; motion: rail.motion }
    onWsIdChanged: sectorsMod.glitch()

    // ---- socket + packet ----
    property real sw: socketWidth
    Behavior on sw { NumberAnimation { duration: Theme.animMs(300); easing.type: Easing.OutCubic } }
    readonly property real packetTarget: {
        leftRow.x; sectorsMod.x; sectorsMod.width; sectors.x; rail.width
        return sectors.mapToItem(rail, sectors.activeCenter, 0).x
    }
    property real packetX: packetTarget
    property real trail: 0
    property real _lastX: 0
    Behavior on packetX { NumberAnimation { duration: Theme.animMs(380); easing.type: Easing.OutCubic } }
    onPacketXChanged: {
        trail = rail.motion ? CM.clamp((packetX - _lastX) * 6, -120, 120) : 0
        _lastX = packetX
        trailReset.restart()
    }
    Timer { id: trailReset; interval: 60; onTriggered: rail.trail = 0 }

    CyberFrame {
        id: frame
        y: rail.railY
        width: rail.width; height: rail.thick + 24
        transform: Scale { origin.y: rail.thick / 2; yScale: rail.atBottom ? -1 : 1 }
        thick: rail.thick; socketWidth: rail.sw
        packetX: rail.packetX; trail: rail.trail
        pull: rail.pullD; pullX: rail.pullX
        motion: rail.motion
    }

    MouseArea {   // empty stretches: double-click toggles the deck, pull down to open, pull up to close
        y: rail.railY
        width: rail.width; height: rail.thick
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.SizeVerCursor
        property real y0: 0
        property real start: 0
        onPressed: mouse => { y0 = mouse.y; start = rail.deckT; pullBack.stop(); rail.pullX = mouse.x }
        onPositionChanged: mouse => {
            const dy = rail.atBottom ? y0 - mouse.y : mouse.y - y0
            rail.pullX = mouse.x
            if (rail.deckOpen || start > 0.5) { travel.stop(); rail.deckT = CM.clamp(1 + dy / 190, 0, 1) }
            else rail.pullD = Math.max(0, dy > 0 ? Math.pow(dy, 0.82) : dy)
        }
        onReleased: {
            if (rail.deckOpen || start > 0.5) rail.setDeck(rail.deckT > 0.6)
            else if (rail.pullD > 46) rail.setDeck(true)
            pullBack.start()
        }
        onDoubleClicked: rail.setDeck(!rail.deckOpen)
    }

    // ---- fit ----
    readonly property real half: width / 2 - sw / 2 - 26
    readonly property var fitRes: {
        const w = { net: netMod.implicitWidth, cpu: cpuMod.implicitWidth, vol: volMod.implicitWidth, msg: msgMod.implicitWidth,
                    clock: clockMod.implicitWidth, ctrl: ctrlMod.implicitWidth }
        if (BatteryWatch.present) w.pwr = pwrMod.implicitWidth
        return CM.fit(rail.half, w, ["net", "pwr", "cpu", "msg"], 4)
    }
    function debugWidths() {
        const o = {}
        for (const m of [logoMod, sectorsMod, targetMod, netMod, cpuMod, volMod, pwrMod, msgMod, clockMod, ctrlMod]) o[m.label.split(" ")[0] + m.bootIndex] = Math.round(m.implicitWidth)
        return o
    }
    readonly property real titleRoom: Math.min(320, half - (logoMod.implicitWidth + sectorsMod.implicitWidth + 12) - 18)

    Row {
        id: leftRow
        x: 14; y: rail.railY; height: rail.thick
        spacing: 6
        CyberMod {
            id: logoMod
            anchors.verticalCenter: parent.verticalCenter
            interactive: true; divider: false; bootIndex: 0; motion: rail.motion
            label: "Launcher"
            hot: Ui.launcherOpen && Ui.launcherMode === "apps"
            onActivated: { if (Ui.launcherOpen && Ui.launcherMode === "apps") Ui.launcherOpen = false; else { Ui.launcherMode = "apps"; Ui.launcherOpen = true } }
            Text { text: "◢◤"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: Theme.nominal }
            Text { text: "NX"; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg; font.weight: Font.Black; font.letterSpacing: 1.7; color: Theme.text }
            Text { text: "//OS"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; color: Theme.textSecondary }
        }
        CyberMod {
            id: sectorsMod
            anchors.verticalCenter: parent.verticalCenter
            bootIndex: 1; motion: rail.motion; label: "Workspaces"
            CyberSectors { id: sectors; screen: rail.screen; clients: Hypr.clients }
        }
        CyberMod {
            id: targetMod
            anchors.verticalCenter: parent.verticalCenter
            visible: rail.titleRoom >= 90
            bootIndex: 2; motion: rail.motion; label: "Focused window: " + rail.targetText
            Text { text: "TGT"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.letterSpacing: 1.4; color: CM.mix(Theme.signal, Theme.muted, 0.3) }
            Text {
                Layout.maximumWidth: Math.max(0, rail.titleRoom - 58)
                text: titleDec.shown
                elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeLg; font.capitalization: Font.AllUppercase
                color: Theme.text
            }
        }
    }

    Row {
        id: rightRow
        anchors.right: parent.right; anchors.rightMargin: 22
        y: rail.railY; height: rail.thick
        spacing: 4
        CyberMod {
            id: netMod
            anchors.verticalCenter: parent.verticalCenter
            visible: !rail.fitRes.dropped.net
            interactive: true; hot: rail.hubHot("wifi")
            bootIndex: 3; motion: rail.motion; label: "Network throughput. Activate to open the Wi-Fi panel"
            onActivated: Ui.openHub("wifi")
            CyberNet { live: rail.live && netMod.visible }
        }
        CyberMod {
            id: cpuMod
            anchors.verticalCenter: parent.verticalCenter
            visible: !rail.fitRes.dropped.cpu
            interactive: true; hot: rail.hubHot("system")
            bootIndex: 4; motion: rail.motion; label: "CPU " + Math.round(SystemStats.cpu * 100) + " percent. Activate to open the system panel"
            onActivated: Ui.openHub("system")
            CyberCpu {}
        }
        CyberMod {
            id: volMod
            anchors.verticalCenter: parent.verticalCenter
            bootIndex: 5; motion: rail.motion; label: "Volume"
            hot: rail.hubHot("audio")
            CyberVol { id: vol }
        }
        CyberMod {
            id: pwrMod
            anchors.verticalCenter: parent.verticalCenter
            visible: BatteryWatch.present && !rail.fitRes.dropped.pwr
            interactive: true; hot: rail.hubHot("")
            bootIndex: 6; motion: rail.motion; label: "Battery " + Math.round(Math.max(0, BatteryWatch.pct) * 100) + " percent. Activate to open the Control Hub"
            onActivated: Ui.openHub("")
            CyberPwr { motion: rail.motion && pwrMod.visible }
        }
        CyberMod {
            id: msgMod
            anchors.verticalCenter: parent.verticalCenter
            visible: !rail.fitRes.dropped.msg
            interactive: true; bootIndex: 7; motion: rail.motion
            readonly property int unread: NotificationService.unreadCount
            property bool blink: true
            label: "Messages, " + unread + " unread"
            hot: Ui.notificationsOpen
            onActivated: Ui.notificationsOpen = !Ui.notificationsOpen
            onUnreadChanged: glitch()
            Timer { interval: 600; repeat: true; running: rail.motion && msgMod.unread > 0; onTriggered: msgMod.blink = !msgMod.blink; onRunningChanged: if (!running) msgMod.blink = true }
            Text { text: "MSG"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; color: msgMod.unread > 0 ? Theme.nominal : Theme.textSecondary }
            Text {
                text: "[" + CM.pad2(msgMod.unread) + "]"
                font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd
                color: msgMod.unread > 0 ? Theme.nominal : Theme.text
                opacity: msgMod.blink ? 1 : 0.25
            }
        }
        CyberMod {
            id: clockMod
            anchors.verticalCenter: parent.verticalCenter
            interactive: true; bootIndex: 8; motion: rail.motion
            label: "Clock, " + clk.modeName + " mode. Activate to switch mode"
            onActivated: { clk.cycle(); glitch() }
            CyberClock { id: clk; live: rail.live; motion: rail.motion }
        }
        CyberMod {
            id: ctrlMod
            anchors.verticalCenter: parent.verticalCenter
            interactive: true; bootIndex: 9; motion: rail.motion
            label: "Control centre (settings)"
            hot: Ui.settingsOpen
            onActivated: Ui.settingsOpen = !Ui.settingsOpen
            Text { text: "CTRL"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.letterSpacing: 1.5; color: Theme.text }
            Column {
                spacing: 2
                Repeater {
                    model: [12, 8, 12]
                    Rectangle {
                        required property int modelData
                        width: 14; height: 1.5; color: Theme.signal
                        transform: Scale { xScale: ctrlMod.hovered ? 1 : modelData / 14; Behavior on xScale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } } }
                    }
                }
            }
        }
    }

    Item {   // telemetry deck: slides out from behind the rail (sandbox unrolled it; DESIGN.md keeps shapes whole)
        x: 14; y: rail.atBottom ? rail.railY - height : rail.thick
        width: rail.width - 28; height: rail.deckH + 12
        clip: true
        visible: rail.deckT > 0.002
        enabled: rail.deckT > 0.5
        CyberDeck {
            width: parent.width; height: rail.deckH
            y: rail.atBottom ? 2 + (1 - rail.deckT) * (rail.deckH + 12) : 10 - (1 - rail.deckT) * (rail.deckH + 12)
            opacity: CM.clamp(rail.deckT * 3, 0, 1)
            cpuHist: rail.cpuHist
            events: eventLog.events
            procs: Hypr.clients.length
            uptime: Math.floor(clk.uptime)
            motion: rail.motion
            onLogged: (tag, msg) => eventLog.log(tag, msg)
            onCloseRequested: rail.setDeck(false)
        }
    }
}

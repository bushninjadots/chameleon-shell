import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.services
import qs.components
import "CyberMath.js" as CM

// CyberBarContent — the Neon Noir HUD rail (port of the pen.dev sandbox cyberbar.js), as a plain Item so it can be
// hosted by CyberBar's PanelWindow and mounted offscreen by tools/pen-cyber-check.mjs.
// Left: NX sigil (launcher), slanted sectors, the decoded (letter-flip) target title. Right: the glitch clock
// (time / uptime / hex) and CTRL (settings). The NET / CPU / volume / power / MSG readouts and the pull-down telemetry
// deck were removed in the pen trim; the chassis effects (glow edge, packet, scanlines, sweep, boot) stay.
// Narrow screens shorten, then hide the title.
// atBottom: the rail sits at the bottom of the item and the socket below it mirrors upward.
Item {
    id: rail
    property var screen: null
    property bool active: true                 // host: the window is mapped
    property real thick: 40
    property bool atBottom: false              // host: bar on the bottom edge
    readonly property real railY: atBottom ? height - thick : 0
    property real socketWidth: 0               // a host may report an island to wrap (sandbox socket); 0 = none
    readonly property bool live: visible && active
    readonly property bool motion: live && !Theme.reducedMotion
    readonly property Item hitArea: hit
    implicitHeight: thick + 24                 // the rail + its socket / glow below it

    Item { id: hit; y: rail.railY; width: rail.width; height: rail.thick }

    // ---- demand: the Hypr window list (sector occupancy) only while shown ----
    property bool _wins: false
    function syncHolds() {
        if (rail.live !== rail._wins) { Hypr.windowUsers += rail.live ? 1 : -1; rail._wins = rail.live }
    }
    property bool _ready: false
    onLiveChanged: { syncHolds(); if (live && _ready) boot() }
    Component.onCompleted: { syncHolds(); _ready = true; if (live) boot() }
    Component.onDestruction: {
        if (_wins) Hypr.windowUsers -= 1
        _wins = false
    }

    function boot() {
        frame.boot()
        for (const m of [logoMod, sectorsMod, targetMod, clockMod, ctrlMod]) m.boot()
    }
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
        pull: 0; pullX: rail.width / 2
        motion: rail.motion
    }

    // ---- fit ----
    readonly property real half: width / 2 - sw / 2 - 26
    readonly property real titleRoom: Math.min(520, half - (logoMod.implicitWidth + sectorsMod.implicitWidth + 12) - 18)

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
}

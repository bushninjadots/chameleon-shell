pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.services
import qs.components

// HudOverlay — compact "max HUD" WlrLayer.Top click-through overlay (CHAM-11 / CHAM-15).
// Visible ONLY when ShellState.barValue("top", "hud") === "max".
// Slim 22px vertical margin rails + 16px bottom strip + 12px outer corner marks; never covers windows.
PanelWindow {
    id: win

    readonly property string outputName: screen ? screen.name : ""
    readonly property var sp: ShellState.screenProfile(outputName)
    readonly property bool shown: (sp.hudEnabled !== undefined ? sp.hudEnabled === true : true) && ShellState.barValue("top", "hud") === "max"
    readonly property real intensity: {
        const v = ShellState.barValue("top", "hazardIntensity")
        return v === undefined ? 1.0 : Math.max(0, Math.min(1, Number(v)))
    }
    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property var batt: UPower.displayDevice
    readonly property real battPct: batt && batt.isPresent
                                  ? (batt.percentage > 1 ? batt.percentage / 100 : batt.percentage)
                                  : -1
    readonly property bool charging: batt && batt.state === UPowerDeviceState.Charging

    readonly property bool tempFault: SystemStats.cpuTemp > 85
    readonly property bool batFault: battPct >= 0 && battPct < 0.15 && !charging
    readonly property bool netFault: !NetworkService.connected
    readonly property string faultText: {
        if (netFault) return "[!] NET // OFFLINE"
        if (tempFault) return "[!] TMP // " + Math.round(SystemStats.cpuTemp) + "°"
        if (batFault) return "[!] BAT // " + Math.round(battPct * 100) + "%"
        return ""
    }

    readonly property real topClearance: {
        const b = ShellState.bar("top")
        const h = b.height || 36
        const g = (b.shape === "full") ? 0 : (b.gapsOut !== undefined ? b.gapsOut : 16)
        const nd = (b.shape === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, n.depth || 0), 0) : 0
        return Math.round(h + g + nd + 8)
    }

    visible: shown
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-hud"
    WlrLayershell.layer: WlrLayer.Top

    property bool _statsHeld: false
    function _syncStats() {
        if (shown && !_statsHeld) { SystemStats.users++; _statsHeld = true }
        else if (!shown && _statsHeld) { SystemStats.users--; _statsHeld = false }
    }
    onShownChanged: _syncStats()
    Component.onCompleted: _syncStats()
    Component.onDestruction: if (_statsHeld) { SystemStats.users--; _statsHeld = false }

    function fmtCompactRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(0) + "M"
        if (b >= 1024) return Math.round(b / 1024) + "K"
        return Math.round(b) + "B"
    }

    component HudText: Text {
        color: Theme.hudMuted
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
        font.letterSpacing: 0.2
    }

    component MicroGauge: Rectangle {
        id: mg
        property real value: 0
        property color fillColor: Theme.signal
        width: 18
        height: 2
        color: Theme.elevated
        Rectangle {
            width: Math.round(Math.max(0, Math.min(mg.width, mg.width * Math.max(0, Math.min(1, mg.value)))))
            height: parent.height
            color: mg.fillColor
        }
    }

    Item {
        id: hudRoot
        anchors.fill: parent
        opacity: win.intensity

        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        // ── 1. Outer 4-Corner Registration Marks & Margin Crosshairs ────────────────────────────────
        Shape {
            anchors.fill: parent
            opacity: 0.7
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.hairline
                strokeWidth: 1

                PathSvg {
                    path: {
                        const w = Math.round(win.width)
                        const h = Math.round(win.height)
                        if (w <= 0 || h <= 0) return ""
                        const m = 4.5
                        const s = 12
                        const c = 3
                        const parts = [
                            "M" + m + "," + (m + s) + "L" + m + "," + (m + c) + "L" + (m + c) + "," + m + "L" + (m + s) + "," + m,
                            "M" + (w - m - s) + "," + m + "L" + (w - m - c) + "," + m + "L" + (w - m) + "," + (m + c) + "L" + (w - m) + "," + (m + s),
                            "M" + m + "," + (h - m - s) + "L" + m + "," + (h - m - c) + "L" + (m + c) + "," + (h - m) + "L" + (m + s) + "," + (h - m),
                            "M" + (w - m) + "," + (h - m - s) + "L" + (w - m) + "," + (h - m - c) + "L" + (w - m - c) + "," + (h - m) + "L" + (w - m - s) + "," + (h - m)
                        ]
                        const crosses = [
                            [Math.round(w * 0.25) + 0.5, h - 10.5],
                            [Math.round(w * 0.75) + 0.5, h - 10.5]
                        ]
                        for (let i = 0; i < crosses.length; i++) {
                            const cx = crosses[i][0], cy = crosses[i][1]
                            parts.push("M" + (cx - 3) + "," + cy + "H" + (cx + 3) + "M" + cx + "," + (cy - 3) + "V" + (cy + 3))
                        }
                        return parts.join(" ")
                    }
                }
            }

            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.signal
                strokeWidth: 1.5

                PathSvg {
                    path: {
                        const w = Math.round(win.width)
                        const h = Math.round(win.height)
                        if (w <= 0 || h <= 0) return ""
                        const m = 4.5
                        const p = 4
                        return [
                            "M" + m + "," + (m + p) + "V" + m + "H" + (m + p),
                            "M" + (w - m - p) + "," + m + "H" + (w - m) + "V" + (m + p),
                            "M" + m + "," + (h - m - p) + "V" + (h - m) + "H" + (m + p),
                            "M" + (w - m - p) + "," + (h - m) + "H" + (w - m) + "V" + (h - m - p)
                        ].join(" ")
                    }
                }
            }
        }

        // ── 2. Slim 22px Left Vertical Margin Rail ──────────────────────────────────────────────────
        Item {
            id: leftRail
            x: 2
            y: win.topClearance
            width: 22
            height: Math.max(100, Math.round(win.height - win.topClearance - 22))

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            Shape {
                anchors.fill: parent
                opacity: 0.5
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const h = Math.round(leftRail.height)
                            if (h <= 0) return ""
                            const xSpine = leftRail.width - 0.5
                            const parts = ["M" + xSpine + ",0V" + h]
                            for (let y = 0; y <= h; y += 16) {
                                const major = (y % 64 === 0)
                                const len = major ? 4 : 2
                                parts.push("M" + (xSpine - len) + "," + (y + 0.5) + "H" + xSpine)
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            Column {
                x: 1; y: 2
                width: 18
                spacing: 5

                HazardBar {
                    width: 18; height: 4
                    stripeWidth: 3; stripeGap: 3
                    variant: win.tempFault ? "warning" : "signal"
                    intensity: 0.75
                }

                Column {
                    spacing: 1
                    HudText { text: "C"; font.weight: Font.Bold }
                    HudText {
                        text: Math.round(SystemStats.cpu * 100)
                        color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    MicroGauge { value: SystemStats.cpu; fillColor: Theme.signal }
                }

                Column {
                    spacing: 1
                    HudText { text: "M"; font.weight: Font.Bold }
                    HudText {
                        text: Math.round(SystemStats.mem * 100)
                        color: Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    MicroGauge { value: SystemStats.mem; fillColor: Theme.signal }
                }

                Column {
                    spacing: 1
                    HudText { text: "T"; font.weight: Font.Bold }
                    HudText {
                        text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°" : "—"
                        color: win.tempFault ? Theme.warning : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                }
            }

            Column {
                x: 1
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 2
                spacing: 1
                HudText { text: String(win.mon ? Math.round(win.mon.x) : 0); opacity: 0.65 }
                HudText { text: String(win.mon ? Math.round(win.mon.y) : 0); opacity: 0.65 }
            }
        }

        // ── 3. Slim 22px Right Vertical Margin Rail ─────────────────────────────────────────────────
        Item {
            id: rightRail
            anchors.right: parent.right
            anchors.rightMargin: 2
            y: win.topClearance
            width: 22
            height: Math.max(100, Math.round(win.height - win.topClearance - 22))

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            Shape {
                anchors.fill: parent
                opacity: 0.5
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const h = Math.round(rightRail.height)
                            if (h <= 0) return ""
                            const parts = ["M0.5,0V" + h]
                            for (let y = 0; y <= h; y += 16) {
                                const major = (y % 64 === 0)
                                const len = major ? 4 : 2
                                parts.push("M0.5," + (y + 0.5) + "H" + (0.5 + len))
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            Column {
                x: 3; y: 2
                width: 18
                spacing: 5

                HazardBar {
                    width: 18; height: 4
                    stripeWidth: 3; stripeGap: 3
                    variant: (win.netFault || win.batFault) ? "warning" : "nominal"
                    intensity: 0.7
                }

                Column {
                    spacing: 1
                    HudText { text: "N"; font.weight: Font.Bold }
                    HudText {
                        text: NetworkService.connected ? "OK" : "!"
                        color: NetworkService.connected ? Theme.nominal : Theme.warning
                        font.weight: Font.Bold
                    }
                }

                Column {
                    spacing: 1
                    HudText { text: "↑"; opacity: 0.7 }
                    HudText { text: win.fmtCompactRate(NetworkService.txRate); color: Theme.textSecondary }
                }

                Column {
                    spacing: 1
                    HudText { text: "↓"; opacity: 0.7 }
                    HudText { text: win.fmtCompactRate(NetworkService.rxRate); color: Theme.textSecondary }
                }

                Column {
                    spacing: 1
                    HudText { text: win.charging ? "+" : "B"; font.weight: Font.Bold }
                    HudText {
                        text: win.battPct >= 0 ? Math.round(win.battPct * 100) : "AC"
                        color: win.batFault ? Theme.warning : (win.battPct >= 0 ? Theme.nominal : Theme.textSecondary)
                        font.weight: Font.Bold
                    }
                    MicroGauge {
                        visible: win.battPct >= 0
                        value: win.battPct >= 0 ? win.battPct : 1
                        fillColor: win.batFault ? Theme.warning : Theme.nominal
                    }
                }
            }

            Column {
                x: 3
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 2
                spacing: 1
                HudText { text: String(Math.round(win.width)); opacity: 0.65 }
                HudText { text: String(Math.round(win.height)); opacity: 0.65 }
            }
        }

        // ── 4. Slim 16px Bottom Margin Strip ────────────────────────────────────────────────────────
        Item {
            id: bottomStrip
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 28
            anchors.rightMargin: 28
            anchors.bottomMargin: 2
            height: 16

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                y: 0
                height: 1
                color: Theme.hairline
                opacity: 0.5
            }

            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 8

                BarcodeStamp {
                    width: 44
                    showLabel: false
                    barHeight: 7
                    barSpacing: 1
                    barColor: Theme.textSecondary
                    mutedBarColor: Theme.muted
                    accentColor: Theme.signal
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: "HUD // MAX"
                    color: Theme.textSecondary
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: win.screen ? win.screen.name : ""
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 6

                HudText { text: "<<"; opacity: 0.6 }
                HudText { text: "v"; color: Theme.signal; font.weight: Font.Bold }
                HudText { text: ">>"; opacity: 0.6 }
                HudText {
                    text: String(Math.round(win.width * 0.5)).padStart(4, "0") + " // CTR"
                    color: Theme.textSecondary
                    font.weight: Font.Bold
                }
            }

            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 8

                HazardBar {
                    visible: win.faultText.length > 0
                    width: 28; height: 6
                    stripeWidth: 3; stripeGap: 3
                    variant: "warning"
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: win.faultText.length > 0 ? win.faultText : "SYS // OK"
                    color: win.faultText.length > 0 ? Theme.warning : Theme.nominal
                    opacity: win.faultText.length > 0 ? 1.0 : 0.75
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: Math.round(win.width) + "×" + Math.round(win.height)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}

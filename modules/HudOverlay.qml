pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.services
import qs.components

// HudOverlay — "max HUD" WlrLayer.Top click-through overlay (design concepts 06 / 07 / 09).
// Visible ONLY when ShellState.barValue("top", "hud") === "max".
// All content stays strictly inside the screen margins (34px vertical side rails, outer corners,
// and a 20px bottom edge strip) so window content is never obscured.
PanelWindow {
    id: win

    readonly property bool shown: ShellState.barValue("top", "hud") === "max"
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
        if (tempFault) return "[!] THERMAL // " + Math.round(SystemStats.cpuTemp) + "°C"
        if (batFault) return "[!] BAT // " + Math.round(battPct * 100) + "%"
        return ""
    }

    readonly property real topClearance: {
        const b = ShellState.bar("top")
        const h = b.height || 52
        const g = (b.shape === "full") ? 0 : (b.gapsOut !== undefined ? b.gapsOut : 24)
        const nd = (b.shape === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, n.depth || 0), 0) : 0
        return h + g + nd + 10
    }

    visible: shown
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-hud"
    WlrLayershell.layer: WlrLayer.Top

    // Hold SystemStats.users refcount strictly while HUD is visible
    property bool _statsHeld: false
    function _syncStats() {
        if (shown && !_statsHeld) { SystemStats.users++; _statsHeld = true }
        else if (!shown && _statsHeld) { SystemStats.users--; _statsHeld = false }
    }
    onShownChanged: _syncStats()
    Component.onCompleted: _syncStats()
    Component.onDestruction: if (_statsHeld) { SystemStats.users--; _statsHeld = false }

    function fmtCompactRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + "M"
        if (b >= 1024) return Math.round(b / 1024) + "K"
        return Math.round(b) + "B"
    }

    component HudText: Text {
        color: Theme.muted
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
        font.letterSpacing: 0.4
    }

    component MicroGauge: Rectangle {
        id: mg
        property real value: 0
        property color fillColor: Theme.signal
        width: 28
        height: 3
        color: Theme.elevated
        Rectangle {
            width: Math.max(0, Math.min(mg.width, mg.width * Math.max(0, Math.min(1, mg.value))))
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
                        const w = win.width
                        const h = win.height
                        if (w <= 0 || h <= 0) return ""
                        const m = 6
                        const s = 18
                        const c = 5
                        const parts = [
                            // 4 chamfered outer corner registration brackets
                            "M" + m + "," + (m + s) + "L" + m + "," + (m + c) + "L" + (m + c) + "," + m + "L" + (m + s) + "," + m,
                            "M" + (w - m - s) + "," + m + "L" + (w - m - c) + "," + m + "L" + (w - m) + "," + (m + c) + "L" + (w - m) + "," + (m + s),
                            "M" + m + "," + (h - m - s) + "L" + m + "," + (h - m - c) + "L" + (m + c) + "," + (h - m) + "L" + (m + s) + "," + (h - m),
                            "M" + (w - m) + "," + (h - m - s) + "L" + (w - m) + "," + (h - m - c) + "L" + (w - m - c) + "," + (h - m) + "L" + (w - m - s) + "," + (h - m)
                        ]
                        // Subtle margin-only alignment crosses (left rail mid, right rail mid, bottom quarters)
                        const crosses = [
                            [20, Math.round(h * 0.5)],
                            [w - 20, Math.round(h * 0.5)],
                            [Math.round(w * 0.25), h - 14],
                            [Math.round(w * 0.75), h - 14]
                        ]
                        for (let i = 0; i < crosses.length; i++) {
                            const cx = crosses[i][0]
                            const cy = crosses[i][1]
                            parts.push("M" + (cx - 4) + "," + cy + "H" + (cx + 4) + "M" + cx + "," + (cy - 4) + "V" + (cy + 4))
                        }
                        return parts.join(" ")
                    }
                }
            }

            // Sparing signal pips at the 4 extreme corners
            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.signal
                strokeWidth: 1.5

                PathSvg {
                    path: {
                        const w = win.width
                        const h = win.height
                        if (w <= 0 || h <= 0) return ""
                        const m = 6
                        const p = 6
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

        // ── 2. Left Vertical Margin Rail (34px wide, x: 4) ──────────────────────────────────────────
        Item {
            id: leftRail
            x: 4
            y: win.topClearance
            width: 34
            height: Math.max(120, win.height - win.topClearance - 30)

            // Vertical spine + horizontal calibration ticks on inner edge
            Shape {
                anchors.fill: parent
                opacity: 0.55
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const h = leftRail.height
                            if (h <= 0) return ""
                            const xSpine = leftRail.width - 1
                            const parts = ["M" + xSpine + ",0V" + h]
                            for (let y = 0; y <= h; y += 12) {
                                const major = (y % 48 === 0)
                                const len = major ? 6 : 3
                                parts.push("M" + (xSpine - len) + "," + y + "H" + xSpine)
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            // Top-left rail telemetry cluster (CPU / MEM / TEMP)
            Column {
                x: 2; y: 4
                width: 28
                spacing: 6

                HazardBar {
                    width: 28; height: 5
                    stripeWidth: 3; stripeGap: 3
                    variant: win.tempFault ? "warning" : "signal"
                    intensity: 0.75
                }

                Column {
                    spacing: 2
                    HudText { text: "CPU"; font.weight: Font.Bold }
                    HudText {
                        text: Math.round(SystemStats.cpu * 100) + "%"
                        color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    MicroGauge { value: SystemStats.cpu; fillColor: Theme.signal }
                }

                Column {
                    spacing: 2
                    HudText { text: "MEM"; font.weight: Font.Bold }
                    HudText {
                        text: Math.round(SystemStats.mem * 100) + "%"
                        color: Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    MicroGauge { value: SystemStats.mem; fillColor: Theme.signal }
                }

                Column {
                    spacing: 2
                    HudText { text: "TMP"; font.weight: Font.Bold }
                    HudText {
                        text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°" : "—"
                        color: win.tempFault ? Theme.warning : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                }
            }

            // Bottom-left rail coordinate readout (XP / Y)
            Column {
                x: 2
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                spacing: 2

                HudText { text: "XP" + (win.mon ? Math.round(win.mon.x) : 0); opacity: 0.75 }
                HudText { text: "Y " + (win.mon ? Math.round(win.mon.y) : 0); opacity: 0.75 }
            }
        }

        // ── 3. Right Vertical Margin Rail (34px wide, rightMargin: 4) ───────────────────────────────
        Item {
            id: rightRail
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: win.topClearance
            width: 34
            height: Math.max(120, win.height - win.topClearance - 30)

            // Mirrored vertical spine + ticks on inner edge
            Shape {
                anchors.fill: parent
                opacity: 0.55
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const h = rightRail.height
                            if (h <= 0) return ""
                            const parts = ["M1,0V" + h]
                            for (let y = 0; y <= h; y += 12) {
                                const major = (y % 48 === 0)
                                const len = major ? 6 : 3
                                parts.push("M1," + y + "H" + (1 + len))
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            // Top-right rail telemetry cluster (NET / TX / RX / BAT / AUD)
            Column {
                x: 4; y: 4
                width: 28
                spacing: 6

                HazardBar {
                    width: 28; height: 5
                    stripeWidth: 3; stripeGap: 3
                    variant: (win.netFault || win.batFault) ? "warning" : "nominal"
                    intensity: 0.7
                }

                Column {
                    spacing: 2
                    HudText { text: "NET"; font.weight: Font.Bold }
                    HudText {
                        text: NetworkService.connected ? "OK" : "[!]"
                        color: NetworkService.connected ? Theme.nominal : Theme.warning
                        font.weight: Font.Bold
                    }
                }

                Column {
                    spacing: 1
                    HudText { text: "TX"; opacity: 0.75 }
                    HudText { text: win.fmtCompactRate(NetworkService.txRate); color: Theme.textSecondary }
                }

                Column {
                    spacing: 1
                    HudText { text: "RX"; opacity: 0.75 }
                    HudText { text: win.fmtCompactRate(NetworkService.rxRate); color: Theme.textSecondary }
                }

                Column {
                    spacing: 2
                    HudText { text: win.charging ? "CHG" : "BAT"; font.weight: Font.Bold }
                    HudText {
                        text: win.battPct >= 0 ? Math.round(win.battPct * 100) + "%" : "AC"
                        color: win.batFault ? Theme.warning : (win.battPct >= 0 ? Theme.nominal : Theme.textSecondary)
                        font.weight: Font.Bold
                    }
                    MicroGauge {
                        visible: win.battPct >= 0
                        value: win.battPct >= 0 ? win.battPct : 1
                        fillColor: win.batFault ? Theme.warning : Theme.nominal
                    }
                }

                Column {
                    spacing: 1
                    HudText { text: "AUD"; opacity: 0.75 }
                    HudText {
                        text: AudioService.muted ? "MUT" : Math.round(AudioService.volume * 100) + "%"
                        color: AudioService.muted ? Theme.muted : Theme.textSecondary
                    }
                }
            }

            // Bottom-right rail viewport dimensions
            Column {
                x: 4
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                spacing: 2

                HudText { text: String(Math.round(win.width)); opacity: 0.75 }
                HudText { text: String(Math.round(win.height)); opacity: 0.75 }
            }
        }

        // ── 4. Thin Bottom Margin Strip (20px tall, stays clear of windows) ─────────────────────────
        Item {
            id: bottomStrip
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 44
            anchors.rightMargin: 44
            anchors.bottomMargin: 4
            height: 20

            // Subtle 1px bottom margin baseline
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                y: 0
                height: 1
                color: Theme.hairline
                opacity: 0.55
            }

            // Left: mini barcode stamp + HUD mode + output
            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 10

                BarcodeStamp {
                    width: 58
                    showLabel: false
                    barHeight: 9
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
                    text: win.screen ? ("OUT // " + win.screen.name) : ""
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // Center: crosshair marker + live viewport center X
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 8

                HudText { text: "<<"; opacity: 0.65 }
                HudText { text: "v"; color: Theme.signal; font.weight: Font.Bold }
                HudText { text: ">>"; opacity: 0.65 }
                HudText {
                    text: String(Math.round(win.width * 0.5)).padStart(4, "0") + " // CTR"
                    color: Theme.textSecondary
                    font.weight: Font.Bold
                }
            }

            // Right: real amber fault pill ONLY on fault, else quiet nominal + XP/Y
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 10

                HazardBar {
                    visible: win.faultText.length > 0
                    width: 36; height: 8
                    stripeWidth: 4; stripeGap: 4
                    variant: "warning"
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: win.faultText.length > 0 ? win.faultText : "SYS // NOMINAL"
                    color: win.faultText.length > 0 ? Theme.warning : Theme.nominal
                    opacity: win.faultText.length > 0 ? 1.0 : 0.75
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                }

                HudText {
                    text: "XP " + Math.round(win.width) + " / Y " + Math.round(win.height)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}

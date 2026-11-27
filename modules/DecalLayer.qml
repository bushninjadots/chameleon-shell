pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// DecalLayer — subtle desktop-layer tactical HUD overlay (Figma slice-06 bottom ruler + concepts 05/07/09).
// Lives on WlrLayer.Bottom, completely click-through (empty mask), visible only when GRIDS & STAMPS is ON.
// All opacity scales with ShellState.barValue("top", "hazardIntensity"); all numbers are live telemetry.
PanelWindow {
    id: win

    readonly property bool shown: ShellState.barValue("top", "decals") === true
    readonly property bool hudMax: ShellState.barValue("top", "hud") === "max"
    readonly property real sideInset: hudMax ? 56 : 28
    readonly property real intensity: {
        const v = ShellState.barValue("top", "hazardIntensity")
        return v === undefined ? 1.0 : Math.max(0, Math.min(1, Number(v)))
    }
    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property real topClearance: {
        const b = ShellState.bar("top")
        const h = b.height || 52
        const g = (b.shape === "full") ? 0 : (b.gapsOut !== undefined ? b.gapsOut : 24)
        const nd = (b.shape === "notch" && b.notches)
                 ? b.notches.reduce((m, n) => Math.max(m, n.depth || 0), 0) : 0
        return h + g + nd + 20
    }

    visible: shown
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-decals"
    WlrLayershell.layer: WlrLayer.Bottom

    // Hold a SystemStats user count only while decals are actually visible
    property bool _statsHeld: false
    function _syncStats() {
        if (shown && !_statsHeld) { SystemStats.users++; _statsHeld = true }
        else if (!shown && _statsHeld) { SystemStats.users--; _statsHeld = false }
    }
    onShownChanged: _syncStats()
    Component.onCompleted: _syncStats()
    Component.onDestruction: if (_statsHeld) { SystemStats.users--; _statsHeld = false }

    function fmtRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024) return (b / 1024).toFixed(0) + " KB/s"
        return Math.round(b) + " B/s"
    }
    function activeModuleList() {
        const b = ShellState.bar("top")
        const all = [].concat(b.left || [], b.center || [], b.right || [])
        return all.map((k, i) => String(i + 1).padStart(2, "0") + " " + String(k).toUpperCase()).join(" · ")
    }
    // Returns true if rect (rx, ry, rw, rh) intersects any currently visible HUD frame (estimated 320x240 + 16px pad).
    function collidesHudFrame(rx, ry, rw, rh) {
        const frames = (ShellState.hud && ShellState.hud.frames) || {}
        const fw = 320
        const fh = 240
        const pad = 16
        for (const k in frames) {
            const f = frames[k]
            if (!f || f.visible !== true) continue
            const fx = Math.max(8, Math.min(Math.max(8, win.width - fw - 8), Number(f.x) || 0))
            const fy = Math.max(8, Math.min(Math.max(8, win.height - fh - 8), Number(f.y) || 0))
            if (rx < fx + fw + pad && rx + rw > fx - pad && ry < fy + fh + pad && ry + rh > fy - pad) {
                return true
            }
        }
        return false
    }

    component DecalText: Text {
        color: Theme.muted
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
        font.letterSpacing: 0.6
    }

    Item {
        id: canvas
        anchors.fill: parent
        opacity: win.intensity

        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        // ── 1. Faint alignment grid + side edge calibration ticks ───────────────────────────────────
        Shape {
            anchors.fill: parent
            opacity: 0.28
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
                        const step = 64
                        const parts = []
                        for (let x = step; x < w; x += step) {
                            parts.push("M" + x + ",0V" + h)
                        }
                        for (let y = step; y < h; y += step) {
                            parts.push("M0," + y + "H" + w)
                        }
                        return parts.join("")
                    }
                }
            }
        }

        // Crosshair fiducials at viewport quarter / center grid intersections + vertical edge ticks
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
                        const w = win.width
                        const h = win.height
                        if (w <= 0 || h <= 0) return ""
                        const parts = []
                        const xs = [w * 0.25, w * 0.5, w * 0.75]
                        const ys = [h * 0.25, h * 0.5, h * 0.75]
                        for (let i = 0; i < xs.length; i++) {
                            for (let j = 0; j < ys.length; j++) {
                                const cx = Math.round(xs[i])
                                const cy = Math.round(ys[j])
                                parts.push("M" + (cx - 5) + "," + cy + "H" + (cx + 5) + "M" + cx + "," + (cy - 5) + "V" + (cy + 5))
                            }
                        }
                        // Vertical side-edge calibration ticks (hidden in hud-max where HudOverlay owns the side rails)
                        if (!win.hudMax) {
                            const y0 = Math.round(h * 0.35)
                            const y1 = Math.round(h * 0.65)
                            for (let y = y0; y <= y1; y += 12) {
                                const major = ((y - y0) % 48 === 0)
                                const len = major ? 10 : 5
                                parts.push("M12," + y + "H" + (12 + len))
                                parts.push("M" + (w - 12 - len) + "," + y + "H" + (w - 12))
                            }
                        }
                        return parts.join("")
                    }
                }
            }
        }

        // ── 2. Top-left cluster: live system telemetry stack + coordinates ──────────────────────────
        Item {
            id: topLeftCluster
            visible: !win.collidesHudFrame(x, y, width, height)
            x: win.sideInset
            y: win.topClearance
            width: 210
            height: tlCol.implicitHeight + 20

            CornerBrackets {
                anchors.fill: parent
                bracketSize: 10
                strokeWidth: 1
                chamfer: 0
                color: Theme.hairline
            }

            Column {
                id: tlCol
                x: 12; y: 10
                width: parent.width - 24
                spacing: 4

                Row {
                    width: parent.width
                    spacing: 8
                    DecalText {
                        text: "SYS.TELEMETRY // LIVE"
                        color: Theme.textSecondary
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    HazardBar {
                        width: 44
                        height: 6
                        stripeWidth: 4
                        stripeGap: 4
                        variant: SystemStats.cpuTemp > 85 ? "warning" : "signal"
                        intensity: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.hairline }

                Row {
                    width: parent.width
                    DecalText { text: "CPU"; width: 42 }
                    DecalText {
                        text: String(Math.round(SystemStats.cpu * 100)).padStart(3, " ") + "%"
                        color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    DecalText {
                        text: SystemStats.cpuTemp > 0 ? "   " + SystemStats.cpuTemp.toFixed(1) + " °C" : ""
                        color: SystemStats.cpuTemp > 85 ? Theme.warning : Theme.muted
                    }
                }

                Row {
                    width: parent.width
                    DecalText { text: "MEM"; width: 42 }
                    DecalText {
                        text: SystemStats.memTotalGiB > 0
                            ? SystemStats.memUsedGiB.toFixed(1) + " / " + SystemStats.memTotalGiB.toFixed(0) + " GiB"
                            : "—"
                        color: Theme.textSecondary
                    }
                }

                Row {
                    width: parent.width
                    DecalText { text: "AUD"; width: 42 }
                    DecalText {
                        text: AudioService.muted ? "MUTED" : Math.round(AudioService.volume * 100) + "%"
                        color: AudioService.muted ? Theme.muted : Theme.textSecondary
                    }
                }

                DecalText {
                    text: "XP " + (win.mon ? Math.round(win.mon.x) : 0)
                        + " / Y " + (win.mon ? Math.round(win.mon.y) : 0)
                        + "  ·  " + Math.round(win.width) + "×" + Math.round(win.height)
                    opacity: 0.75
                }
            }
        }

        // ── 3. Top-right cluster: live network / BT stack + monitor tag ─────────────────────────────
        Item {
            id: topRightCluster
            visible: !win.collidesHudFrame(x, y, width, height)
            anchors.right: parent.right
            anchors.rightMargin: win.sideInset
            y: win.topClearance
            width: 210
            height: trCol.implicitHeight + 20

            CornerBrackets {
                anchors.fill: parent
                bracketSize: 10
                strokeWidth: 1
                chamfer: 0
                color: Theme.hairline
            }

            Column {
                id: trCol
                x: 12; y: 10
                width: parent.width - 24
                spacing: 4

                Row {
                    width: parent.width
                    spacing: 8
                    DecalText {
                        text: "NET.LINK // " + NetworkService.state.toUpperCase()
                        color: NetworkService.connected ? Theme.nominal : Theme.warning
                        opacity: 0.85
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    HazardBar {
                        width: 44
                        height: 6
                        stripeWidth: 4
                        stripeGap: 4
                        variant: NetworkService.connected ? "nominal" : "warning"
                        intensity: 0.65
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.hairline }

                Row {
                    width: parent.width
                    DecalText { text: "SSID"; width: 42 }
                    DecalText {
                        width: parent.width - 42
                        elide: Text.ElideRight
                        text: NetworkService.ssid || "—"
                        color: Theme.textSecondary
                    }
                }

                Row {
                    width: parent.width
                    DecalText { text: "TX"; width: 42 }
                    DecalText { text: win.fmtRate(NetworkService.txRate); color: Theme.textSecondary }
                }

                Row {
                    width: parent.width
                    DecalText { text: "RX"; width: 42 }
                    DecalText { text: win.fmtRate(NetworkService.rxRate); color: Theme.textSecondary }
                }

                Row {
                    width: parent.width
                    DecalText { text: "BT"; width: 42 }
                    DecalText {
                        text: NetworkService.btOn ? (NetworkService.btConnected ? "CONNECTED" : "POWERED") : "OFF"
                        color: NetworkService.btOn ? Theme.textSecondary : Theme.muted
                    }
                }

                DecalText {
                    text: "OUT // " + (win.screen ? win.screen.name : "DISP")
                        + (win.mon && win.mon.scale ? "  @" + win.mon.scale.toFixed(2) + "x" : "")
                    opacity: 0.75
                }
            }
        }

        // ── 4. Bottom-left cluster: chassis state card (slice-06-cockpit.png) ───────────────────────
        Rectangle {
            id: bottomLeftCard
            visible: !win.collidesHudFrame(x, y, width, height)
            x: win.sideInset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 40
            width: Math.min(360, blCol.implicitWidth + 28)
            height: blCol.implicitHeight + 18
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
            border.width: 1
            border.color: Theme.hairline

            Column {
                id: blCol
                x: 14; y: 9
                spacing: 4

                DecalText {
                    text: ((ShellState.bar("top").shape || "islands").toUpperCase()) + " / ACTIVE"
                    color: Theme.nominal
                    opacity: 0.85
                    font.pixelSize: Theme.sizeSm
                    font.weight: Font.Bold
                }

                DecalText {
                    text: win.activeModuleList()
                    color: Theme.textSecondary
                    width: Math.min(332, implicitWidth)
                    elide: Text.ElideRight
                }
            }
        }

        // ── 5. Bottom-right cluster: barcode stamp + hazard strip + coordinate tag ──────────────────
        Column {
            id: bottomRightCluster
            visible: !win.collidesHudFrame(x, y, width, height)
            anchors.right: parent.right
            anchors.rightMargin: win.sideInset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 40
            spacing: 5

            BarcodeStamp {
                anchors.right: parent.right
                label: "DISP // " + Math.round(win.width) + "×" + Math.round(win.height)
                barColor: Theme.textSecondary
                mutedBarColor: Theme.muted
                accentColor: Theme.signal
                barHeight: 14
            }

            Row {
                anchors.right: parent.right
                spacing: 8
                DecalText {
                    text: "XP " + Math.round(win.width) + " / Y " + Math.round(win.height)
                    opacity: 0.75
                    anchors.verticalCenter: parent.verticalCenter
                }
                HazardBar {
                    width: 48
                    height: 6
                    stripeWidth: 4
                    stripeGap: 4
                    variant: NetworkService.connected ? "nominal" : "warning"
                    intensity: 0.6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ── 6. Bottom 1px calibration ruler (exact match to slice-06-cockpit.png) ───────────────────
        // Hidden when HudOverlay is active ("hud" === "max") so HudOverlay cleanly owns the bottom edge.
        Item {
            id: bottomRuler
            visible: !win.hudMax
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            anchors.bottomMargin: 4
            height: 24

            // 1px baseline + ruler tick marks
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const w = bottomRuler.width
                            if (w <= 0) return ""
                            const parts = ["M0,0.5H" + w]
                            const step = 16
                            for (let x = 0; x <= w; x += step) {
                                const major = (x % (step * 4) === 0)
                                parts.push("M" + x + ",0.5V" + (major ? 7 : 3.5))
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            // Left labels
            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 16
                DecalText { text: "HORIZON // 1PX"; color: Theme.signal; opacity: 0.8; font.weight: Font.Bold }
                DecalText { text: "HYPRLAND // WAYLAND" }
            }

            // 25% ruler coordinate
            DecalText {
                x: Math.round(parent.width * 0.25) - width / 2
                anchors.bottom: parent.bottom
                text: String(Math.round(win.width * 0.25)).padStart(4, "0")
            }

            // Center marker (<< v >> 0960 // CTR)
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 10
                DecalText { text: "<<"; opacity: 0.7 }
                DecalText { text: "v"; color: Theme.signal; font.weight: Font.Bold }
                DecalText { text: ">>"; opacity: 0.7 }
                DecalText {
                    text: String(Math.round(win.width * 0.5)).padStart(4, "0") + " // CTR"
                    color: Theme.textSecondary
                    font.weight: Font.Bold
                }
            }

            // 75% ruler coordinate
            DecalText {
                x: Math.round(parent.width * 0.75) - width / 2
                anchors.bottom: parent.bottom
                text: String(Math.round(win.width * 0.75)).padStart(4, "0")
            }

            // Right labels
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 16
                DecalText {
                    text: "SYS.DIAGNOSTIC"
                    color: NetworkService.connected ? Theme.nominal : Theme.warning
                    opacity: 0.8
                    font.weight: Font.Bold
                }
                DecalText { text: "MATUGEN // CHAMELEON" }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// DecalLayer — compact desktop-layer tactical HUD overlay (CHAM-8 / CHAM-12 / CHAM-14 / CHAM-15).
// Lives on WlrLayer.Bottom, click-through (empty mask), visible only when GRIDS & STAMPS is ON.
PanelWindow {
    id: win

    readonly property string outputName: screen ? screen.name : ""
    readonly property var sp: ShellState.screenProfile(outputName)
    readonly property bool shown: sp.decals !== undefined ? (sp.decals === true) : (ShellState.barValue("top", "decals") === true)
    readonly property bool hudMax: (sp.hudEnabled !== undefined ? sp.hudEnabled === true : true) && ShellState.barValue("top", "hud") === "max"
    readonly property real sideInset: hudMax ? 30 : 18
    readonly property real intensity: {
        const v = ShellState.barValue("top", "hazardIntensity")
        return v === undefined ? 1.0 : Math.max(0, Math.min(1, Number(v)))
    }
    readonly property var dcfg: ShellState.decals || {}
    readonly property real dScale: Math.max(0.7, Math.min(1.5, Number(dcfg.scale) || 1.0))
    readonly property var mon: Hyprland.monitorFor(screen)
    readonly property real topClearance: ShellState.topBarReservedHeight + 12
    readonly property real bottomClearance: ShellState.bottomBarReservedHeight + 8

    visible: shown
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-decals"
    WlrLayershell.layer: WlrLayer.Bottom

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
    // Hides any corner cluster overlapping a visible HUD frame (compact card ~244x156 + 12px pad).
    function collidesHudFrame(rx, ry, rw, rh) {
        const frames = (ShellState.hud && ShellState.hud.frames) || {}
        const fw = 244
        const fh = 156
        const pad = 12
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
        color: Theme.hudMuted
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
        font.letterSpacing: 0.4
    }

    Item {
        id: canvas
        anchors.fill: parent
        opacity: win.intensity

        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }

        // ── 1. Faint 64px alignment grid + crosshairs + edge ticks ──────────────────────────────────
        Shape {
            visible: win.dcfg.showGrid !== false
            anchors.fill: parent
            opacity: 0.24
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
                        const step = 64
                        const parts = []
                        for (let x = step; x < w; x += step) parts.push("M" + (x + 0.5) + ",0V" + h)
                        for (let y = step; y < h; y += step) parts.push("M0," + (y + 0.5) + "H" + w)
                        return parts.join("")
                    }
                }
            }
        }

        Shape {
            visible: win.dcfg.showCrosshairs !== false
            anchors.fill: parent
            opacity: 0.5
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
                        const parts = []
                        const xs = [w * 0.25, w * 0.5, w * 0.75]
                        const ys = [h * 0.25, h * 0.5, h * 0.75]
                        for (let i = 0; i < xs.length; i++) {
                            for (let j = 0; j < ys.length; j++) {
                                const cx = Math.round(xs[i]) + 0.5
                                const cy = Math.round(ys[j]) + 0.5
                                parts.push("M" + (cx - 4) + "," + cy + "H" + (cx + 4) + "M" + cx + "," + (cy - 4) + "V" + (cy + 4))
                            }
                        }
                        if (!win.hudMax) {
                            const y0 = Math.round(h * 0.38)
                            const y1 = Math.round(h * 0.62)
                            for (let y = y0; y <= y1; y += 12) {
                                const major = ((y - y0) % 48 === 0)
                                const len = major ? 7 : 3
                                parts.push("M8," + (y + 0.5) + "H" + (8 + len))
                                parts.push("M" + (w - 8 - len) + "," + (y + 0.5) + "H" + (w - 8))
                            }
                        }
                        return parts.join("")
                    }
                }
            }
        }

        // ── 2. Compact top-left cluster (~40% smaller) ──────────────────────────────────────────────
        Item {
            id: topLeftCluster
            visible: win.dcfg.showTopLeft !== false && !win.collidesHudFrame(x, y, width, height)
            x: Math.round(win.sideInset + (((win.dcfg.offsets || {}).topLeft || {}).dx || 0))
            y: Math.round(win.topClearance + (((win.dcfg.offsets || {}).topLeft || {}).dy || 0))
            scale: win.dScale
            transformOrigin: Item.TopLeft
            width: 144
            height: tlCol.implicitHeight + 12

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            CornerBrackets {
                anchors.fill: parent
                bracketSize: 7
                strokeWidth: 1
                chamfer: 0
                color: Theme.hairline
            }

            Column {
                id: tlCol
                x: 8; y: 6
                width: parent.width - 16
                spacing: 2

                Row {
                    width: parent.width
                    spacing: 6
                    DecalText {
                        text: "SYS // LIVE"
                        color: Theme.textSecondary
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    HazardBar {
                        width: 28; height: 4
                        stripeWidth: 3; stripeGap: 3
                        variant: SystemStats.cpuTemp > 85 ? "warning" : "signal"
                        intensity: 0.7
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.hairline }

                Row {
                    width: parent.width
                    DecalText { text: "CPU"; width: 30 }
                    DecalText {
                        text: Math.round(SystemStats.cpu * 100) + "%"
                        color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary
                        font.weight: Font.Bold
                    }
                    DecalText {
                        text: SystemStats.cpuTemp > 0 ? " · " + Math.round(SystemStats.cpuTemp) + "°" : ""
                        color: SystemStats.cpuTemp > 85 ? Theme.warning : Theme.muted
                    }
                }

                Row {
                    width: parent.width
                    DecalText { text: "MEM"; width: 30 }
                    DecalText {
                        text: SystemStats.memTotalGiB > 0
                            ? SystemStats.memUsedGiB.toFixed(1) + "/" + SystemStats.memTotalGiB.toFixed(0) + "G"
                            : "—"
                        color: Theme.textSecondary
                    }
                }

                DecalText {
                    text: "XP " + (win.mon ? Math.round(win.mon.x) : 0) + " / Y " + (win.mon ? Math.round(win.mon.y) : 0)
                    opacity: 0.7
                }
            }
        }

        // ── 3. Compact top-right cluster (~40% smaller) ─────────────────────────────────────────────
        Item {
            id: topRightCluster
            visible: win.dcfg.showTopRight !== false && !win.collidesHudFrame(x, y, width, height)
            anchors.right: parent.right
            anchors.rightMargin: Math.round(win.sideInset - (((win.dcfg.offsets || {}).topRight || {}).dx || 0))
            y: Math.round(win.topClearance + (((win.dcfg.offsets || {}).topRight || {}).dy || 0))
            scale: win.dScale
            transformOrigin: Item.TopRight
            width: 144
            height: trCol.implicitHeight + 12

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            CornerBrackets {
                anchors.fill: parent
                bracketSize: 7
                strokeWidth: 1
                chamfer: 0
                color: Theme.hairline
            }

            Column {
                id: trCol
                x: 8; y: 6
                width: parent.width - 16
                spacing: 2

                Row {
                    width: parent.width
                    spacing: 6
                    DecalText {
                        text: "NET // " + NetworkService.state.toUpperCase()
                        color: NetworkService.connected ? Theme.nominal : Theme.warning
                        opacity: 0.85
                        font.weight: Font.Bold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    HazardBar {
                        width: 28; height: 4
                        stripeWidth: 3; stripeGap: 3
                        variant: NetworkService.connected ? "nominal" : "warning"
                        intensity: 0.65
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle { width: parent.width; height: 1; color: Theme.hairline }

                Row {
                    width: parent.width
                    DecalText { text: "TX"; width: 24 }
                    DecalText { text: win.fmtRate(NetworkService.txRate); color: Theme.textSecondary }
                }

                Row {
                    width: parent.width
                    DecalText { text: "RX"; width: 24 }
                    DecalText { text: win.fmtRate(NetworkService.rxRate); color: Theme.textSecondary }
                }

                DecalText {
                    text: (win.screen ? win.screen.name : "OUT") + " · BT " + (NetworkService.btOn ? "ON" : "OFF")
                    opacity: 0.7
                }
            }
        }

        // ── 4. Compact bottom-left chassis card ─────────────────────────────────────────────────────
        Rectangle {
            id: bottomLeftCard
            visible: win.dcfg.showBottomLeft !== false && !win.collidesHudFrame(x, y, width, height)
            x: Math.round(win.sideInset + (((win.dcfg.offsets || {}).bottomLeft || {}).dx || 0))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(win.bottomClearance + 16 - (((win.dcfg.offsets || {}).bottomLeft || {}).dy || 0))
            scale: win.dScale
            transformOrigin: Item.BottomLeft
            width: Math.min(240, Math.round(blCol.implicitWidth) + 16)
            height: blCol.implicitHeight + 10
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.35)
            border.width: 1
            border.color: Theme.hairline

            Column {
                id: blCol
                x: 8; y: 5
                spacing: 2

                DecalText {
                    text: ((ShellState.bar("top").shape || "islands").toUpperCase()) + " / ACTIVE"
                    color: Theme.nominal
                    opacity: 0.85
                    font.weight: Font.Bold
                }

                DecalText {
                    text: win.activeModuleList()
                    color: Theme.textSecondary
                    width: Math.min(224, implicitWidth)
                    elide: Text.ElideRight
                }
            }
        }

        // ── 5. Compact bottom-right barcode + coordinate tag ────────────────────────────────────────
        Column {
            id: bottomRightCluster
            visible: win.dcfg.showBottomRight !== false && !win.collidesHudFrame(x, y, width, height)
            anchors.right: parent.right
            anchors.rightMargin: Math.round(win.sideInset - (((win.dcfg.offsets || {}).bottomRight || {}).dx || 0))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(win.bottomClearance + 16 - (((win.dcfg.offsets || {}).bottomRight || {}).dy || 0))
            scale: win.dScale
            transformOrigin: Item.BottomRight
            spacing: 3

            BarcodeStamp {
                anchors.right: parent.right
                width: 84
                stampStyle: win.dcfg.stampStyle || "code128"
                customLabel: win.dcfg.customLabel || ""
                label: "DISP // " + Math.round(win.width) + "×" + Math.round(win.height)
                barColor: Theme.textSecondary
                mutedBarColor: Theme.muted
                accentColor: Theme.signal
                barHeight: 10
            }

            Row {
                anchors.right: parent.right
                spacing: 6
                DecalText {
                    text: "XP " + Math.round(win.width) + " / Y " + Math.round(win.height)
                    opacity: 0.7
                    anchors.verticalCenter: parent.verticalCenter
                }
                HazardBar {
                    width: 32; height: 4
                    stripeWidth: 3; stripeGap: 3
                    variant: NetworkService.connected ? "nominal" : "warning"
                    intensity: 0.6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ── 6. Compact 16px bottom calibration ruler (hidden when hudMax or BottomBar owns bottom edge)
        Item {
            id: bottomRuler
            visible: !win.hudMax && ShellState.bottomBarReservedHeight <= 0 && win.dcfg.showRuler !== false
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.bottomMargin: 2
            height: 16

            Rectangle {
                anchors.fill: parent
                color: Theme.hudScrim
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Theme.hairline
                    strokeWidth: 1

                    PathSvg {
                        path: {
                            const w = Math.round(bottomRuler.width)
                            if (w <= 0) return ""
                            const parts = ["M0,0.5H" + w]
                            const step = 16
                            for (let x = 0; x <= w; x += step) {
                                const major = (x % (step * 4) === 0)
                                parts.push("M" + (x + 0.5) + ",0.5V" + (major ? 5 : 2.5))
                            }
                            return parts.join("")
                        }
                    }
                }
            }

            Row {
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                spacing: 12
                DecalText { text: "HORIZON // 1PX"; color: Theme.signal; opacity: 0.8; font.weight: Font.Bold }
                DecalText { text: "HYPRLAND // WAYLAND" }
            }

            DecalText {
                x: Math.round(parent.width * 0.25 - width / 2)
                anchors.bottom: parent.bottom
                text: String(Math.round(win.width * 0.25)).padStart(4, "0")
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                spacing: 6
                DecalText { text: "<<"; opacity: 0.65 }
                DecalText { text: "v"; color: Theme.signal; font.weight: Font.Bold }
                DecalText { text: ">>"; opacity: 0.65 }
                DecalText {
                    text: String(Math.round(win.width * 0.5)).padStart(4, "0") + " // CTR"
                    color: Theme.textSecondary
                    font.weight: Font.Bold
                }
            }

            DecalText {
                x: Math.round(parent.width * 0.75 - width / 2)
                anchors.bottom: parent.bottom
                text: String(Math.round(win.width * 0.75)).padStart(4, "0")
            }

            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: 12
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

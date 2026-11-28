pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import qs.services
import qs.components
import qs.modules.hud

// HudFramesLayer — single unified HUD layer (WlrLayer.Bottom cards + max-HUD perimeter rails).
// Consolidates the former HudOverlay perimeter rails with the 5 draggable HUD cards so SystemStats.users
// is refcounted once and Wayland completely unmaps this surface whenever nothing is active.
PanelWindow {
    id: win

    readonly property string outputName: screen ? screen.name : ""
    readonly property var sp: ShellState.screenProfile(outputName)
    readonly property bool hudAllowed: sp.hudEnabled !== undefined ? (sp.hudEnabled === true) : true
    readonly property bool hudMaxActive: hudAllowed && ShellState.barValue("top", "hud") === "max"
    readonly property bool anyCardVisible: hudAllowed && (fSysDiag.shown || fNetLink.shown || fAudioSpec.shown || fOpticalGauge.shown || fWsMatrix.shown)
    readonly property bool anyVisible: anyCardVisible || hudMaxActive

    readonly property real intensity: {
        const v = ShellState.barValue("top", "hazardIntensity")
        return v === undefined ? 1.0 : Math.max(0, Math.min(1, Number(v)))
    }
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null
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
    readonly property real topClearance: ShellState.topBarReservedHeight + 8
    readonly property real bottomClearance: ShellState.bottomBarReservedHeight > 0 ? (ShellState.bottomBarReservedHeight + 6) : 22

    visible: anyVisible
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-hudframes"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Single refcount for max-HUD perimeter rails (cards hold their own when active)
    property bool _maxStatsHeld: false
    function _syncMaxStats() {
        if (hudMaxActive && !_maxStatsHeld) { SystemStats.users++; _maxStatsHeld = true }
        else if (!hudMaxActive && _maxStatsHeld) { SystemStats.users--; _maxStatsHeld = false }
    }
    onHudMaxActiveChanged: _syncMaxStats()
    Component.onCompleted: _syncMaxStats()
    Component.onDestruction: if (_maxStatsHeld) { SystemStats.users--; _maxStatsHeld = false }

    function fmtCompactRate(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(0) + "M"
        if (b >= 1024) return Math.round(b / 1024) + "K"
        return Math.round(b) + "B"
    }

    // Input mask exposes ONLY visible frames' header drag strips (+ WorkspaceMatrix map); rails are click-through
    mask: Region {
        Region { item: fSysDiag.shown ? fSysDiag.dragHandle : null }
        Region { item: fNetLink.shown ? fNetLink.dragHandle : null }
        Region { item: fAudioSpec.shown ? fAudioSpec.dragHandle : null }
        Region { item: fOpticalGauge.shown ? fOpticalGauge.dragHandle : null }
        Region { item: fWsMatrix.shown ? fWsMatrix.dragHandle : null }
        Region { item: fWsMatrix.shown ? wsWidget.mapHitItem : null }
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
        width: 18; height: 2
        color: Theme.elevated
        Rectangle {
            width: Math.round(Math.max(0, Math.min(mg.width, mg.width * Math.max(0, Math.min(1, mg.value)))))
            height: parent.height
            color: mg.fillColor
        }
    }

    // ── MAX-HUD Perimeter Rails (consolidated from HudOverlay) ──────────────────────────────────
    Item {
        id: maxRails
        visible: win.hudMaxActive
        anchors.fill: parent
        opacity: win.intensity
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(140); easing.type: Easing.OutCubic } }

        // Outer 4-corner registration marks
        Shape {
            anchors.fill: parent
            opacity: 0.7
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.round(win.width), h = Math.round(win.height)
                        if (w <= 0 || h <= 0) return ""
                        const m = 4.5, s = 12, c = 3
                        return [
                            "M" + m + "," + (m + s) + "L" + m + "," + (m + c) + "L" + (m + c) + "," + m + "L" + (m + s) + "," + m,
                            "M" + (w - m - s) + "," + m + "L" + (w - m - c) + "," + m + "L" + (w - m) + "," + (m + c) + "L" + (w - m) + "," + (m + s),
                            "M" + m + "," + (h - m - s) + "L" + m + "," + (h - m - c) + "L" + (m + c) + "," + (h - m) + "L" + (m + s) + "," + (h - m),
                            "M" + (w - m) + "," + (h - m - s) + "L" + (w - m) + "," + (h - m - c) + "L" + (w - m - c) + "," + (h - m) + "L" + (w - m - s) + "," + (h - m)
                        ].join(" ")
                    }
                }
            }
            ShapePath {
                fillColor: "transparent"; strokeColor: Theme.signal; strokeWidth: 1.5
                PathSvg {
                    path: {
                        const w = Math.round(win.width), h = Math.round(win.height)
                        if (w <= 0 || h <= 0) return ""
                        const m = 4.5, p = 4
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

        // Left 22px vertical margin rail
        Item {
            id: leftRail
            x: 2; y: win.topClearance; width: 22
            height: Math.max(100, Math.round(win.height - win.topClearance - win.bottomClearance))
            Rectangle { anchors.fill: parent; color: Theme.hudScrim }
            Shape {
                anchors.fill: parent; opacity: 0.5; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 1
                    PathSvg {
                        path: {
                            const h = Math.round(leftRail.height); if (h <= 0) return ""
                            const xSpine = leftRail.width - 0.5
                            const parts = ["M" + xSpine + ",0V" + h]
                            for (let y = 0; y <= h; y += 16) parts.push("M" + (xSpine - (y % 64 === 0 ? 4 : 2)) + "," + (y + 0.5) + "H" + xSpine)
                            return parts.join("")
                        }
                    }
                }
            }
            Column {
                x: 1; y: 2; width: 18; spacing: 5
                HazardBar { width: 18; height: 4; stripeWidth: 3; stripeGap: 3; variant: win.tempFault ? "warning" : "signal"; intensity: 0.75 }
                Column { spacing: 1; HudText { text: "C"; font.weight: Font.Bold } HudText { text: Math.round(SystemStats.cpu * 100); color: SystemStats.cpu > 0.85 ? Theme.signal : Theme.textSecondary; font.weight: Font.Bold } MicroGauge { value: SystemStats.cpu; fillColor: Theme.signal } }
                Column { spacing: 1; HudText { text: "M"; font.weight: Font.Bold } HudText { text: Math.round(SystemStats.mem * 100); color: Theme.textSecondary; font.weight: Font.Bold } MicroGauge { value: SystemStats.mem; fillColor: Theme.signal } }
                Column { spacing: 1; HudText { text: "T"; font.weight: Font.Bold } HudText { text: SystemStats.cpuTemp > 0 ? Math.round(SystemStats.cpuTemp) + "°" : "—"; color: win.tempFault ? Theme.warning : Theme.textSecondary; font.weight: Font.Bold } }
            }
            Column {
                x: 1; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; spacing: 1
                HudText { text: String(win.mon ? Math.round(win.mon.x) : 0); opacity: 0.65 }
                HudText { text: String(win.mon ? Math.round(win.mon.y) : 0); opacity: 0.65 }
            }
        }

        // Right 22px vertical margin rail
        Item {
            id: rightRail
            anchors.right: parent.right; anchors.rightMargin: 2
            y: win.topClearance; width: 22
            height: Math.max(100, Math.round(win.height - win.topClearance - win.bottomClearance))
            Rectangle { anchors.fill: parent; color: Theme.hudScrim }
            Shape {
                anchors.fill: parent; opacity: 0.5; preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"; strokeColor: Theme.hairline; strokeWidth: 1
                    PathSvg {
                        path: {
                            const h = Math.round(rightRail.height); if (h <= 0) return ""
                            const parts = ["M0.5,0V" + h]
                            for (let y = 0; y <= h; y += 16) parts.push("M0.5," + (y + 0.5) + "H" + (0.5 + (y % 64 === 0 ? 4 : 2)))
                            return parts.join("")
                        }
                    }
                }
            }
            Column {
                x: 3; y: 2; width: 18; spacing: 5
                HazardBar { width: 18; height: 4; stripeWidth: 3; stripeGap: 3; variant: (win.netFault || win.batFault) ? "warning" : "nominal"; intensity: 0.7 }
                Column { spacing: 1; HudText { text: "N"; font.weight: Font.Bold } HudText { text: NetworkService.connected ? "OK" : "!"; color: NetworkService.connected ? Theme.nominal : Theme.warning; font.weight: Font.Bold } }
                Column { spacing: 1; HudText { text: "↑"; opacity: 0.7 } HudText { text: win.fmtCompactRate(NetworkService.txRate); color: Theme.textSecondary } }
                Column { spacing: 1; HudText { text: "↓"; opacity: 0.7 } HudText { text: win.fmtCompactRate(NetworkService.rxRate); color: Theme.textSecondary } }
                Column {
                    spacing: 1
                    HudText { text: win.charging ? "+" : "B"; font.weight: Font.Bold }
                    HudText { text: win.battPct >= 0 ? Math.round(win.battPct * 100) : "AC"; color: win.batFault ? Theme.warning : (win.battPct >= 0 ? Theme.nominal : Theme.textSecondary); font.weight: Font.Bold }
                    MicroGauge { visible: win.battPct >= 0; value: win.battPct >= 0 ? win.battPct : 1; fillColor: win.batFault ? Theme.warning : Theme.nominal }
                }
            }
            Column {
                x: 3; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; spacing: 1
                HudText { text: String(Math.round(win.width)); opacity: 0.65 }
                HudText { text: String(Math.round(win.height)); opacity: 0.65 }
            }
        }

        // Bottom 16px margin strip (hidden automatically when Bottom Bar owns the bottom edge)
        Item {
            id: bottomStrip
            visible: ShellState.bottomBarReservedHeight <= 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 28; rightMargin: 28; bottomMargin: 2 }
            height: 16
            Rectangle { anchors.fill: parent; color: Theme.hudScrim }
            Rectangle { anchors.left: parent.left; anchors.right: parent.right; y: 0; height: 1; color: Theme.hairline; opacity: 0.5 }
            Row {
                anchors.left: parent.left; anchors.bottom: parent.bottom; spacing: 8
                BarcodeStamp { width: 44; showLabel: false; barHeight: 7; barSpacing: 1; barColor: Theme.textSecondary; mutedBarColor: Theme.muted; accentColor: Theme.signal; anchors.verticalCenter: parent.verticalCenter }
                HudText { text: "HUD // MAX"; color: Theme.textSecondary; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                HudText { text: win.screen ? win.screen.name : ""; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; spacing: 6
                HudText { text: "<<"; opacity: 0.6 }
                HudText { text: "v"; color: Theme.signal; font.weight: Font.Bold }
                HudText { text: ">>"; opacity: 0.6 }
                HudText { text: String(Math.round(win.width * 0.5)).padStart(4, "0") + " // CTR"; color: Theme.textSecondary; font.weight: Font.Bold }
            }
            Row {
                anchors.right: parent.right; anchors.bottom: parent.bottom; spacing: 8
                HazardBar { visible: win.faultText.length > 0; width: 28; height: 6; stripeWidth: 3; stripeGap: 3; variant: "warning"; anchors.verticalCenter: parent.verticalCenter }
                HudText { text: win.faultText.length > 0 ? win.faultText : "SYS // OK"; color: win.faultText.length > 0 ? Theme.warning : Theme.nominal; opacity: win.faultText.length > 0 ? 1.0 : 0.75; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                HudText { text: Math.round(win.width) + "×" + Math.round(win.height); anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // ── Draggable Desktop HUD Cards ─────────────────────────────────────────────────────────────
    component DraggableHudFrame: Item {
        id: df
        required property string frameId
        property string tagText: ""
        property bool isAlert: false
        default property alias content: frame.content

        readonly property var cfg: ((ShellState.hud && ShellState.hud.frames) || {})[frameId] || {}
        readonly property bool shown: win.hudAllowed && cfg.visible === true
        readonly property alias dragHandle: headerDrag
        readonly property color accentColor: frame.accent
        readonly property string accentName: cfg.accent || ""

        property bool dragging: false
        property real dragX: 0
        property real dragY: 0
        property real pressStartX: 0
        property real pressStartY: 0
        property real pressWinX: 0
        property real pressWinY: 0

        function clampX(v) { return Math.round(Math.max(8, Math.min(Math.max(8, win.width - df.width - 8), v))) }
        function clampY(v) { return Math.round(Math.max(8, Math.min(Math.max(8, win.height - df.height - 8), v))) }

        visible: shown
        width: Math.round(frame.implicitWidth)
        height: Math.round(frame.implicitHeight)
        x: dragging ? Math.round(dragX) : clampX(Number(cfg.x) || 0)
        y: dragging ? Math.round(dragY) : clampY(Number(cfg.y) || 0)
        z: dragging ? 10 : 1

        HudFrame {
            id: frame
            tagText: df.tagText
            frameStyle: df.cfg.style || "cockpit"
            accentName: df.cfg.accent || ""
            borderColorName: df.cfg.borderColor || ""
            borderSizeOverride: df.cfg.borderSize !== undefined ? Number(df.cfg.borderSize) : -1
            radiusOverride: df.cfg.cornerRadius !== undefined ? Number(df.cfg.cornerRadius) : -1
            chamferOverride: df.cfg.chamferSize !== undefined ? Number(df.cfg.chamferSize) : -1
            chamferAngleOverride: df.cfg.chamferAngle !== undefined ? Number(df.cfg.chamferAngle) : -1
            fillOverride: df.cfg.fill || ""
            opacityOverride: df.cfg.opacity !== undefined ? Number(df.cfg.opacity) : -1
            showFooter: frameStyle !== "frameless"
            footerText: "XP " + Math.round(df.x) + " / Y " + Math.round(df.y)
            isAlert: df.isAlert
        }

        Item {
            id: headerDrag
            x: 0; y: 0
            width: frame.width
            height: Math.max(16, Math.round(frame.headerH) + 3)
            z: 20

            Text {
                visible: (dragMouse.containsMouse || df.dragging) && !df.isAlert
                anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                text: "::"; color: df.dragging ? frame.accent : Theme.muted
                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
            }

            MouseArea {
                id: dragMouse
                anchors.fill: parent; hoverEnabled: true
                cursorShape: df.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: (e) => {
                    const pt = mapToItem(win.contentItem, e.x, e.y)
                    df.pressWinX = pt.x; df.pressWinY = pt.y
                    df.pressStartX = df.x; df.pressStartY = df.y
                    df.dragX = df.x; df.dragY = df.y
                    df.dragging = true
                }
                onPositionChanged: (e) => {
                    if (!df.dragging) return
                    const pt = mapToItem(win.contentItem, e.x, e.y)
                    df.dragX = df.clampX(df.pressStartX + (pt.x - df.pressWinX))
                    df.dragY = df.clampY(df.pressStartY + (pt.y - df.pressWinY))
                }
                onReleased: {
                    if (!df.dragging) return
                    ShellState.set("hud", "frames." + df.frameId + ".x", Math.round(df.dragX))
                    ShellState.set("hud", "frames." + df.frameId + ".y", Math.round(df.dragY))
                    df.dragging = false
                }
                onCanceled: df.dragging = false
            }
        }
    }

    DraggableHudFrame {
        id: fSysDiag; frameId: "sys_diag"; tagText: "HUD.01 // SYS_DIAG"; isAlert: sysDiagWidget.isAlert
        SysDiagWidget { id: sysDiagWidget; active: fSysDiag.shown; accentName: fSysDiag.accentName; accentColor: fSysDiag.accentColor }
    }
    DraggableHudFrame {
        id: fNetLink; frameId: "net_link"; tagText: "HUD.02 // NET_LINK"; isAlert: netLinkWidget.isAlert
        NetLinkWidget { id: netLinkWidget; active: fNetLink.shown; accentName: fNetLink.accentName; accentColor: fNetLink.accentColor }
    }
    DraggableHudFrame {
        id: fAudioSpec; frameId: "audio_spec"; tagText: "HUD.03 // SPECTRUM"; isAlert: audioSpecWidget.isAlert
        AudioSpecWidget { id: audioSpecWidget; active: fAudioSpec.shown; accentName: fAudioSpec.accentName; accentColor: fAudioSpec.accentColor }
    }
    DraggableHudFrame {
        id: fOpticalGauge; frameId: "optical_gauge"; tagText: "HUD.04 // TELEMETRY_SCALE"; isAlert: opticalGaugeWidget.isAlert
        OpticalGaugeWidget { id: opticalGaugeWidget; active: fOpticalGauge.shown; accentName: fOpticalGauge.accentName; accentColor: fOpticalGauge.accentColor }
    }
    DraggableHudFrame {
        id: fWsMatrix; frameId: "workspace_matrix"; tagText: "HUD.05 // TOPOLOGY"; isAlert: wsWidget.isAlert
        WorkspaceMatrixWidget { id: wsWidget; active: fWsMatrix.shown; screen: win.screen; accentName: fWsMatrix.accentName; accentColor: fWsMatrix.accentColor }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../../components/radial/polarMath.mjs" as PM

Item {
    id: backdrop
    required property var root
    required property var win
    anchors.fill: parent

    component Mono: Text {
        color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.4
    }
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.52 * backdrop.root.apertureEased)
            MouseArea {
                anchors.fill: parent
                onClicked: Ui.radialOpen = false
            }
        }

        // Hardware-accelerated 64px calibration grid + intersection crosshairs (+) + edge horizon ticks
        Shape {
            visible: backdrop.root.showGrid && backdrop.root.apertureEased > 0.1
            anchors.fill: parent
            opacity: backdrop.root.apertureEased
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.08)
                strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.round(backdrop.win.width), h = Math.round(backdrop.win.height)
                        if (w <= 0 || h <= 0) return ""
                        const p = []
                        for (let x = 64; x < w; x += 64) p.push("M" + (x + 0.5) + ",24V" + (h - 24))
                        for (let y = 64; y < h; y += 64) p.push("M0," + (y + 0.5) + "H" + w)
                        return p.join("")
                    }
                }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, 0.22)
                strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.round(backdrop.win.width), h = Math.round(backdrop.win.height)
                        if (w <= 0 || h <= 0) return ""
                        const p = ["M0,22.5H" + w, "M0," + (h - 22.5) + "H" + w]
                        // Crosshairs (+) at every 128px grid intersection
                        for (let x = 128; x < w; x += 128) {
                            for (let y = 128; y < h; y += 128) {
                                p.push("M" + (x - 3.5) + "," + (y + 0.5) + "H" + (x + 4.5))
                                p.push("M" + (x + 0.5) + "," + (y - 3.5) + "V" + (y + 4.5))
                            }
                        }
                        // Edge vernier ticks along top & bottom calibration horizons
                        for (let x = 0; x <= w; x += 16) {
                            const maj = (x % 64 === 0)
                            p.push("M" + (x + 0.5) + ",22.5V" + (maj ? 15 : 19))
                            p.push("M" + (x + 0.5) + "," + (h - 22.5) + "V" + (h - (maj ? 15 : 19)))
                        }
                        return p.join("")
                    }
                }
            }
        }

        // Top Calibration Horizon Rail (HORIZON // 1PX  <->  SYS.DIAGNOSTIC)
        Item {
            visible: backdrop.root.showGrid && backdrop.root.apertureEased > 0.25
            opacity: backdrop.root.apertureEased
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 22
            Row {
                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Mono { text: "HORIZON // 1PX"; color: Theme.signal }
                Mono { text: "ORBITAL DIAL // CHAM-20"; color: Theme.textSecondary }
                Mono { text: "XP:0000 .. XP:" + Math.round(backdrop.win.width); color: Theme.muted; font.weight: Font.Medium }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Mono { text: "SYS.DIAGNOSTIC"; color: Theme.nominal }
                Mono { text: "SCALE " + Math.round(backdrop.root.dialScale * 100) + "% · STROKE " + backdrop.root.strokeWidth.toFixed(1) + "PX · VIS360:" + (backdrop.root.vis360 ? "ON" : "OFF"); color: Theme.muted; font.weight: Font.Medium }
            }
        }

        // Bottom Calibration Horizon Rail (Active Slide Actuator + Quick SYS.CFG Toggle)
        Item {
            visible: backdrop.root.showGrid && backdrop.root.apertureEased > 0.25
            opacity: backdrop.root.apertureEased
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 22
            Row {
                anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Mono { text: "0" + (backdrop.root.activeQuadrant + 1) + " // SLIDE_ACTUATOR"; color: Theme.signal }
                Mono { text: "+" + Math.round(backdrop.root.actDislocPx) + "PX @ " + PM.quadrantMidDeg(backdrop.root.activeQuadrant) + "°"; color: Theme.textSecondary }
                Mono { text: "LAYOUT: " + Hypr.currentLayout.toUpperCase(); color: Theme.nominal }
            }
            Row {
                anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 10
                Mono { text: "SCROLL: SPIN · 1–6: RUN · SPACE: SWAP · TYPE: SEARCH · ESC: CLOSE"; color: Theme.muted; font.weight: Font.Medium }
                Rectangle {
                    width: cfgBtn.implicitWidth + 12; height: 16
                    color: cfgMa.containsMouse ? Theme.signal : Theme.surface
                    border.width: 1; border.color: Theme.signal
                    Mono { id: cfgBtn; anchors.centerIn: parent; text: "⚙ DIAL CFG"; color: cfgMa.containsMouse ? Theme.base : Theme.signal }
                    MouseArea { id: cfgMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { Ui.settingsTab = "radial"; Ui.settingsOpen = !Ui.settingsOpen } }
                }
            }
        }

}

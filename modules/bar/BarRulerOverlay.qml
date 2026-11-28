pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell.Hyprland
import qs.services
import qs.components

Item {
    id: rulerBar
    required property var barWin
    visible: rulerBar.barWin.isRuler
    anchors.fill: parent
    readonly property var mon: rulerBar.barWin.screen ? Hyprland.monitorFor(rulerBar.barWin.screen) : null
        Rectangle { anchors.fill: parent; color: Theme.hudScrim }

        // Continuous 1px top hairline + vernier calibration ticks + corner L-brackets
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.hudHairline
                strokeWidth: 1
                PathSvg {
                    path: {
                        const w = Math.round(rulerBar.width)
                        const h = Math.round(rulerBar.height)
                        if (w <= 0 || h <= 0) return ""
                        const parts = ["M0,0.5H" + w]
                        for (let x = 0; x <= w; x += 16) {
                            const major = (x % 64 === 0)
                            parts.push("M" + (x + 0.5) + ",0.5V" + (major ? 6 : 3))
                        }
                        // Left & right corner L-brackets
                        parts.push("M4.5," + (h - 9) + "V" + (h - 2.5) + "H13")
                        parts.push("M" + (w - 13) + "," + (h - 2.5) + "H" + (w - 4.5) + "V" + (h - 9))
                        return parts.join("")
                    }
                }
            }
        }

        // Left: HORIZON // 1PX
        Row {
            anchors.left: parent.left; anchors.leftMargin: 16
            anchors.bottom: parent.bottom; anchors.bottomMargin: 3
            spacing: 10
            Text { text: "HORIZON // 1PX"; color: Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7 }
            Text { text: (rulerBar.barWin.screen ? rulerBar.barWin.screen.name : "OUT") + "  ·  " + Math.round(rulerBar.barWin.width) + "×" + Math.round(rulerBar.barWin.height); color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs }
        }

        // Center: compact pill inheriting top bar's chamfer / radius
        AdaptiveContainer {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            barId: "top"
            edge: "bottom"
            width: rulerCtr.implicitWidth + 18
            height: 16
            radius: Math.min(inh("cornerRadius", 4), 8)
            chamfer: Math.min(inh("chamferSize", 0), 5)
            panelOpacity: 0.78
            Row {
                id: rulerCtr
                anchors.centerIn: parent
                spacing: 8
                Text { text: (ShellState.bar("top").shape || "islands").toUpperCase(); color: Theme.textSecondary; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { text: "//"; color: Theme.signal; font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                Text { text: "WS " + (rulerBar.mon && rulerBar.mon.activeWorkspace ? rulerBar.mon.activeWorkspace.id : 1); color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
            }
        }

        // Right: SYS.DIAGNOSTIC + live XP / Y coordinates
        Row {
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.bottom: parent.bottom; anchors.bottomMargin: 3
            spacing: 10
            Text {
                text: NetworkService.connected ? "SYS.DIAGNOSTIC" : "[!] NET // OFFLINE"
                color: NetworkService.connected ? Theme.nominal : Theme.warning
                font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold; font.letterSpacing: 0.7
            }
            Text {
                text: "XP " + (rulerBar.mon ? Math.round(rulerBar.mon.x) : 0) + " / Y " + Math.round(rulerBar.barWin.height)
                color: Theme.hudMuted; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeXs
            }
        }
    }

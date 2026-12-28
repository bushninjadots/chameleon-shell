pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import "../stash/StashPlacement.js" as Placement
import "../../components/FileUrl.js" as FileUrl
import qs.components

// PinnedSnipHost — Up to 4 floating, draggable, zoomable, opacity-adjustable pinned screenshot snips.
Scope {
    id: root

    Variants {
        model: Ui.pinnedSnips
        PanelWindow {
            id: snipWin
            required property var modelData
            readonly property int snipIdx: Math.max(0, (Ui.pinnedSnips || []).indexOf(snipWin.modelData))

            readonly property var screenNow: {
                const m = Hyprland.focusedMonitor
                return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
            }
            readonly property var at: modelData.at || null            // pinned from a preview: where, and how big, it was taken
            property bool landed: !at                                 // its ink is still on the way
            Timer {     // under the ink's layer first
                interval: 50; running: !snipWin.landed
                onTriggered: InkFlight.fly({ screen: snipWin.at.screen, from: snipWin.at.from, to: snipWin.at.rect, ms: 560, face: Placement.fileFace(snipWin.modelData.path),
                                             radTo: Theme.corner(8), done: () => { snipWin.landed = true } })
            }
            screen: at ? (Quickshell.screens.find(s => s.name === at.screen) || screenNow) : screenNow
            visible: true
            anchors { top: true; left: true }
            exclusionMode: at ? ExclusionMode.Ignore : ExclusionMode.Normal
            margins.left: at ? Math.max(0, at.rect.x - (implicitWidth - at.rect.width) / 2) : 48 + (snipIdx % 4) * 32
            margins.top: at ? Math.max(0, at.rect.y - (implicitHeight - at.rect.height) / 2) : ShellState.topBarReservedHeight + 28 + (snipIdx % 4) * 32
            color: "transparent"
            WlrLayershell.namespace: "chameleon-snip"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            property real zoomFactor: 1.0
            property real snipOpacity: 1.0
            readonly property real baseW: at ? at.rect.width : img.implicitWidth > 0 ? Math.min(520, Math.max(180, img.implicitWidth)) : 320
            readonly property real baseH: at ? at.rect.height : (img.implicitWidth > 0 && img.implicitHeight > 0) ? (baseW * img.implicitHeight / img.implicitWidth) : 200
            implicitWidth: Math.max(160, Math.min(screen.width - 48, Math.round(baseW * zoomFactor)))
            implicitHeight: Math.max(110, Math.min(screen.height - 64, Math.round(baseH * zoomFactor)))

            Item {
                anchors.fill: parent
                opacity: snipWin.landed ? snipWin.snipOpacity : 0
                HoverHandler { id: cardHov }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.corner(8)
                    clip: true
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.94)
                    border.width: cardHov.hovered ? 1.5 : 1
                    border.color: cardHov.hovered ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.22)

                    Image {
                        id: img
                        anchors.fill: parent
                        anchors.margins: 2
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        cache: false
                        source: FileUrl.of(snipWin.modelData.path)
                    }

                    MouseArea {
                        id: dragMa
                        anchors.fill: parent
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real sx: 0
                        property real sy: 0
                        onPressed: m => { const p = mapToGlobal(m.x, m.y); sx = p.x; sy = p.y }
                        onPositionChanged: m => {
                            if (!pressed) return
                            const p = mapToGlobal(m.x, m.y)
                            const dx = p.x - sx, dy = p.y - sy
                            sx = p.x; sy = p.y
                            snipWin.margins.left = Math.max(8, Math.min(snipWin.screen.width - snipWin.width - 8, snipWin.margins.left + dx))
                            snipWin.margins.top = Math.max(8, Math.min(snipWin.screen.height - snipWin.height - 8, snipWin.margins.top + dy))
                        }
                        onWheel: w => {
                            const dir = w.angleDelta.y > 0 ? 1 : -1
                            if (w.modifiers & Qt.ShiftModifier) {
                                snipWin.snipOpacity = Math.max(0.3, Math.min(1.0, snipWin.snipOpacity + dir * 0.08))
                            } else {
                                snipWin.zoomFactor = Math.max(0.35, Math.min(2.5, snipWin.zoomFactor + dir * 0.1))
                            }
                        }
                    }

                    Rectangle {
                        visible: cardHov.hovered || toolHov.hovered
                        anchors { top: parent.top; left: parent.left; right: parent.right; margins: 6 }
                        height: 26; radius: Theme.corner(6)
                        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.88)
                        border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.18)
                        HoverHandler { id: toolHov }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                            spacing: 6
                            LineIcon { name: "pin"; width: 10; height: 10; color: Theme.signal }
                            Text {
                                text: Math.round(snipWin.zoomFactor * 100) + "% · " + Math.round(snipWin.snipOpacity * 100) + "%"
                                color: Theme.textSecondary
                                font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: rLbl.implicitWidth + 10; height: 19; radius: Theme.corner(4)
                                color: rMa.containsMouse ? Theme.surface : "transparent"
                                Text { id: rLbl; anchors.centerIn: parent; text: "1:1"; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                                MouseArea { id: rMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Reset zoom"); onClicked: { snipWin.zoomFactor = 1.0; snipWin.snipOpacity = 1.0 } }
                            }
                            Rectangle {
                                width: cLbl.implicitWidth + 10; height: 19; radius: Theme.corner(4)
                                color: cMa.containsMouse ? Theme.surface : "transparent"
                                Text { id: cLbl; anchors.centerIn: parent; text: qsTr("COPY"); color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                                MouseArea { id: cMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Copy picture"); onClicked: { Quickshell.execDetached([Quickshell.shellDir + "/tools/copy-image.sh", snipWin.modelData.path]); InputWatchService.osdRequested("COPY", 1, true, qsTr("PICTURE")) } }
                            }
                            Rectangle {
                                width: 19; height: 19; radius: Theme.corner(4)
                                color: xMa.containsMouse ? Theme.signal : "transparent"
                                LineIcon { anchors.centerIn: parent; name: "close"; width: 9; height: 9; color: xMa.containsMouse ? Theme.base : Theme.textSecondary }
                                MouseArea { id: xMa; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Unpin snip"); onClicked: Ui.unpinSnip(snipWin.modelData.id) }
                            }
                        }
                    }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "AltTabLogic.js" as ATL

// AltTabSwitcher — Fast MRU visual Alt+Tab window rail with live ScreencopyView previews.
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: Ui.altTabOpen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-alttab"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property bool currentWsOnly: false
    property int currentIndex: 0
    property int _stepSeqSeen: Ui.altTabStepSeq
    readonly property int activeWsId: Hypr.activeWorkspace && typeof Hypr.activeWorkspace.id === "number" ? Hypr.activeWorkspace.id : 0
    readonly property var windows: ATL.buildList(Hypr.clients, activeWsId, currentWsOnly)

    Component.onCompleted: {
        Hypr.windowUsers += 1
        Hypr.refreshWindows()
        resetSelection()
        Qt.callLater(() => scope.forceActiveFocus())
    }
    Component.onDestruction: Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1)

    onWindowsChanged: {
        if (!windows.length) currentIndex = -1
        else if (currentIndex < 0 || currentIndex >= windows.length) currentIndex = ATL.initialIndex(windows.length)
        if (currentIndex >= 0) rail.positionViewAtIndex(currentIndex, ListView.Contain)
    }

    Connections {
        target: Ui
        function onAltTabStepSeqChanged() {
            if (Ui.altTabStepSeq === win._stepSeqSeen) return
            win._stepSeqSeen = Ui.altTabStepSeq
            win.step(Ui.altTabStepDir || 1)
        }
    }

    function resetSelection() {
        currentIndex = ATL.initialIndex(windows.length)
        if (currentIndex >= 0) rail.positionViewAtIndex(currentIndex, ListView.Contain)
    }

    function step(delta) {
        if (!windows.length) return
        currentIndex = ATL.nextIndex(currentIndex, delta, windows.length)
        rail.positionViewAtIndex(currentIndex, ListView.Contain)
    }

    function activate(idx) {
        const target = windows[idx >= 0 ? idx : currentIndex]
        Ui.altTabOpen = false
        if (!target || !target.address) return
        const addr = "address:" + target.address
        if (Hypr.lua) Hyprland.dispatch("hl.dsp.focus({ window = " + JSON.stringify(addr) + " })")
        else Hyprland.dispatch("focuswindow " + addr)
    }

    function closeHighlighted() {
        const target = windows[currentIndex]
        if (!target || !target.address) return
        Hypr.closeWindow(target.address)
    }

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: Ui.altTabOpen = false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.36)
        MouseArea { anchors.fill: parent; onClicked: Ui.altTabOpen = false }
    }

    FocusScope {
        id: scope
        anchors.centerIn: parent
        width: Math.min(win.width - 56, Math.max(380, win.windows.length * 214 + 26))
        height: Math.min(win.height - 80, contentCol.implicitHeight + 24)

        Keys.onPressed: e => {
            if (e.key === Qt.Key_Escape) { Ui.altTabOpen = false; e.accepted = true; return }
            if (e.key === Qt.Key_Tab) { win.step((e.modifiers & Qt.ShiftModifier) ? -1 : 1); e.accepted = true; return }
            if (e.key === Qt.Key_Backtab) { win.step(-1); e.accepted = true; return }
            if (e.key === Qt.Key_Right || e.key === Qt.Key_L) { win.step(1); e.accepted = true; return }
            if (e.key === Qt.Key_Left || e.key === Qt.Key_H) { win.step(-1); e.accepted = true; return }
            if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) { win.activate(win.currentIndex); e.accepted = true; return }
            if (e.key === Qt.Key_W) { win.currentWsOnly = !win.currentWsOnly; win.resetSelection(); e.accepted = true; return }
            if (e.key === Qt.Key_Q || e.key === Qt.Key_Delete) { win.closeHighlighted(); e.accepted = true; return }
        }

        AdaptiveContainer {
            anchors.fill: parent
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(12)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.86)
            borderMode: "hairline"

            Loader {
                anchors.fill: parent; z: -1
                Component.onCompleted: setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false, silkOpacity: 0.18, showAmbientOrb: false })
                onLoaded: if (item) item.shown = Qt.binding(() => win.visible)
            }
            PointerInkLayer { anchors.fill: parent; z: 40; active: win.visible }

            ColumnLayout {
                id: contentCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    LineIcon { name: "panels"; width: 13; height: 13; color: Theme.signal }
                    Text { text: qsTr("WINDOW SWITCHER"); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeSm; weight: Font.Bold; letterSpacing: 0.7 } }
                    Text { text: win.windows.length + " " + (win.currentWsOnly ? qsTr("ON WS %1").arg(win.activeWsId || "?") : qsTr("OPEN")); color: Theme.muted; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs } }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: wsLbl.implicitWidth + 14; height: 22; radius: Theme.corner(5)
                        color: win.currentWsOnly ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.2) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
                        border.width: 1; border.color: win.currentWsOnly ? Theme.signal : Theme.hairline
                        Text { id: wsLbl; anchors.centerIn: parent; text: win.currentWsOnly ? qsTr("THIS WS") : qsTr("ALL WS"); color: win.currentWsOnly ? Theme.signal : Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: win.currentWsOnly ? qsTr("Show all workspaces") : qsTr("Show current workspace only"); onClicked: { win.currentWsOnly = !win.currentWsOnly; win.resetSelection() } }
                    }
                }

                Item {
                    visible: win.windows.length === 0
                    Layout.fillWidth: true; Layout.preferredHeight: 110
                    Text { anchors.centerIn: parent; text: qsTr("NO MAPPED WINDOWS"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.Bold } }
                }

                ListView {
                    id: rail
                    visible: win.windows.length > 0
                    Layout.fillWidth: true; Layout.preferredHeight: 162
                    orientation: ListView.Horizontal
                    spacing: 10
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.windows

                    delegate: Item {
                        id: cardItem
                        required property var modelData
                        required property int index
                        readonly property bool sel: index === win.currentIndex
                        readonly property var appEntry: AppCatalog.entryForClass(modelData.cls)
                        readonly property var toplevel: Hyprland.toplevels.values.find(t => t.address === modelData.address || ("0x" + t.address) === modelData.address) || null
                        readonly property bool hasShot: Boolean(shotLoader.item && shotLoader.item.hasContent)
                        width: 204; height: 158

                        Rectangle {
                            anchors.fill: parent; radius: Theme.corner(9)
                            color: cardItem.sel ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.56)
                            border.width: cardItem.sel ? 1.5 : 1
                            border.color: cardItem.sel ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, cardMa.containsMouse ? 0.28 : 0.14)
                            InkPointerReaction { radius: parent.radius; showRail: false }

                            Item {
                                id: previewBox
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6 }
                                height: 108; clip: true

                                Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8) }
                                Loader {
                                    id: shotLoader
                                    anchors.fill: parent; anchors.margins: 1
                                    active: win.visible && Boolean(cardItem.toplevel && cardItem.toplevel.wayland)
                                    sourceComponent: ScreencopyView {
                                        captureSource: cardItem.toplevel ? cardItem.toplevel.wayland : null
                                        live: false
                                        constraintSize: Qt.size(190, 106)
                                        opacity: hasContent ? 1 : 0
                                    }
                                }
                                AppIcon { anchors.centerIn: parent; visible: !cardItem.hasShot; size: 38; entry: cardItem.appEntry }
                                Rectangle {
                                    anchors { top: parent.top; left: parent.left; margins: 4 }
                                    width: badgeT.implicitWidth + 10; height: 18; radius: Theme.corner(4)
                                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.84)
                                    border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                                    Text { id: badgeT; anchors.centerIn: parent; textFormat: Text.PlainText; text: "WS " + cardItem.modelData.wsName; color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                                }
                            }

                            RowLayout {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 8 }
                                spacing: 6
                                AppIcon { size: 16; entry: cardItem.appEntry }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 0
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: cardItem.modelData.title; color: cardItem.sel ? Theme.text : Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: cardItem.modelData.cls; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs } }
                                }
                            }

                            CornerBrackets {
                                visible: cardItem.sel
                                anchors.fill: parent
                                anchors.margins: -2
                                bracketSize: 10
                                strokeWidth: 1.8
                                chamfer: 0
                                color: Theme.signal
                            }

                            MouseArea {
                                id: cardMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                Accessible.role: Accessible.Button; Accessible.name: qsTr("Switch to window %1").arg(cardItem.index + 1)
                                onEntered: win.currentIndex = cardItem.index
                                onClicked: win.activate(cardItem.index)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: qsTr("TAB / ←→ CYCLE · ⏎ FOCUS · W WORKSPACE · Q CLOSE · ESC CANCEL")
                    color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs }
                }
            }
        }
    }
}

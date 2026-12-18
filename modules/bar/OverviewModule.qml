import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.island
import "../overview/OverviewMath.js" as OM

// Five compact workspace cells (this monitor's workspaces, padded with free ids; open app icons) or ten pins in the
// notch, plus an overview toggle. The current workspace is always Theme.signal; the others keep a hue-stepped tint.
Module {
    id: root
    readonly property var monitor: bar && bar.screen ? Hyprland.monitorFor(bar.screen) : null
    readonly property int wsId: root.monitor && root.monitor.activeWorkspace ? root.monitor.activeWorkspace.id
        : Hypr.activeWorkspace ? Hypr.activeWorkspace.id : -1
    readonly property var ov: (ShellState.layout.moduleOverrides || {})[moduleKey] || ({})
    readonly property string overviewStyle: root.ov.style === "strip" ? "strip" : "pins"
    readonly property string notchStyle: root.ov.notchStyle === "pins" ? "pins" : "cells"
    readonly property bool pinsMode: root.notchStyle === "pins"
    readonly property bool open: popupHost.open
    readonly property var cellSlots: OM.monitorSlots(OM.wsEntries(Hyprland.workspaces.values), root.monitor ? root.monitor.id : -1, root.wsId, 5)
    readonly property real effH: root.notchMaxH > 0 ? Math.max(14, Math.min(24, Math.floor(root.notchMaxH))) : 24
    readonly property real trimY: Math.max(2, Math.ceil((24 - root.effH) / 2))
    implicitWidth: strip.implicitWidth
    implicitHeight: root.notchMaxH > 0 ? root.effH : strip.implicitHeight

    WindowFeedHold { when: root.bar !== null && root.visible && !root.pinsMode }

    readonly property var wsAppMap: {
        const map = ({})
        const best = ({})
        const list = Hypr.clients || []
        for (let i = 0; i < list.length; i++) {
            const c = list[i]
            if (!c || c.mapped === false || !c.workspace) continue
            const id = Number(c.workspace.id)
            if (!(id > 0)) continue
            const cls = String(c["class"] || c.initialClass || "")
            if (!cls) continue
            const fh = Number(c.focusHistoryID)
            const score = isFinite(fh) ? fh : 999999
            if (best[id] === undefined || score < best[id]) {
                best[id] = score
                map[id] = cls
            }
        }
        return map
    }

    function wsTint(id) {
        const base = root.accentColor
        const h0 = base.hslHue >= 0 ? base.hslHue : 0.04
        const s0 = Math.max(0.30, Math.min(0.68, base.hslSaturation > 0.05 ? base.hslSaturation : 0.42))
        const l0 = Theme.isLight ? Math.max(0.30, Math.min(0.42, base.hslLightness)) : Math.max(0.56, Math.min(0.74, base.hslLightness))   // dark ticks on a light bar
        const offsets = [0.0, 0.075, -0.075, 0.15, -0.15, 0.225, -0.225, 0.30, -0.30, 0.375]
        const step = offsets[(Math.max(1, id) - 1) % offsets.length]
        const h = ((h0 + step) % 1.0 + 1.0) % 1.0
        return Qt.hsla(h, s0, l0, 1.0)
    }

    function wsOccupied(id) {
        if (root.wsAppMap[id]) return true
        return (Hyprland.workspaces.values || []).some(w => w.id === id && w.toplevels
            && w.toplevels.values && w.toplevels.values.length > 0)
    }
    function selectWorkspace(id) {
        if (id === root.wsId) root.openPanel()
        else Hypr.focusWorkspace(id)
    }
    function openPanel() { popupHost.toggle() }

    IslandPopupHost { id: popupHost; module: root; pageKey: "overview"; popup: Qt.resolvedUrl("../island/OverviewPopup.qml") }

    Grid {
        id: strip
        anchors.centerIn: parent
        // One switcher at a time: the island carries its own strip while open.
        opacity: root.open ? 0 : 1
        enabled: !root.open
        columns: root.vertical ? 1 : 3
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: 5
        Item {
            id: switcherHost
            implicitWidth: root.pinsMode ? pinsGrid.implicitWidth : cellsGrid.implicitWidth
            implicitHeight: root.pinsMode ? pinsGrid.implicitHeight : cellsGrid.implicitHeight

            Grid {
                id: cellsGrid
                visible: !root.pinsMode
                columns: root.vertical ? 1 : 5
                spacing: 3
                Repeater {
                    model: 5
                    delegate: Item {
                        id: workspaceCell
                        required property int index
                        readonly property int workspaceId: root.cellSlots[workspaceCell.index] ? root.cellSlots[workspaceCell.index].id : workspaceCell.index + 1
                        readonly property bool current: workspaceCell.workspaceId === root.wsId
                        readonly property bool occupied: root.wsOccupied(workspaceCell.workspaceId)
                        readonly property color tint: workspaceCell.current ? Theme.signal : root.wsTint(workspaceCell.workspaceId)
                        readonly property string appId: root.wsAppMap[workspaceCell.workspaceId] || ""
                        readonly property var appEntry: workspaceCell.appId !== "" ? AppCatalog.entryFor(workspaceCell.appId) : null
                        readonly property bool hasAppIcon: AppCatalog.iconForEntry(workspaceCell.appEntry) !== ""
                        width: 24
                        height: 24
                        activeFocusOnTab: !Ui.editMode && !root.pinsMode
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Workspace %1%2").arg(workspaceCell.workspaceId).arg(workspaceCell.current ? qsTr(", current") : "")
                        Accessible.description: workspaceCell.current ? qsTr("Open the workspace overview") : qsTr("Switch to this workspace")
                        Accessible.onPressAction: root.selectWorkspace(workspaceCell.workspaceId)
                        Keys.onReturnPressed: root.selectWorkspace(workspaceCell.workspaceId)
                        Keys.onSpacePressed: root.selectWorkspace(workspaceCell.workspaceId)

                        Rectangle {
                            id: cellBg
                            anchors.fill: parent
                            anchors.topMargin: root.trimY
                            anchors.bottomMargin: root.trimY
                            radius: Math.min(root.wellRadius, 5)
                            color: workspaceCell.current
                                ? Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, cellMouse.containsMouse ? 0.24 : 0.16)
                                : (cellMouse.containsMouse || workspaceCell.activeFocus)
                                    ? Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.12)
                                : workspaceCell.occupied
                                    ? Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.07)
                                    : Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.03)
                            border.width: 1
                            border.color: (workspaceCell.current || workspaceCell.activeFocus) ? workspaceCell.tint
                                : cellMouse.containsMouse ? Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.65)
                                : workspaceCell.occupied ? Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.36)
                                : Qt.rgba(workspaceCell.tint.r, workspaceCell.tint.g, workspaceCell.tint.b, 0.16)
                            Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                            Behavior on border.color { ColorAnimation { duration: Theme.animMs(120) } }
                        }
                        AppIcon {
                            visible: workspaceCell.hasAppIcon
                            anchors.centerIn: cellBg
                            anchors.verticalCenterOffset: root.effH < 18 ? 0 : -1
                            appId: workspaceCell.appId
                            entry: workspaceCell.appEntry
                            size: root.effH < 18 ? 10 : 12
                            opacity: (workspaceCell.current || cellMouse.containsMouse) ? 1 : 0.85
                        }
                        Text {
                            visible: !workspaceCell.hasAppIcon
                            anchors.centerIn: cellBg
                            anchors.verticalCenterOffset: root.effH >= 18 && (workspaceCell.current || workspaceCell.occupied) ? -1 : 0
                            text: workspaceCell.workspaceId
                            color: workspaceCell.current ? workspaceCell.tint
                                : (cellMouse.containsMouse || workspaceCell.occupied) ? Theme.text : Theme.textSecondary
                            opacity: (workspaceCell.current || cellMouse.containsMouse) ? 1 : (workspaceCell.occupied ? 0.88 : 0.58)
                            font.family: Theme.fontMono
                            font.pixelSize: Theme.sizeSm
                            font.weight: workspaceCell.current ? Font.Bold : Font.DemiBold
                        }
                        Rectangle {
                            visible: workspaceCell.current || workspaceCell.occupied
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: cellBg.bottom
                            anchors.bottomMargin: root.effH < 18 ? 1 : 2
                            width: workspaceCell.current ? 12 : 6
                            height: root.effH < 18 ? 1.5 : 2
                            radius: 1
                            color: workspaceCell.tint
                            opacity: workspaceCell.current ? 1 : 0.72
                        }
                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            enabled: !Ui.editMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectWorkspace(workspaceCell.workspaceId)
                        }
                    }
                }
            }

            Grid {
                id: pinsGrid
                visible: root.pinsMode
                columns: root.vertical ? 1 : 10
                spacing: 2
                Repeater {
                    model: 10
                    delegate: Item {
                        id: pinCell
                        required property int index
                        readonly property int workspaceId: pinCell.index + 1
                        readonly property bool current: pinCell.workspaceId === root.wsId
                        readonly property bool occupied: root.wsOccupied(pinCell.workspaceId)
                        readonly property color tint: pinCell.current ? Theme.signal : root.wsTint(pinCell.workspaceId)
                        width: root.vertical ? 24 : 10
                        height: root.vertical ? 10 : 24
                        activeFocusOnTab: !Ui.editMode && root.pinsMode
                        Accessible.role: Accessible.Button
                        Accessible.name: qsTr("Workspace %1%2").arg(pinCell.workspaceId).arg(pinCell.current ? qsTr(", current") : "")
                        Accessible.description: pinCell.current ? qsTr("Open the workspace overview") : qsTr("Switch to this workspace")
                        Accessible.onPressAction: root.selectWorkspace(pinCell.workspaceId)
                        Keys.onReturnPressed: root.selectWorkspace(pinCell.workspaceId)
                        Keys.onSpacePressed: root.selectWorkspace(pinCell.workspaceId)

                        Rectangle {
                            visible: pinMouse.containsMouse || pinCell.activeFocus
                            anchors.fill: parent
                            anchors.topMargin: root.trimY
                            anchors.bottomMargin: root.trimY
                            radius: 3
                            color: Qt.rgba(pinCell.tint.r, pinCell.tint.g, pinCell.tint.b, 0.14)
                            border.width: pinCell.activeFocus ? 1 : 0
                            border.color: pinCell.tint
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: root.vertical ? (pinCell.current ? 14 : pinCell.occupied ? 12 : 8) : (pinCell.current ? 4 : 3)
                            height: root.vertical ? (pinCell.current ? 4 : 3) : Math.min(Math.max(6, root.effH - 4), pinCell.current ? 14 : pinCell.occupied ? 12 : 8)
                            radius: 1.5
                            color: pinCell.tint
                            opacity: pinCell.current ? 1 : pinCell.occupied ? 0.72 : (pinMouse.containsMouse ? 0.58 : Theme.isLight ? 0.45 : 0.26)
                            Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
                            Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
                        }
                        MouseArea {
                            id: pinMouse
                            anchors.fill: parent
                            enabled: !Ui.editMode
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectWorkspace(pinCell.workspaceId)
                        }
                    }
                }
            }
        }
        Rectangle {
            width: root.vertical ? 12 : 1
            height: root.vertical ? 1 : 12
            color: Theme.hairline
            opacity: 0.6
        }
        // visible overview affordance: four dots
        Item {
            id: overviewBtn
            width: 22; height: 24
            activeFocusOnTab: !Ui.editMode
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Open workspace overview")
            Accessible.onPressAction: root.openPanel()
            Keys.onReturnPressed: root.openPanel()
            Keys.onSpacePressed: root.openPanel()
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: root.trimY
                anchors.bottomMargin: root.trimY
                radius: Math.min(root.wellRadius, 5)
                visible: !root.unframed
                color: root.open
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.18)
                    : (overviewMouse.containsMouse || overviewBtn.activeFocus) ? Theme.elevated : "transparent"
                border.width: (root.open || overviewMouse.containsMouse || overviewBtn.activeFocus) ? 1 : 0
                border.color: (root.open || overviewBtn.activeFocus) ? root.accentColor : Theme.hairline
                Behavior on color { ColorAnimation { duration: Theme.animMs(120) } }
            }
            Grid {
                anchors.centerIn: parent
                columns: 2; spacing: 2
                Repeater {
                    model: 4
                    Rectangle {
                        width: 3; height: 3; radius: 1
                        color: (root.open || overviewBtn.activeFocus) ? root.accentColor
                            : overviewMouse.containsMouse ? Theme.text : Theme.textSecondary
                    }
                }
            }
            MouseArea {
                id: overviewMouse
                anchors.fill: parent
                enabled: !Ui.editMode
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openPanel()
            }
        }
    }
    // one workspace per notch / 60 px of touchpad travel; up = previous, like WorkspacesModule and Super+wheel
    WheelStepper {
        enabled: !Ui.editMode && !root.open
        pxPerStep: 60
        onStepped: dir => Hypr.focusWorkspace(dir > 0 ? "e-1" : "e+1")
    }
}

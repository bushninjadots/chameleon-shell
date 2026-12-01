pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "ControlCenterLayout.js" as LayoutMath

// BentoSlab — the 3-Bay Cockpit Slab chassis shared by BentoControlCenter and offscreen tests.
AdaptiveContainer {
    id: root
    required property var panel
    required property var views

    readonly property real slabHeight: Math.min(root.panel.maxH, Math.max(360, col.implicitHeight + 22))
    readonly property alias bay0: bay0
    readonly property alias bay1: bay1
    readonly property alias bay2: bay2

    chassisProfile: "panel"
    barId: root.panel.bar.barId
    width: root.panel.panelW
    height: root.slabHeight
    radius: Math.min(inh("cornerRadius", 8), 8)
    chamfer: Math.min(inh("chamferSize", 0), 18)
    corners: root.panel.centerAnchored && root.panel.cockpit ? ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } }) : null
    prismRim: root.panel.bar.prismRimOn
    prismBevel: root.panel.bar.prismRimOn
    prismGlint: root.panel.glintValue
    prismWindowOrigin: root.panel.prismOrigin
    focus: true

    function findCardControl(propName) {
        const list = [bay0, bay1, bay2]
        for (let i = 0; i < list.length; i++) {
            const found = list[i].findControl(propName)
            if (found) return found
        }
        return null
    }

    function pageItem(n) {
        const list = [bay0, bay1, bay2]
        return list[root.panel.drillBayIndex] ? list[root.panel.drillBayIndex].pageItem(n) : null
    }

    function dropTargetAt(pt) {
        const list = [bay0, bay1, bay2]
        for (let i = 0; i < list.length; i++) {
            const local = root.mapToItem(list[i], pt.x, pt.y)
            if (local.x >= -6 && local.x <= list[i].width + 6 && local.y >= -12 && local.y <= list[i].height + 12) {
                return { bay: i, index: list[i].slotAtY(local.y) }
            }
        }
        return { bay: -1, index: 0 }
    }

    Keys.onEscapePressed: root.panel.back()
    Keys.onPressed: e => { if (root.panel.handleKey(e.text)) e.accepted = true }

    ColumnLayout {
        id: col
        x: 11; y: 11; width: parent.width - 22
        spacing: 7

        RowLayout {
            spacing: 8
            Layout.fillWidth: true
            BentoLabel { text: "SYSTEM // CONTROL"; font.pixelSize: Theme.sizeMd }
            Rectangle {
                implicitWidth: editLbl.implicitWidth + 10; implicitHeight: 18; radius: 3
                color: root.panel.editLayout ? Theme.elevated : Theme.surface
                border.width: 1; border.color: root.panel.editLayout ? Theme.signal : Theme.hairline
                BentoLabel { id: editLbl; anchors.centerIn: parent; text: ":: EDIT LAYOUT"; font.pixelSize: Theme.sizeXs; color: root.panel.editLayout ? Theme.signal : Theme.textSecondary }
                PanelAction { anchors.fill: parent; label: qsTr("Toggle edit layout"); cursorShape: Qt.PointingHandCursor; onActivated: { root.panel.editLayout = !root.panel.editLayout; if (root.panel.editLayout) root.panel.bar.openBento("home") } }
            }
            Rectangle {
                visible: root.panel.editLayout
                implicitWidth: rstLbl.implicitWidth + 10; implicitHeight: 18; radius: 3
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                BentoLabel { id: rstLbl; anchors.centerIn: parent; text: "RESET"; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                PanelAction { anchors.fill: parent; label: qsTr("Reset layout"); cursorShape: Qt.PointingHandCursor; onActivated: { ControlCenterService.resetLayout(); root.panel.changed() } }
            }
            Item { Layout.fillWidth: true }
            BentoLabel {
                text: "⏻"; color: Theme.textSecondary
                PanelAction { anchors { fill: parent; margins: -4 } label: qsTr("Power menu"); cursorShape: Qt.PointingHandCursor; onActivated: { Ui.powerOpen = true; root.panel.bar.bentoView = "" } }
            }
            BentoLabel {
                text: "×"; color: Theme.textSecondary
                PanelAction { anchors { fill: parent; margins: -4 } label: qsTr("Close"); cursorShape: Qt.PointingHandCursor; onActivated: root.panel.requestClose() }
            }
        }

        Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }

        GridLayout {
            id: baysGrid
            columns: root.panel.twoCol ? 2 : 3
            columnSpacing: 10
            rowSpacing: 8
            Layout.fillWidth: true
            readonly property real bayH: Math.min(root.panel.maxH - 76, Math.max(308, bay0.desiredHeight, bay1.desiredHeight, bay2.desiredHeight))

            BentoBay {
                id: bay0; panel: root.panel; bayIndex: 0; views: root.views; showLeftDivider: false
                Layout.preferredWidth: root.panel.twoCol ? (col.width - 286) : 238
                Layout.preferredHeight: root.panel.twoCol ? (baysGrid.bayH / 2 - 4) : baysGrid.bayH
            }
            BentoBay {
                id: bay1; panel: root.panel; bayIndex: 1; views: root.views; showLeftDivider: !root.panel.twoCol
                Layout.fillWidth: !root.panel.twoCol
                Layout.preferredWidth: root.panel.twoCol ? (col.width - 286) : 272
                Layout.preferredHeight: root.panel.twoCol ? (baysGrid.bayH / 2 - 4) : baysGrid.bayH
                Layout.row: root.panel.twoCol ? 1 : 0; Layout.column: root.panel.twoCol ? 0 : 1
            }
            BentoBay {
                id: bay2; panel: root.panel; bayIndex: 2; views: root.views; showLeftDivider: true
                Layout.preferredWidth: 266
                Layout.preferredHeight: baysGrid.bayH
                Layout.row: 0; Layout.column: root.panel.twoCol ? 1 : 2
                Layout.rowSpan: root.panel.twoCol ? 2 : 1
            }
        }

        RowLayout {
            visible: root.panel.editLayout && ControlCenterService.hidden.length > 0
            spacing: 6
            Layout.fillWidth: true
            BentoLabel { text: "HIDDEN:"; font.pixelSize: Theme.sizeXs; color: Theme.muted }
            Repeater {
                model: ControlCenterService.hidden
                Rectangle {
                    id: addChip
                    required property string modelData
                    implicitWidth: addLbl.implicitWidth + 10; implicitHeight: 18; radius: 3
                    color: Theme.surface; border.width: 1; border.color: Theme.hairline
                    BentoLabel { id: addLbl; anchors.centerIn: parent; text: "+ " + (LayoutMath.CARD_META[addChip.modelData]?.short || addChip.modelData.toUpperCase()); font.pixelSize: Theme.sizeXs; color: Theme.nominal }
                    PanelAction { anchors.fill: parent; label: qsTr("Show %1").arg(addChip.modelData); cursorShape: Qt.PointingHandCursor; onActivated: { ControlCenterService.showCard(addChip.modelData); root.panel.changed() } }
                }
            }
            Item { Layout.fillWidth: true }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.panel.dragCardId !== ""
        Rectangle {
            x: Math.max(8, Math.min(root.width - width - 8, root.panel.dragX - width / 2))
            y: Math.max(8, Math.min(root.height - height - 8, root.panel.dragY - 12))
            width: 150; height: 24; radius: 3
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.92)
            border.width: 1; border.color: Theme.signal
            BentoLabel {
                anchors.centerIn: parent
                text: ":: " + (LayoutMath.CARD_META[root.panel.dragCardId]?.title || root.panel.dragCardId.toUpperCase())
                font.pixelSize: Theme.sizeXs; color: Theme.signal
            }
        }
    }
}

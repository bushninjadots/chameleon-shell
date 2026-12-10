pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bento.cards
import "ControlCenterLayout.js" as LayoutMath

// BentoSlab — the 3-Bay Cockpit Slab chassis shared by BentoControlCenter and offscreen tests.
AdaptiveContainer {
    id: root
    required property var panel
    required property var views

    readonly property real slabHeight: Math.min(root.panel.maxH, Math.max(360, col.implicitHeight + 22))
    readonly property bool singleColumn: width < 540
    readonly property bool focusedMedia: root.panel.twoCol && root.panel.view === "media"
    readonly property alias bay0: bay0
    readonly property alias bay1: bay1
    readonly property alias bay2: bay2
    property var resetSnapshot: null

    chassisProfile: "panel"
    barId: root.panel.bar.barId
    width: root.panel.panelW
    height: root.slabHeight
    radius: Math.min(inh("cornerRadius", 8), 8)
    chamfer: Math.min(inh("chamferSize", 0), 18)
    corners: root.panel.centerAnchored && root.panel.cockpit ? ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } }) : null
    prismRim: Boolean(root.panel.bar.prismRimOn && !root.panel.morph)
    prismBevel: Boolean(root.panel.bar.prismRimOn && !root.panel.morph)
    glassRefract: Boolean(root.panel.bar.prismRimOn && !root.panel.morph && fillMode === "glass")
    refractScreen: root.panel.bar.screen
    prismGlint: root.panel.glintValue
    prismWindowOrigin: root.panel.prismOrigin
    surfaceEffect: (root.panel.bar.dotEnabled && !root.panel.morph && (!root.panel.bar.dotSettings || root.panel.bar.dotSettings.dotFlip !== true)) ? slabDots : null
    Component {
        id: slabDots
        DotVisualizer {
            readonly property var pt: root.panel.dotPointer !== undefined ? root.panel.dotPointer : Qt.point(-1, -1)
            width: root.width
            height: root.height
            outline: root.pathFor(0)
            fromTop: Boolean(root.panel.opensUp)
            pointerX: pt.x >= 0 ? (pt.x - root.x) : -1; pointerY: pt.y >= 0 ? (pt.y - root.y) : -1
            pointerInside: pt.x >= root.x && pt.x < root.x + root.width && pt.y >= root.y && pt.y < root.y + root.height
            intensity: (root.panel.bar.dotSettings && root.panel.bar.dotSettings.dotIntensity !== undefined) ? root.panel.bar.dotSettings.dotIntensity : 0.65
            levels: AudioService.spectrum
            edgeInset: Math.max(2, 1 + (root.borderMode === "double-bevel" ? root.bevelInset : root.borderSize))
            maxLift: Math.min(18, Math.max(5, (root.panel.bar.barH || 30) * 0.6))
            sideFade: 0; sandbox: true
        }
    }
    focus: true
    Keys.onEscapePressed: root.panel.back()
    Keys.onPressed: e => { if (root.panel.handleKey(e.text)) e.accepted = true }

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

    function focusView(name, opener) {
        const bay = [bay0, bay1, bay2][root.panel.drillBayIndex]
        if (name === "home") {
            if (opener && opener.visible) opener.forceActiveFocus()
            else root.forceActiveFocus()
        } else if (bay) {
            viewport.contentY = Math.max(0, Math.min(baysGrid.implicitHeight - viewport.height, bay.y))
            bay.focusDetail()
        }
    }

    function focusLayoutCard(cardId) {
        const bays = [bay0, bay1, bay2]
        const bay = bays.find(item => item.focusCard(cardId))
        if (bay) revealBay(bay)
        else editModeAction.forceActiveFocus()
    }

    function revealBay(bay) {
        if (bay.y < viewport.contentY || bay.y >= viewport.contentY + viewport.height)
            viewport.contentY = Math.max(0, Math.min(baysGrid.implicitHeight - viewport.height, bay.y))
    }

    Connections {
        id: focusTracker
        target: root.Window.window
        function onActiveFocusItemChanged() {
            const focused = focusTracker.target?.activeFocusItem
            if (!focused || !viewport.interactive) return
            for (let item = focused; item; item = item.parent) {
                if (item !== baysGrid) continue
                const y = focused.mapToItem(baysGrid, 0, 0).y
                const offset = y < viewport.contentY ? y : Math.max(viewport.contentY, y + focused.height - viewport.height)
                viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, offset))
                break
            }
        }
    }

    Timer {
        interval: 32
        repeat: true
        running: root.panel.dragCardId !== ""
        onTriggered: {
            const point = root.mapToItem(viewport, root.panel.dragX, root.panel.dragY)
            if (point.x < 0 || point.x > viewport.width || point.y < 0 || point.y > viewport.height) return
            const step = point.y < 24 ? -9 : point.y > viewport.height - 24 ? 9 : 0
            const past = viewport.contentY
            viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, past + step))
            const bay = [bay0, bay1, bay2][root.panel.dropBay]
            const bayScrolled = bay && bay.scrollDrag(root.mapToItem(bay, root.panel.dragX, root.panel.dragY))
            if (viewport.contentY !== past || bayScrolled)
                root.panel.updateDrag(Qt.point(root.panel.dragX, root.panel.dragY))
        }
    }

    function dropTargetAt(pt) {
        const area = root.mapToItem(viewport, pt.x, pt.y)
        if (area.x < 0 || area.x > viewport.width || area.y < 0 || area.y > viewport.height)
            return { bay: -1, index: 0 }
        const list = [bay0, bay1, bay2]
        for (let i = 0; i < list.length; i++) {
            const local = root.mapToItem(list[i], pt.x, pt.y)
            if (local.x >= -6 && local.x <= list[i].width + 6 && local.y >= -12 && local.y <= list[i].height + 12) {
                return { bay: i, index: list[i].slotAtY(local.y) }
            }
        }
        return { bay: -1, index: 0 }
    }

    ColumnLayout {
        id: col
        x: 11; y: 11; width: parent.width - 22
        spacing: 7

        RowLayout {
            spacing: Theme.spaceMd
            Layout.fillWidth: true
            BentoLabel { text: "SYSTEM // CONTROL"; font.pixelSize: Theme.sizeMd }
            Rectangle {
                implicitWidth: editLbl.implicitWidth + 12; implicitHeight: 24; radius: Theme.radiusSm
                color: root.panel.editLayout ? Theme.elevated : Theme.surface
                border.width: 1; border.color: root.panel.editLayout ? Theme.signal : Theme.hairline
                BentoLabel { id: editLbl; anchors.centerIn: parent; text: root.panel.editLayout ? qsTr("DONE") : qsTr("EDIT LAYOUT"); font.pixelSize: Theme.sizeMd; color: root.panel.editLayout ? Theme.signalInk : Theme.textSecondary }
                PanelAction { id: editModeAction; anchors.fill: parent; label: root.panel.editLayout ? qsTr("Finish editing") : qsTr("Edit layout"); cursorShape: Qt.PointingHandCursor; onActivated: { root.panel.editLayout = !root.panel.editLayout; if (root.panel.editLayout) root.panel.bar.openBento("home") } }
            }
            Rectangle {
                visible: root.panel.editLayout
                implicitWidth: rstLbl.implicitWidth + 12; implicitHeight: 24; radius: Theme.radiusSm
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                BentoLabel { id: rstLbl; anchors.centerIn: parent; text: root.resetSnapshot ? qsTr("UNDO") : qsTr("RESET"); font.pixelSize: Theme.sizeMd; color: Theme.textSecondary }
                PanelAction {
                    anchors.fill: parent
                    label: root.resetSnapshot ? qsTr("Undo layout reset") : qsTr("Reset layout")
                    cursorShape: Qt.PointingHandCursor
                    onActivated: {
                        if (root.resetSnapshot) {
                            ControlCenterService.applyLayoutState(root.resetSnapshot)
                            root.resetSnapshot = null
                        } else {
                            root.resetSnapshot = LayoutMath.cloneState(ControlCenterService.bays, ControlCenterService.hidden)
                            ControlCenterService.resetLayout()
                        }
                        root.panel.changed()
                    }
                }
            }
            Rectangle {
                visible: root.panel.editLayout
                implicitWidth: brdLbl.implicitWidth + 12; implicitHeight: 24; radius: Theme.radiusSm
                color: Theme.surface; border.width: 1
                border.color: bordersAction.activeFocus ? Theme.signal : ControlCenterService.cardBorders ? Theme.nominal : Theme.hairline
                BentoLabel { id: brdLbl; anchors.centerIn: parent; text: qsTr("BORDERS"); font.pixelSize: Theme.sizeMd; color: ControlCenterService.cardBorders ? Theme.nominalInk : Theme.textSecondary }
                PanelAction {
                    id: bordersAction
                    anchors.fill: parent
                    label: ControlCenterService.cardBorders ? qsTr("Card borders on") : qsTr("Card borders off")
                    cursorShape: Qt.PointingHandCursor
                    onActivated: ControlCenterService.setCardBorders(!ControlCenterService.cardBorders)
                }
            }
            Item { Layout.fillWidth: true }
            BentoMediaButton {
                id: mediaAction
                visible: root.panel.twoCol && root.panel.view === "home"
                    && !root.panel.editLayout && !ControlCenterService.hidden.includes("media")
                label: qsTr("MEDIA ›")
                actionName: qsTr("Open full media controls")
                Layout.preferredHeight: 24
                onActivated: root.panel.openSubView("media", mediaAction.focusButton)
            }
            BentoLabel {
                text: "⏻"; color: Theme.textSecondary; font.pixelSize: Theme.sizeLg
                Layout.preferredWidth: 24; Layout.preferredHeight: 24
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                PanelAction { anchors.fill: parent; label: qsTr("Power menu"); cursorShape: Qt.PointingHandCursor; onActivated: { Ui.powerOpen = true; root.panel.bar.bentoView = "" } }
            }
            BentoLabel {
                text: "×"; color: Theme.textSecondary; font.pixelSize: Theme.sizeLg
                Layout.preferredWidth: 24; Layout.preferredHeight: 24
                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                PanelAction { anchors.fill: parent; label: qsTr("Close"); cursorShape: Qt.PointingHandCursor; onActivated: root.panel.requestClose() }
            }
        }

        Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }

        BentoLabel {
            visible: root.panel.editLayout
            Layout.fillWidth: true
            text: qsTr("Drag cards · Alt+arrows to move · Delete to hide")
            color: Theme.textSecondary
        }

        // profile set to FULL WIDTH: one banner across the whole slab, above the bays (lazy-loaded only when wide)
        Loader {
            id: wideProfileCard
            active: ControlCenterService.wideProfile && !root.focusedMedia
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: active && item ? item.implicitHeight : 0
            sourceComponent: Component { ProfileCard { panel: root.panel; wide: true } }
        }

        Flickable {
            id: viewport
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(baysGrid.implicitHeight, Math.max(60,
                root.panel.maxH - (root.panel.editLayout ? 90 : 64)
                    - (wideProfileCard.visible && wideProfileCard.item ? wideProfileCard.item.implicitHeight + col.spacing : 0)
                    - (hiddenCards.visible ? hiddenCards.implicitHeight + col.spacing : 0)))
            contentHeight: baysGrid.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                visible: viewport.interactive
                active: visible
            }

            GridLayout {
                id: baysGrid
                readonly property bool stacked: root.panel.twoCol && !root.singleColumn
                readonly property real firstHeight: Math.max(130, Math.min(325, bay0.desiredHeight))
                readonly property real secondHeight: Math.max(130, Math.min(210, bay1.desiredHeight))
                width: viewport.width - (viewport.interactive ? 5 : 0)
                columns: root.focusedMedia || root.singleColumn ? 1 : stacked ? 2 : 3
                columnSpacing: 10
                rowSpacing: Theme.spaceMd
                readonly property real bayH: Math.max(308, Math.min(430, Math.max(bay0.desiredHeight, bay1.desiredHeight, bay2.desiredHeight)))

                BentoBay {
                    id: bay0; panel: root.panel; bayIndex: 0; views: root.views; showLeftDivider: false
                    visible: !root.focusedMedia || isDrillBay
                    Layout.fillWidth: root.panel.twoCol
                    Layout.preferredWidth: baysGrid.stacked ? (baysGrid.width - 276) : 238
                    Layout.minimumWidth: 200   // the three bays shrink to the viewport instead of running under its edge
                    Layout.preferredHeight: root.focusedMedia ? 290 : root.panel.twoCol ? (root.singleColumn && showingSubView ? 290 : baysGrid.firstHeight) : baysGrid.bayH
                    Layout.row: root.singleColumn && !root.focusedMedia ? 1 : 0
                    Layout.column: 0
                }
                BentoBay {
                    id: bay1; panel: root.panel; bayIndex: 1; views: root.views; showLeftDivider: !root.panel.twoCol
                    visible: !root.focusedMedia || isDrillBay
                    Layout.fillWidth: true
                    Layout.preferredWidth: baysGrid.stacked ? (baysGrid.width - 276) : 272
                    Layout.minimumWidth: 200
                    Layout.preferredHeight: root.focusedMedia ? 290 : root.panel.twoCol ? (root.singleColumn && showingSubView ? 290 : baysGrid.secondHeight) : baysGrid.bayH
                    Layout.row: root.focusedMedia ? 0 : root.singleColumn ? 2 : root.panel.twoCol ? 1 : 0
                    Layout.column: root.panel.twoCol ? 0 : 1
                }
                BentoBay {
                    id: bay2; panel: root.panel; bayIndex: 2; views: root.views; showLeftDivider: !root.singleColumn && !root.focusedMedia
                    visible: !root.focusedMedia || isDrillBay
                    Layout.fillWidth: root.singleColumn || root.focusedMedia
                    Layout.preferredWidth: 266
                    Layout.minimumWidth: 220
                    Layout.preferredHeight: root.focusedMedia ? 290 : root.singleColumn ? Math.max(showingSubView ? 290 : 150, Math.min(380, desiredHeight))
                        : baysGrid.stacked ? baysGrid.firstHeight + baysGrid.secondHeight + baysGrid.rowSpacing : baysGrid.bayH
                    Layout.row: 0; Layout.column: root.singleColumn || root.focusedMedia ? 0 : baysGrid.stacked ? 1 : 2
                    Layout.rowSpan: baysGrid.stacked && !root.focusedMedia ? 2 : 1
                }
            }
        }

        Flow {
            id: hiddenCards
            visible: root.panel.editLayout && ControlCenterService.hidden.length > 0
            spacing: Theme.spaceSm
            Layout.fillWidth: true
            BentoLabel { text: "HIDDEN:"; font.pixelSize: Theme.sizeXs; color: Theme.muted }
            Repeater {
                model: ControlCenterService.hidden
                Rectangle {
                    id: addChip
                    required property string modelData
                    width: addLbl.implicitWidth + 12; height: 22; radius: Theme.radiusSm
                    color: Theme.surface; border.width: 1; border.color: Theme.hairline
                    BentoLabel { id: addLbl; anchors.centerIn: parent; text: "+ " + (LayoutMath.CARD_META[addChip.modelData]?.short || addChip.modelData.toUpperCase()); font.pixelSize: Theme.sizeMd; color: Theme.textSecondary }
                    PanelAction { anchors.fill: parent; label: qsTr("Show %1").arg(addChip.modelData); cursorShape: Qt.PointingHandCursor; onActivated: { ControlCenterService.showCard(addChip.modelData); root.panel.changed() } }
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        visible: root.panel.dragCardId !== ""
        Rectangle {
            x: Math.max(8, Math.min(root.width - width - 8, root.panel.dragX - width / 2))
            y: Math.max(8, Math.min(root.height - height - 8, root.panel.dragY - 12))
            width: 150; height: 24; radius: Theme.radiusSm
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.92)
            border.width: 1; border.color: Theme.signal
            BentoLabel {
                anchors.centerIn: parent
                text: ":: " + (LayoutMath.CARD_META[root.panel.dragCardId]?.title || root.panel.dragCardId.toUpperCase())
                font.pixelSize: Theme.sizeXs; color: Theme.signalInk
            }
        }
    }
}

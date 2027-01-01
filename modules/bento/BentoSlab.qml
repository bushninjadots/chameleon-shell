pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.bento.cards
import "../notes"
import "ControlCenterLayout.js" as LayoutMath

// BentoSlab — Inkform Bento Control Center chassis shared by BentoControlCenter and offscreen tests.
AdaptiveContainer {
    id: root
    required property var panel
    required property var views

    property bool showSystemDrawer: false
    readonly property bool monolithActive: ControlCenterService.style !== "grid" && !root.panel.editLayout
    readonly property bool wideBannerVisible: !root.monolithActive && (root.showSystemDrawer || (ControlCenterService.wideProfile && root.panel.editLayout)) && !root.focusedMedia
    readonly property real slabHeight: Math.min(root.panel.maxH, Math.max(360, col.implicitHeight + 24))
    readonly property bool singleColumn: width < 540
    readonly property bool focusedMedia: root.panel.twoCol && root.panel.view === "media"
    readonly property alias bay0: bay0
    readonly property alias bay1: bay1
    readonly property alias bay2: bay2
    readonly property alias inkTime: inkBg.time
    readonly property alias inkWallTex: inkBg.wallTex
    readonly property alias ptrInk: ptrInk
    property var resetSnapshot: null

    chassisProfile: "panel"
    barId: root.panel.bar.barId; onBar: true
    width: root.panel.panelW
    height: root.slabHeight
    radius: Math.min(inh("cornerRadius", 8), 8)
    chamfer: Math.min(inh("chamferSize", 0), 18)
    corners: !root.panel.detached && root.panel.centerAnchored && root.panel.cockpit ? ({ tl: { radius: 0, chamfer: 0 }, tr: { radius: 0, chamfer: 0 } }) : null
    prismRim: Boolean(root.panel.bar.prismRimOn && !root.panel.morph && !root.panel.detached)
    prismBevel: Boolean(root.panel.bar.prismRimOn && !root.panel.morph && !root.panel.detached)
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
    Keys.onPressed: e => {
        if (root.monolithActive && (e.modifiers & Qt.AltModifier)) {
            const idx = ["1", "2", "3", "4"].indexOf(e.text)
            if (idx >= 0) { monolith.setLens(monolith.lenses[idx].id, null); e.accepted = true; return }
        }
        if (root.panel.handleKey(e.text)) e.accepted = true
    }

    Connections {
        target: root.panel
        function onChanged() { inkBg.kick(1) }
        function onViewChanged() {
            const dir = root.panel.view === "home" ? -1 : 1
            inkBg.kick(dir)
            if (inkFx.live && root.width > 40) inkFx.line(dir > 0 ? 16 : root.width - 16, header.y + header.height + 5, root.width - 32, dir, 72)
        }
        function onVisibleChanged() {
            if (root.panel.visible) Qt.callLater(root.sweepHeader)
        }
    }
    Component.onCompleted: if (root.panel && root.panel.visible !== false) Qt.callLater(root.sweepHeader)

    function burstAt(item, count) {
        if (item && inkFx.live) {
            const p = item.mapToItem(inkFx, 0, 0)
            inkFx.burst({ x: p.x, y: p.y, w: Math.max(12, item.width), h: Math.max(12, item.height) }, count || 34)
        }
        inkBg.kick(1)
    }

    function sweepHeader() {
        if (!inkFx.live || root.width < 40) return
        inkFx.line(16, header.y + header.height + 5, root.width - 32, 1, 88)
        inkBg.kick(1)
    }
    function sweepY(y, dir) { if (inkFx.live && root.width > 40) inkFx.line(dir > 0 ? 16 : root.width - 16, y, root.width - 32, dir || 1, 64) }

    function findCardControl(propName) {
        if (root.monolithActive) {
            const found = monolith.findControl(propName)
            if (found) return found
        }
        const list = [bay0, bay1, bay2]
        for (let i = 0; i < list.length; i++) {
            const found = list[i].findControl(propName)
            if (found) return found
        }
        return null
    }
    function pageItem(n) {
        if (root.monolithActive) return monolith.pageItem(n)
        const list = [bay0, bay1, bay2]
        return list[root.panel.drillBayIndex] ? list[root.panel.drillBayIndex].pageItem(n) : null
    }
    function focusView(name, opener) {
        if (name === "home") {
            if (opener && opener.visible) opener.forceActiveFocus(); else root.forceActiveFocus()
        } else if (root.monolithActive) {
            monolith.focusDetail()
        } else {
            const bay = [bay0, bay1, bay2][root.panel.drillBayIndex]
            if (bay) { viewport.contentY = Math.max(0, Math.min(baysGrid.implicitHeight - viewport.height, bay.y)); bay.focusDetail() }
        }
    }

    function focusLayoutCard(cardId) {
        const bays = [bay0, bay1, bay2]
        const bay = bays.find(item => item.focusCard(cardId))
        if (bay) revealBay(bay)
        else header.editButton.forceActiveFocus()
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

    BentoInkBackdrop {
        id: inkBg; anchors.fill: parent; anchors.margins: 2
        edgeMarks: !root.panel.detached; openEdge: root.panel.detached ? "" : "top"   // no hairline across the mouth
        shown: root.visible && root.panel.visible !== false; cornerRadius: root.radius; cut: root.panel.cutJoin ? root.panel.st.br : 0; scrim: root.panel.morph && root.panel.fillSpec && root.panel.fillSpec.mode !== "solid" ? 0.5 : 0.86
        showAmbientOrb: !root.monolithActive; silkOpacity: root.monolithActive ? 0.24 : 0.56
        scrimAll: !root.monolithActive; settleWhenIdle: !MprisService.playing
        useExternalPointer: true; extMousePos: ptrInk.pointerPos; extMouseStrength: ptrInk.pointerStrength
    }

    SideInk { id: inkFx; anchors.fill: parent; z: 60; live: root.visible && root.panel.visible !== false && !Theme.reducedMotion }
    PointerInkLayer { id: ptrInk; anchors.fill: parent; z: 61; active: root.visible && root.panel.visible !== false }

    ColumnLayout {
        id: col; x: 12; y: 11; width: parent.width - 24; spacing: 8

        BentoHeader { id: header; slab: root; panel: root.panel }

        Rectangle {
            implicitHeight: 1; Layout.fillWidth: true; opacity: 0.65
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Theme.hairline }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        BentoLabel { visible: root.panel.editLayout; Layout.fillWidth: true; text: qsTr("Drag cards · Alt+arrows to move · Delete to hide"); color: Theme.textSecondary }

        Item {
            id: wideBannerHost; clip: true; Layout.fillWidth: true
            Layout.preferredHeight: root.wideBannerVisible && wideProfileCard.item ? wideProfileCard.item.implicitHeight : 0
            opacity: root.wideBannerVisible ? 1 : 0; visible: Layout.preferredHeight > 0.5 || root.wideBannerVisible
            Behavior on Layout.preferredHeight { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
            Loader {
                id: wideProfileCard; active: root.wideBannerVisible || wideBannerHost.Layout.preferredHeight > 0.5; width: wideBannerHost.width
                sourceComponent: Component { ProfileCard { panel: root.panel; wide: true } }
            }
        }

        Item {
            id: stageBody
            Layout.fillWidth: true
            readonly property real monoH: Math.min(436, Math.max(366, root.panel.maxH - 74))
            readonly property real gridH: Math.min(baysGrid.implicitHeight, Math.max(60,
                root.panel.maxH - (root.panel.editLayout ? 96 : 74)
                    - (wideBannerHost.visible ? wideBannerHost.Layout.preferredHeight + col.spacing : 0)
                    - (hiddenCards.visible ? hiddenCards.implicitHeight + col.spacing : 0)))
            Layout.preferredHeight: root.monolithActive ? monoH : gridH

            BentoMonolith {
                id: monolith
                anchors.fill: parent
                visible: root.monolithActive
                enabled: root.monolithActive
                z: root.monolithActive ? 2 : -1
                slab: root; panel: root.panel; views: root.views
            }

            Flickable {
                id: viewport
                anchors.fill: parent
                opacity: root.monolithActive ? 0 : 1
                enabled: !root.monolithActive
                z: root.monolithActive ? -1 : 2
                contentHeight: baysGrid.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: !root.monolithActive && contentHeight > height
                Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                    contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                    visible: viewport.interactive
                    active: visible
                }

                GridLayout {
                    id: baysGrid
                    readonly property bool stacked: root.panel.twoCol && !root.singleColumn
                    readonly property real firstHeight: Math.max(130, Math.min(340, bay0.desiredHeight))
                    readonly property real secondHeight: Math.max(130, Math.min(220, bay1.desiredHeight))
                    width: viewport.width - (viewport.interactive ? 5 : 0)
                    columns: root.focusedMedia || root.singleColumn ? 1 : stacked ? 2 : 3
                    columnSpacing: 8
                    rowSpacing: 8
                    readonly property real bayH: Math.max(304, Math.min(440, Math.max(bay0.desiredHeight, bay1.desiredHeight, bay2.desiredHeight)))

                    BentoBay {
                        id: bay0; panel: root.panel; bayIndex: 0; views: root.views; showLeftDivider: false
                        hideProfileCard: root.wideBannerVisible
                        visible: !root.focusedMedia || isDrillBay
                        Layout.fillWidth: root.panel.twoCol
                        Layout.preferredWidth: baysGrid.stacked ? (baysGrid.width - 276) : 244
                        Layout.minimumWidth: 200
                        Layout.preferredHeight: root.focusedMedia ? 310 : root.panel.twoCol ? (root.singleColumn && showingSubView ? 310 : baysGrid.firstHeight) : baysGrid.bayH
                        Layout.row: root.singleColumn && !root.focusedMedia ? 1 : 0
                        Layout.column: 0
                    }
                    BentoBay {
                        id: bay1; panel: root.panel; bayIndex: 1; views: root.views; showLeftDivider: false
                        hideProfileCard: root.wideBannerVisible
                        visible: !root.focusedMedia || isDrillBay
                        Layout.fillWidth: true
                        Layout.preferredWidth: baysGrid.stacked ? (baysGrid.width - 276) : 272
                        Layout.minimumWidth: 200
                        Layout.preferredHeight: root.focusedMedia ? 310 : root.panel.twoCol ? (root.singleColumn && showingSubView ? 310 : baysGrid.secondHeight) : baysGrid.bayH
                        Layout.row: root.focusedMedia ? 0 : root.singleColumn ? 2 : root.panel.twoCol ? 1 : 0
                        Layout.column: root.panel.twoCol ? 0 : 1
                    }
                    BentoBay {
                        id: bay2; panel: root.panel; bayIndex: 2; views: root.views; showLeftDivider: false
                        hideProfileCard: root.wideBannerVisible
                        visible: !root.focusedMedia || isDrillBay
                        Layout.fillWidth: root.singleColumn || root.focusedMedia
                        Layout.preferredWidth: 272
                        Layout.minimumWidth: 220
                        Layout.preferredHeight: root.focusedMedia ? 310 : root.singleColumn ? Math.max(showingSubView ? 310 : 150, Math.min(380, desiredHeight))
                            : baysGrid.stacked ? baysGrid.firstHeight + baysGrid.secondHeight + baysGrid.rowSpacing : baysGrid.bayH
                        Layout.row: 0; Layout.column: root.singleColumn || root.focusedMedia ? 0 : baysGrid.stacked ? 1 : 2
                        Layout.rowSpan: baysGrid.stacked && !root.focusedMedia ? 2 : 1
                    }
                }
            }
        }

        Flow {
            id: hiddenCards
            visible: root.panel.editLayout && ControlCenterService.hidden.length > 0
            spacing: 6
            Layout.fillWidth: true
            BentoLabel { text: "Hidden:"; font.pixelSize: Theme.sizeRead; color: Theme.muted; height: 22; verticalAlignment: Text.AlignVCenter }
            Repeater {
                model: ControlCenterService.hidden
                BentoPillChip {
                    id: addChip
                    required property string modelData
                    compact: true
                    text: "+ " + (LayoutMath.CARD_META[addChip.modelData]?.short || addChip.modelData)
                    label: qsTr("Show %1").arg(addChip.modelData)
                    onActivated: { ControlCenterService.showCard(addChip.modelData); root.panel.changed() }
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
            width: 150; height: 24; radius: Theme.corner(6)
            color: Qt.rgba(Theme.elevated.r, Theme.elevated.g, Theme.elevated.b, 0.94)
            border.width: 1; border.color: Theme.signal
            BentoLabel {
                anchors.centerIn: parent
                text: ":: " + (LayoutMath.CARD_META[root.panel.dragCardId]?.title || root.panel.dragCardId)
                font.pixelSize: Theme.sizeRead; color: Theme.signal
            }
        }
    }
}

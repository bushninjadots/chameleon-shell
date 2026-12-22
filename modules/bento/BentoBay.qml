pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import "ControlCenterLayout.js" as LayoutMath
import "../../components/Geometry.js" as G

// BentoBay — one scrollable column of cards in the 3-Bay Cockpit Slab.
// Hosts drag-drop handles/drop-slot indicators in edit mode, and the in-place sub-view slide stack
// (wifi | bt | audio) when this bay is the active drill-down bay.
Item {
    id: root
    required property var panel
    required property int bayIndex
    required property var views
    property bool showLeftDivider: false
    property bool hideProfileCard: false

    readonly property var rawCards: ControlCenterService.bayCards(root.bayIndex)
    readonly property var cards: root.hideProfileCard ? rawCards.filter(id => id !== "profile") : rawCards
    readonly property bool isDrillBay: root.bayIndex === root.panel.drillBayIndex
    readonly property bool gridShown: !root.panel.boxItem || !root.panel.boxItem.monolithActive
    readonly property bool showingSubView: root.isDrillBay && root.panel.view !== "home"
    readonly property bool homeCurrent: !root.isDrillBay || root.panel.view === "home"
    readonly property bool homeLeaving: root.isDrillBay && root.panel.sliding && root.panel.slideT < 0.4 && root.panel.prevView === "home" && !root.homeCurrent
    readonly property var viewTitles: ({ wifi: "WI-FI", bt: "BLUETOOTH", audio: "AUDIO", agenda: "AGENDA", power: "POWER", media: "MEDIA" })
    readonly property real desiredHeight: Math.max(120, cardsCol.implicitHeight)

    clip: true
    // the light follows the pointer across the whole bay, gaps included, so card rims never swing back to the window
    // centre between cards (PrismRim holds Light.users while drawing)
    readonly property bool lit: Boolean(root.panel && root.panel.visible !== false && root.homeCurrent && root.gridShown)
    HoverHandler {
        enabled: root.lit
        onPointChanged: if (hovered) {
            const o = root.panel.prismOrigin ?? Qt.point(0, 0), p = root.mapToItem(null, point.position.x, point.position.y)
            Light.pointerAt(o.x + p.x, o.y + p.y)
        }
    }

    function focusDetail() {
        if (drillLoader.item) drillLoader.item.focusDetail()
    }

    function focusCard(cardId) {
        const slot = cardRep.itemAt(root.cards.indexOf(cardId))
        if (!slot) return false
        homeFlick.contentY = Math.max(0, Math.min(slot.y, homeFlick.contentHeight - homeFlick.height))
        if (slot.editFocus) slot.editFocus.forceActiveFocus()
        return true
    }

    function scrollDrag(point) {
        if (!homeFlick.interactive || point.y < 0 || point.y > height) return false
        const previous = homeFlick.contentY
        const step = point.y < 24 ? -9 : point.y > height - 24 ? 9 : 0
        homeFlick.contentY = Math.max(0, Math.min(homeFlick.contentHeight - height, previous + step))
        return homeFlick.contentY !== previous
    }

    component BayScrollIndicator: Controls.ScrollIndicator {
        contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
        active: visible
    }

    function cardUrl(id) {
        const map = { profile: "cards/ProfileCard.qml", calendar: "cards/CalendarCard.qml", media: "cards/MediaCard.qml",
                      notes: "cards/NotesCard.qml", controls: "cards/ControlsCard.qml", telemetry: "cards/TelemetryCard.qml" }
        return map[id] ? Qt.resolvedUrl(map[id]) : ""
    }

    function slotAtY(localY) {
        const yInCol = localY - homeFlick.y + homeFlick.contentY
        for (let i = 0; i < cardRep.count; i++) {
            const it = cardRep.itemAt(i)
            if (!it) continue
            if (yInCol < it.y + it.height / 2) return i
        }
        return root.cards.length
    }

    function findControl(propName) {
        for (let i = 0; i < cardRep.count; i++) {
            const slot = cardRep.itemAt(i)
            const ld = slot ? slot["cardItem"] : null
            if (ld && ld[propName] !== undefined) return ld[propName]
        }
        return null
    }

    function pageItem(name) {
        return root.isDrillBay && drillLoader.item ? drillLoader.item.pageItem(name) : null
    }

    Item {
        id: homeWrap
        visible: root.homeCurrent || root.homeLeaving
        enabled: root.homeCurrent
        opacity: !root.isDrillBay ? 1.0 : (root.homeCurrent ? root.panel.slideT : Math.max(0, 1 - root.panel.slideT / 0.4))
        anchors.fill: parent
        transform: Translate { x: root.isDrillBay && root.homeCurrent ? (1 - root.panel.slideT) * 24 * root.panel.slideDir : 0 }

        Flickable {
            id: homeFlick
            anchors.fill: parent
            contentHeight: cardsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            Controls.ScrollIndicator.vertical: BayScrollIndicator { visible: homeFlick.interactive }

            Column {
                id: cardsCol
                width: homeFlick.width - (homeFlick.interactive ? 6 : 0)   // clear of the scroll indicator
                spacing: 8

                Repeater {
                    id: cardRep
                    model: root.cards

                    Column {
                        id: slot
                        required property string modelData
                        required property int index
                        readonly property var cardItem: cardLoader.item
                        readonly property var editFocus: editLoader.item ? editLoader.item.slotFocus : null
                        readonly property var meta: LayoutMath.CARD_META[slot.modelData] || ({ title: slot.modelData.toUpperCase() })
                        property real appearT: Theme.reducedMotion ? 1 : 0
                        width: cardsCol.width
                        spacing: 4
                        opacity: (root.panel.dragCardId === slot.modelData ? 0.3 : 1.0) * appearT
                        transform: Translate { y: (1 - slot.appearT) * 12 }
                        SequentialAnimation {
                            id: enterAnim
                            PauseAnimation { duration: Theme.animMs(root.bayIndex * 35 + slot.index * 45) }
                            NumberAnimation { target: slot; property: "appearT"; from: 0; to: 1; duration: Theme.animMs(240); easing.type: Easing.OutCubic }
                        }
                        Component.onCompleted: if (Theme.reducedMotion) appearT = 1; else enterAnim.restart()
                        Connections { target: root.panel; function onVisibleChanged() { if (root.panel.visible) { if (Theme.reducedMotion) slot.appearT = 1; else enterAnim.restart() } } }

                        Rectangle {
                            width: slot.width; height: 3; radius: 1.5
                            visible: root.panel.dragCardId !== "" && root.panel.dropBay === root.bayIndex && root.panel.dropIndex === slot.index
                            color: Theme.signal
                        }

                        Loader {
                            id: editLoader
                            active: root.panel.editLayout
                            visible: active
                            width: slot.width
                            height: active && item ? item.height : 0
                            sourceComponent: Rectangle {
                                readonly property alias slotFocus: slotFocus
                                width: slot.width; height: 22; radius: Theme.corner(6)
                                color: slotFocus.activeFocus ? Theme.elevated : Theme.surface
                                border.width: 1; border.color: slotFocus.activeFocus ? Theme.signal : Theme.hairline
                                RowLayout {
                                    spacing: 6; anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                                    BentoLabel {
                                        text: "::"; color: Theme.signal; font.pixelSize: Theme.sizeMd
                                        MouseArea {
                                            preventStealing: true; cursorShape: Qt.OpenHandCursor; anchors.fill: parent; anchors.margins: -4
                                            onPressed: e => root.panel.beginDrag(slot.modelData, mapToItem(root.panel.boxItem, e.x, e.y))
                                            onPositionChanged: e => root.panel.updateDrag(mapToItem(root.panel.boxItem, e.x, e.y))
                                            onReleased: root.panel.endDrag(); onCanceled: root.panel.cancelDrag()
                                        }
                                    }
                                    BentoLabel { text: slot.meta.title; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary; Layout.fillWidth: true }
                                    BentoLabel {
                                        text: "−"; font.pixelSize: Theme.sizeMd; color: hideHit.containsMouse ? Theme.warning : Theme.textSecondary
                                        PanelAction { id: hideHit; hoverEnabled: true; label: qsTr("Hide %1").arg(slot.meta.title); cursorShape: Qt.PointingHandCursor; anchors.fill: parent; anchors.margins: -4; onActivated: { ControlCenterService.hideCard(slot.modelData); root.panel.changed() } }
                                    }
                                }
                                Item {
                                    id: slotFocus; anchors.fill: parent; activeFocusOnTab: root.panel.editLayout
                                    Accessible.role: Accessible.Button; Accessible.name: slot.meta.title
                                    Accessible.description: qsTr("Layout card. Alt+Arrows to move, Delete to hide.")
                                    Accessible.onPressAction: slotFocus.forceActiveFocus()
                                    Keys.onPressed: e => {
                                        if (!root.panel.editLayout) return
                                        if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) {
                                            ControlCenterService.hideCard(slot.modelData); root.panel.changed(); Qt.callLater(root.panel.boxItem.focusLayoutCard, ""); e.accepted = true
                                        } else if (e.modifiers & Qt.AltModifier) {
                                            if (e.key === Qt.Key_Up) { ControlCenterService.moveCardByDelta(slot.modelData, 0, -1); e.accepted = true }
                                            else if (e.key === Qt.Key_Down) { ControlCenterService.moveCardByDelta(slot.modelData, 0, 1); e.accepted = true }
                                            else if (e.key === Qt.Key_Left) { ControlCenterService.moveCardByDelta(slot.modelData, -1, 0); e.accepted = true }
                                            else if (e.key === Qt.Key_Right) { ControlCenterService.moveCardByDelta(slot.modelData, 1, 0); e.accepted = true }
                                            if (e.accepted) Qt.callLater(root.panel.boxItem.focusLayoutCard, slot.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Elevated Inkform Bento card container (ProfileCard draws its own frame)
                        Item {
                            readonly property bool boxed: slot.modelData !== "profile"
                            readonly property int pad: boxed ? 10 : 0
                            width: slot.width
                            height: cardLoader.height + pad * 2
                            Rectangle {
                                anchors.fill: parent
                                visible: parent.boxed
                                radius: Theme.corner(9)
                                color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68)
                                border.width: ControlCenterService.cardBorders ? 1 : 0
                                border.color: Theme.hairline
                            }
                            HoverHandler { id: cardHover; enabled: !root.panel.editLayout && root.panel.dragCardId === "" }
                            PrismRim {
                                anchors.fill: parent
                                z: 2                                   // above the content: it only draws a 1.25px rim
                                active: ControlCenterService.cardBorders && root.lit && !root.panel.editLayout && ShellState.barValue(root.panel.bar ? root.panel.bar.barId : "top", "prismRim") === true
                                trackPointer: false
                                path: active ? G.path(width, height, { radius: Theme.corner(9), inset: 0.75 }) : ""
                                windowOrigin: root.panel.prismOrigin ?? Qt.point(0, 0)
                                baseLevel: 0.22; echo: 0.4
                                intensity: cardHover.hovered ? 0.95 : 0.4
                                Behavior on intensity { NumberAnimation { duration: Theme.animMs(180); easing.type: Easing.OutCubic } }
                            }
                            Loader {
                                id: cardLoader
                                x: parent.pad; y: parent.pad
                                width: slot.width - parent.pad * 2
                                readonly property url cardSrc: root.cardUrl(slot.modelData)
                                readonly property bool failed: status === Loader.Error
                                height: failed ? 48 : implicitHeight
                                property url _loadedSrc: ""
                                function reloadCard() {
                                    if (!cardSrc || String(cardSrc).length === 0 || !root.panel) return
                                    if (item && _loadedSrc === cardSrc) return
                                    _loadedSrc = cardSrc
                                    setSource(cardSrc, { panel: root.panel })
                                }
                                onCardSrcChanged: reloadCard()
                                Component.onCompleted: reloadCard()
                                onStatusChanged: if (status === Loader.Error) _loadedSrc = ""
                            }
                            Text {
                                anchors.fill: cardLoader
                                visible: cardLoader.failed
                                text: "[!] CARD UNAVAILABLE"
                                color: Theme.warning
                                font.family: Theme.font; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold
                                font.features: Theme.fontFeatures
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Rectangle {
                    width: cardsCol.width; height: 3; radius: 1.5
                    visible: root.panel.dragCardId !== "" && root.panel.dropBay === root.bayIndex && root.panel.dropIndex >= root.cards.length
                    color: Theme.signal
                }

                Rectangle {
                    width: cardsCol.width
                    height: Math.max(180, homeFlick.height)
                    visible: root.cards.length === 0
                    radius: Theme.corner(4)
                    color: root.panel.dropBay === root.bayIndex && root.panel.dragCardId !== "" ? Theme.elevated : Theme.surface
                    border.width: 1
                    border.color: root.panel.dropBay === root.bayIndex && root.panel.dragCardId !== "" ? Theme.signal : Theme.hairline

                    BentoLabel {
                        anchors.centerIn: parent
                        text: root.panel.dragCardId !== "" ? "DROP CARD HERE" : "EMPTY BAY"
                        font.pixelSize: Theme.sizeXs
                        color: root.panel.dragCardId !== "" ? Theme.signal : Theme.muted
                    }
                }
            }
        }
    }

    Loader {
        id: drillLoader
        active: root.visible && root.gridShown && root.isDrillBay && (root.panel.view !== "home" || root.panel.sliding)
        visible: active
        anchors.fill: parent
        sourceComponent: Rectangle {
            id: drillCard
            radius: Theme.corner(9)
            color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
            border.width: 1
            border.color: Theme.hairline
            function focusDetail() { drillFlick.contentY = 0; backAction.action.forceActiveFocus() }
            function pageItem(name) {
                return ({ wifi: wifiPage, bt: btPage, audio: audioPage, agenda: agendaPage, power: powerPage, media: mediaPage })[name] || null
            }

            ColumnLayout {
                id: drillWrap
                anchors.fill: parent
                anchors.margins: 10
                enabled: root.showingSubView
                spacing: 8

                RowLayout {
                    spacing: 8
                    Layout.fillWidth: true
                    BentoPillChip {
                        id: backAction
                        compact: true
                        text: qsTr("‹ BACK")
                        label: qsTr("Back to Control Centre")
                        onActivated: root.panel.back()
                    }
                    BentoLabel {
                        text: root.viewTitles[root.panel.view] || "DETAILS"
                        font.family: Theme.fontDisplay
                        font.pixelSize: Theme.sizeMd
                        font.weight: Font.Bold
                        color: Theme.text
                        Layout.fillWidth: true
                    }
                }

                Rectangle { implicitHeight: 1; color: Theme.hairline; opacity: 0.7; Layout.fillWidth: true }

                Flickable {
                    id: drillFlick
                    contentHeight: Math.max(...[wifiPage, btPage, audioPage, agendaPage, powerPage, mediaPage].map(page => page.visible ? page.implicitHeight : 0))
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollIndicator.vertical: BayScrollIndicator { visible: drillFlick.contentHeight > drillFlick.height }
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property real pageW: width - (contentHeight > height ? 6 : 0)
                    BentoPage { id: wifiPage;   width: drillFlick.pageW; panel: root.panel; name: "wifi";   face: root.views ? root.views.wifi : null }
                    BentoPage { id: btPage;     width: drillFlick.pageW; panel: root.panel; name: "bt";     face: root.views ? root.views.bt : null }
                    BentoPage { id: audioPage;  width: drillFlick.pageW; panel: root.panel; name: "audio";  face: root.views ? root.views.audio : null }
                    BentoPage { id: agendaPage; width: drillFlick.pageW; panel: root.panel; name: "agenda"; face: root.views ? root.views.agenda : null }
                    BentoPage { id: powerPage;  width: drillFlick.pageW; panel: root.panel; name: "power";  face: root.views ? root.views.power : null }
                    BentoPage { id: mediaPage;  width: drillFlick.pageW; panel: root.panel; name: "media";  face: root.views ? root.views.media : null }
                }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import "ControlCenterLayout.js" as LayoutMath

// BentoBay — one scrollable column of cards in the 3-Bay Cockpit Slab.
// Hosts drag-drop handles/drop-slot indicators in edit mode, and the in-place sub-view slide stack
// (wifi | bt | audio) when this bay is the active drill-down bay.
Item {
    id: root
    required property var panel
    required property int bayIndex
    required property var views
    property bool showLeftDivider: false

    readonly property var cards: (ControlCenterService.bays && ControlCenterService.bays[root.bayIndex]) || []
    readonly property bool isDrillBay: root.bayIndex === root.panel.drillBayIndex
    readonly property bool showingSubView: root.isDrillBay && root.panel.view !== "home"
    readonly property bool homeCurrent: !root.isDrillBay || root.panel.view === "home"
    readonly property bool homeLeaving: root.isDrillBay && root.panel.sliding && root.panel.slideT < 0.4 && root.panel.prevView === "home" && !root.homeCurrent
    readonly property var viewTitles: ({ wifi: "WI-FI", bt: "BLUETOOTH", audio: "AUDIO" })
    readonly property real desiredHeight: Math.max(120, cardsCol.implicitHeight)

    clip: true

    function cardUrl(id) {
        const map = {
            profile: "cards/ProfileCard.qml",
            calendar: "cards/CalendarCard.qml",
            media: "cards/MediaCard.qml",
            notes: "cards/NotesCard.qml",
            controls: "cards/ControlsCard.qml",
            telemetry: "cards/TelemetryCard.qml"
        }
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
        if (!root.isDrillBay) return null
        return ({ wifi: wifiPage, bt: btPage, audio: audioPage })[name] || null
    }

    Rectangle {
        visible: root.showLeftDivider
        width: 1
        color: Theme.hairline
        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
    }

    Item {
        id: homeWrap
        visible: root.homeCurrent || root.homeLeaving
        opacity: !root.isDrillBay ? 1.0 : (root.homeCurrent ? root.panel.slideT : Math.max(0, 1 - root.panel.slideT / 0.4))
        anchors.fill: parent; anchors.leftMargin: root.showLeftDivider ? 10 : 0
        transform: Translate { x: root.isDrillBay && root.homeCurrent ? (1 - root.panel.slideT) * 24 * root.panel.slideDir : 0 }

        Flickable {
            id: homeFlick
            anchors.fill: parent
            contentHeight: cardsCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: cardsCol
                width: homeFlick.width
                spacing: 8

                Repeater {
                    id: cardRep
                    model: root.cards

                    Column {
                        id: slot
                        required property string modelData
                        required property int index
                        readonly property var cardItem: cardLoader.item
                        readonly property var meta: LayoutMath.CARD_META[slot.modelData] || ({ title: slot.modelData.toUpperCase() })
                        width: cardsCol.width
                        spacing: 5
                        opacity: root.panel.dragCardId === slot.modelData ? 0.3 : 1.0

                        Rectangle {
                            width: slot.width; height: 3; radius: 1.5
                            visible: root.panel.dragCardId !== "" && root.panel.dropBay === root.bayIndex && root.panel.dropIndex === slot.index
                            color: Theme.signal
                        }

                        Rectangle {
                            width: slot.width; height: 1
                            visible: slot.index > 0 && !root.panel.editLayout
                            color: Theme.hairline
                        }

                        Rectangle {
                            width: slot.width; height: 20; radius: 2
                            visible: root.panel.editLayout
                            color: slotFocus.activeFocus ? Theme.elevated : Theme.surface
                            border.width: 1
                            border.color: slotFocus.activeFocus ? Theme.signal : Theme.hairline

                            RowLayout {
                                spacing: 6
                                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6

                                BentoLabel {
                                    text: "::"
                                    color: Theme.signal
                                    font.pixelSize: Theme.sizeMd
                                    MouseArea {
                                        preventStealing: true
                                        cursorShape: Qt.OpenHandCursor
                                        anchors.fill: parent; anchors.margins: -4
                                        onPressed: e => root.panel.beginDrag(slot.modelData, mapToItem(root.panel.boxItem, e.x, e.y))
                                        onPositionChanged: e => root.panel.updateDrag(mapToItem(root.panel.boxItem, e.x, e.y))
                                        onReleased: root.panel.endDrag()
                                        onCanceled: root.panel.cancelDrag()
                                    }
                                }

                                BentoLabel {
                                    text: slot.meta.title
                                    font.pixelSize: Theme.sizeXs
                                    color: Theme.textSecondary
                                    Layout.fillWidth: true
                                }

                                BentoLabel {
                                    text: "−"
                                    font.pixelSize: Theme.sizeMd
                                    color: hideHit.containsMouse ? Theme.warning : Theme.textSecondary
                                    PanelAction {
                                        id: hideHit
                                        hoverEnabled: true
                                        label: qsTr("Hide %1").arg(slot.meta.title)
                                        cursorShape: Qt.PointingHandCursor
                                        anchors.fill: parent; anchors.margins: -4
                                        onActivated: { ControlCenterService.hideCard(slot.modelData); root.panel.changed() }
                                    }
                                }
                            }

                            Item {
                                id: slotFocus
                                anchors.fill: parent
                                activeFocusOnTab: root.panel.editLayout
                                Accessible.role: Accessible.Pane
                                Accessible.name: qsTr("Layout card %1, Alt+Arrows to move, Delete to hide").arg(slot.meta.title)
                                Keys.onPressed: e => {
                                    if (!root.panel.editLayout) return
                                    if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) {
                                        ControlCenterService.hideCard(slot.modelData)
                                        root.panel.changed()
                                        e.accepted = true
                                    } else if (e.modifiers & Qt.AltModifier) {
                                        if (e.key === Qt.Key_Up) { ControlCenterService.moveCardByDelta(slot.modelData, 0, -1); e.accepted = true }
                                        else if (e.key === Qt.Key_Down) { ControlCenterService.moveCardByDelta(slot.modelData, 0, 1); e.accepted = true }
                                        else if (e.key === Qt.Key_Left) { ControlCenterService.moveCardByDelta(slot.modelData, -1, 0); e.accepted = true }
                                        else if (e.key === Qt.Key_Right) { ControlCenterService.moveCardByDelta(slot.modelData, 1, 0); e.accepted = true }
                                    }
                                }
                            }
                        }

                        Loader {
                            id: cardLoader
                            width: slot.width
                            readonly property url cardSrc: root.cardUrl(slot.modelData)
                            function reloadCard() {
                                if (cardSrc && String(cardSrc).length > 0 && root.panel) setSource(cardSrc, { panel: root.panel })
                            }
                            onCardSrcChanged: reloadCard()
                            Component.onCompleted: reloadCard()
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
                    radius: 4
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

    ColumnLayout {
        id: drillWrap
        visible: root.isDrillBay && (root.panel.view !== "home" || root.panel.sliding)
        spacing: 6
        anchors.fill: parent; anchors.leftMargin: root.showLeftDivider ? 10 : 0

        RowLayout {
            spacing: 6
            Layout.fillWidth: true
            BentoLabel {
                text: "‹"
                font.pixelSize: Theme.sizeLg
                PanelAction { anchors { fill: parent; margins: -4 } label: qsTr("Back"); cursorShape: Qt.PointingHandCursor; onActivated: root.panel.back() }
            }
            BentoLabel {
                text: root.viewTitles[root.panel.view] || "DETAILS"
                font.pixelSize: Theme.sizeSm
                Layout.fillWidth: true
            }
        }

        Rectangle { implicitHeight: 1; color: Theme.hairline; Layout.fillWidth: true }

        Flickable {
            id: drillFlick
            contentHeight: Math.max(wifiPage.visible ? wifiPage.implicitHeight : 0, btPage.visible ? btPage.implicitHeight : 0, audioPage.visible ? audioPage.implicitHeight : 0)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Layout.fillWidth: true
            Layout.fillHeight: true

            BentoPage { id: wifiPage; panel: root.panel; name: "wifi"; face: root.views ? root.views.wifi : null }
            BentoPage { id: btPage; panel: root.panel; name: "bt"; face: root.views ? root.views.bt : null }
            BentoPage { id: audioPage; panel: root.panel; name: "audio"; face: root.views ? root.views.audio : null }
        }
    }
}

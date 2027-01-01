import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "SettingsIndex.js" as SettingsIndex
import "../../components/PlainWords.js" as Plain

Rectangle {
    id: card
    property string title: ""
    property string badge: ""
    property string description: ""
    property string searchWords: ""       // other words people type for this card (Ctrl+K); never shown
    property bool indexed: true          // false: a card shown on two pages, listed in Ctrl+K from the other one
    property bool collapsible: true
    property bool open: true
    // advanced cards hide until "ADVANCED" is on (search turns it on when it lands on one)
    property bool advanced: false
    default property alias body: controls.data
    readonly property string settingsCard: card.title     // marker read by SettingsIndex consumers
    property real flashAmount: 0
    function flash() { flashAnim.restart() }

    visible: !card.advanced || Ui.settingsAdvanced
    Layout.fillWidth: true
    implicitHeight: cardCol.implicitHeight
    radius: Theme.corner(8)
    color: Theme.surface
    border.width: card.flashAmount > 0.02 ? 1.5 : 1
    border.color: card.flashAmount > 0.02 ? Theme.signal : Theme.outlineOf(Theme.hairline, 0.52)

    // search-jump flash overlay
    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(8)
        color: Theme.signal
        opacity: card.flashAmount * 0.14
        visible: card.flashAmount > 0.01
        enabled: false
        z: 40
    }
    SequentialAnimation {
        id: flashAnim
        PropertyAction { target: card; property: "flashAmount"; value: 1 }
        PauseAnimation { duration: Theme.animMs(1200) || 1200 }   // a reading hold: kept under reduced motion
        NumberAnimation { target: card; property: "flashAmount"; to: 0; duration: Theme.animMs(700); easing.type: Easing.OutCubic }
    }

    ColumnLayout {
        id: cardCol
        anchors { left: parent.left; right: parent.right }
        spacing: 0

        Item {
            id: headerBar
            Layout.fillWidth: true
            implicitHeight: Math.max(34, titleText.implicitHeight + 16, badgeBox.implicitHeight + 14)
            activeFocusOnTab: card.collapsible
            Accessible.role: Accessible.Button
            Accessible.name: (card.open ? "Collapse " : "Expand ") + card.title
            Accessible.onPressAction: if (card.collapsible) card.open = !card.open
            Keys.onEnterPressed:  if (card.collapsible) card.open = !card.open
            Keys.onReturnPressed: if (card.collapsible) card.open = !card.open
            Keys.onSpacePressed:  if (card.collapsible) card.open = !card.open

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Theme.corner(7)
                color: hm.pressed ? Theme.base : hm.containsMouse && card.collapsible ? Theme.elevated : "transparent"
                opacity: hm.containsMouse ? 0.65 : 1
                border.width: headerBar.activeFocus ? 1 : 0
                border.color: Theme.signal
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Item {
                    visible: card.collapsible
                    Layout.preferredWidth: 12
                    Layout.preferredHeight: 12
                    LineIcon {
                        anchors.centerIn: parent
                        name: "chevron"
                        width: 11
                        height: 11
                        color: card.open ? Theme.signal : Theme.textSecondary
                        rotation: card.open ? 0 : -90
                        Behavior on rotation { NumberAnimation { duration: Theme.animMs(120); easing.type: Easing.OutCubic } }
                    }
                }

                CustomizerLabel {
                    id: titleText
                    text: Plain.say(card.title)
                    wrapMode: Text.WordWrap
                    color: Theme.text
                    font.pixelSize: Theme.sizeText
                    font.weight: Font.DemiBold
                    lineHeight: 1   // one line sits in the middle of the header
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: card.badge.length > 0
                    radius: Theme.corner(4)
                    color: Theme.base
                    border.width: 1
                    border.color: Theme.outline
                    id: badgeBox
                    implicitHeight: Math.max(18, badgeText.implicitHeight + 4)
                    implicitWidth: badgeText.width + 10
                    CustomizerLabel {
                        id: badgeText
                        anchors.centerIn: parent
                        text: Plain.say(card.badge)
                        width: Math.min(implicitWidth, Math.floor(headerBar.width * 0.5))   // a long badge leaves room for the title
                        wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textSecondary
                        font.pixelSize: Theme.sizeRead
                    }
                }
            }

            MouseArea {
                id: hm
                anchors.fill: parent
                enabled: card.collapsible
                hoverEnabled: true
                cursorShape: card.collapsible ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: { headerBar.forceActiveFocus(Qt.MouseFocusReason); card.open = !card.open }
            }
        }

        Rectangle {
            visible: card.open
            Layout.fillWidth: true
            height: 1
            color: Theme.hairline
            opacity: 0.65
        }

        Item {
            id: cardBody
            visible: card.open
            Layout.fillWidth: true
            implicitHeight: card.open ? bodyCol.implicitHeight + 24 : 0

            ColumnLayout {
                id: bodyCol
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12; topMargin: 12 }
                spacing: 10

                CustomizerLabel {
                    visible: card.description.length > 0
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.sizeText
                    font.weight: Font.Normal
                    color: Theme.textSecondary
                    text: Plain.say(card.description)
                }

                ColumnLayout { id: controls; Layout.fillWidth: true; spacing: 8 }
            }
        }
    }

    Component.onDestruction: Ui.unregisterSettingsEntry(card)
    Component.onCompleted: {
        let p = card.parent, tab = ""
        while (p && !tab) {
            if (p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        if (!card.indexed) return
        const section = SettingsIndex.sectionOf(card)
        Ui.registerSettingsEntry({ tab: tab, section: section, card: card.title, label: card.title, kind: "card",
                            keywords: card.title + " " + card.description + " " + card.searchWords, item: card, cardItem: card })
        // toggles carry their own label; register them so "reduced motion" lands on the switch itself
        function walk(item) {
            for (let i = 0; i < item.children.length; i++) {
                const c = item.children[i]
                if (c && typeof c.label === "string" && c.label.length > 0 && c.checked !== undefined)
                    Ui.registerSettingsEntry({ tab: tab, section: section, card: card.title, label: c.label, kind: "toggle",
                                        keywords: card.title + " " + c.label, item: c, cardItem: card })
                else if (c && typeof c.label === "string" && c.label.length > 0 && c.from !== undefined && c.to !== undefined)
                    Ui.registerSettingsEntry({ tab: tab, section: section, card: card.title, label: c.label, kind: "slider",
                                        keywords: card.title + " " + c.label, item: c, cardItem: card })
                if (c && c.children) walk(c)
            }
        }
        walk(card)
    }
}

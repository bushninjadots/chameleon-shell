import QtQuick
import QtQuick.Layouts
import qs.services
import "SettingsIndex.js" as SettingsIndex

Item {
    id: card
    property string title: ""
    property string badge: ""
    property string description: ""
    property bool open: true
    // advanced cards hide until "ADVANCED" is on (search turns it on when it lands on one)
    property bool advanced: false
    default property alias body: controls.data
    readonly property string settingsCard: card.title     // marker read by SettingsIndex consumers
    property real flashAmount: 0
    function flash() { flashAnim.restart() }

    visible: !card.advanced || Ui.settingsAdvanced
    Layout.fillWidth: true
    implicitHeight: headerBar.height + (open ? cardBody.implicitHeight + 8 : 0)
    Rectangle { width: parent.width; height: 1; color: Theme.hairline }

    Rectangle {
        id: headerBar
        width: parent.width
        height: 26
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: (card.open ? "Collapse " : "Expand ") + card.title
        Accessible.onPressAction: card.open = !card.open
        Keys.onEnterPressed: card.open = !card.open
        Keys.onReturnPressed: card.open = !card.open
        Keys.onSpacePressed: card.open = !card.open
        border.width: activeFocus ? 1 : 0
        border.color: Theme.signal
        color: hm.pressed ? Theme.surface : hm.containsMouse ? Theme.elevated : "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.spaceXs
            anchors.rightMargin: Theme.spaceXs
            spacing: Theme.spaceSm
            // Theme.signal is focus/selection only: card titles stay in text, so the selected chip is the one orange thing
            CustomizerLabel { text: card.open ? "▾" : "▸"; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            CustomizerLabel { text: card.title; elide: Text.ElideRight; color: Theme.text; font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
            CustomizerLabel { visible: card.badge.length > 0; text: card.badge; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
        }
        MouseArea {
            id: hm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { headerBar.forceActiveFocus(Qt.MouseFocusReason); card.open = !card.open }
        }
    }

    // search-jump highlight
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSm
        color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.06)
        border.width: 1.5
        border.color: Theme.signal
        opacity: card.flashAmount
        visible: card.flashAmount > 0.01
        z: 40
    }
    SequentialAnimation {
        id: flashAnim
        PropertyAction { target: card; property: "flashAmount"; value: 1 }
        PauseAnimation { duration: 1200 }
        NumberAnimation { target: card; property: "flashAmount"; to: 0; duration: Theme.animMs(700); easing.type: Easing.OutCubic }
    }

    Component.onCompleted: {
        let p = card.parent, tab = ""
        while (p && !tab) {
            if (p.settingsTab !== undefined) tab = p.settingsTab
            p = p.parent
        }
        const section = SettingsIndex.sectionOf(card)
        SettingsIndex.add({ tab: tab, section: section, card: card.title, label: card.title, kind: "card",
                            keywords: card.title + " " + card.description, item: card, cardItem: card })
        // toggles carry their own label; register them so "reduced motion" lands on the switch itself
        function walk(item) {
            for (let i = 0; i < item.children.length; i++) {
                const c = item.children[i]
                if (c && typeof c.label === "string" && c.label.length > 0 && c.checked !== undefined)
                    SettingsIndex.add({ tab: tab, section: section, card: card.title, label: c.label, kind: "toggle",
                                        keywords: card.title + " " + c.label, item: c, cardItem: card })
                else if (c && typeof c.label === "string" && c.label.length > 0 && c.from !== undefined && c.to !== undefined)
                    SettingsIndex.add({ tab: tab, section: section, card: card.title, label: c.label, kind: "slider",
                                        keywords: card.title + " " + c.label, item: c, cardItem: card })
                if (c && c.children) walk(c)
            }
        }
        walk(card)
    }

    ColumnLayout {
        id: cardBody
        visible: card.open
        y: headerBar.height + 8
        width: parent.width
        spacing: Theme.spaceMd
        CustomizerLabel {
            visible: card.description.length > 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Normal
            color: Theme.textSecondary
            text: card.description
        }
        ColumnLayout { id: controls; Layout.fillWidth: true; spacing: Theme.spaceMd }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.services

// DaybreakButton — one control of the Daybreak / Faultline bars and the event rail (sandbox .day-bar button): optional
// glyph, mono caption (station number) and label, hover/active fill, focus ring, occupancy tick, unread badge.
// implicitWidth is the natural width; when a layout gives it less, the label elides instead of pushing siblings.
Item {
    id: btn

    property string icon: ""
    property real iconSize: 16
    property string caption: ""
    property string label: ""
    property string labelFamily: Theme.font
    property int labelSize: Theme.sizeLg
    property int labelWeight: Font.DemiBold
    property color ink: Theme.text
    property color captionInk: Theme.textSecondary
    property color iconInk: btn.ink
    property real iconOpacity: 1
    property bool square: false
    property bool active: false
    property color activeFill: Theme.elevated
    property color activeInk: btn.ink
    property bool mark: false
    property int badge: 0
    property real padX: 8
    property real minW: 38
    property string accessibleName: btn.label
    property url picture: ""          // shown in place of the glyph once it has loaded (the game that runs)
    property bool live: false         // a green dot: something of yours is running
    property bool waiting: false      // a slow blink while it starts
    signal activated()
    signal secondary()                // right-click

    readonly property color curInk: btn.active ? btn.activeInk : btn.ink
    readonly property bool hovered: mouse.containsMouse
    readonly property bool lit: btn.hovered || btn.activeFocus
    readonly property real gap: 6
    readonly property real iconPart: btn.icon !== "" ? btn.iconSize + (btn.live ? 9 : 0) + (btn.caption !== "" || btn.label !== "" ? btn.gap : 0) : 0
    readonly property real captionPart: btn.caption !== "" ? captionText.implicitWidth + (btn.label !== "" ? 6 : 0) : 0
    readonly property real labelRoom: Math.max(0, btn.width - btn.padX * 2 - btn.iconPart - btn.captionPart)

    implicitHeight: 34
    implicitWidth: Math.max(btn.minW, btn.padX * 2 + btn.iconPart + btn.captionPart + (btn.label !== "" ? labelText.implicitWidth : 0))
    opacity: btn.enabled ? 1 : 0.45
    activeFocusOnTab: btn.enabled
    Accessible.role: Accessible.Button
    Accessible.name: btn.accessibleName
    Accessible.onPressAction: btn.activated()
    Keys.onReturnPressed: btn.activated()
    Keys.onEnterPressed: btn.activated()
    Keys.onSpacePressed: btn.activated()

    Rectangle {
        anchors.fill: parent
        visible: btn.active || btn.lit
        radius: btn.square ? 0 : Theme.corner(5)
        color: btn.active ? btn.activeFill : btn.lit && btn.enabled ? Theme.elevated : "transparent"
        border.width: btn.activeFocus ? 2 : 0
        border.color: btn.curInk
    }

    Row {
        anchors.centerIn: parent
        spacing: 0
        DaybreakIcon {
            id: glyph
            visible: btn.icon !== "" && !art.shown
            anchors.verticalCenter: parent.verticalCenter
            size: btn.iconSize
            name: btn.icon
            color: btn.active ? btn.activeInk : btn.iconInk
            opacity: btn.iconOpacity * blink
            property real blink: 1
            SequentialAnimation on blink {
                running: btn.waiting && btn.visible && !Theme.reducedMotion
                loops: Animation.Infinite
                onRunningChanged: if (!running) glyph.blink = 1
                NumberAnimation { to: 0.35; duration: Theme.animMs(600); easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: Theme.animMs(600); easing.type: Easing.InOutSine }
            }
        }
        ClippingRectangle {
            id: art
            readonly property bool shown: pic.status === Image.Ready
            visible: art.shown
            anchors.verticalCenter: parent.verticalCenter
            width: btn.iconSize; height: Math.round(btn.iconSize * 1.4)
            radius: Theme.corner(2)
            color: "transparent"
            Image { id: pic; anchors.fill: parent; source: btn.picture; sourceSize: Qt.size(64, 90); fillMode: Image.PreserveAspectCrop; asynchronous: true }
        }
        Item { visible: btn.live; width: 4; height: 1 }
        Rectangle { visible: btn.live; anchors.verticalCenter: parent.verticalCenter; width: 5; height: 5; radius: width / 2; color: Theme.nominal }
        Item { visible: btn.icon !== "" && (btn.caption !== "" || btn.label !== ""); width: btn.gap; height: 1 }
        Text {
            id: captionText
            visible: btn.caption !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: btn.caption
            color: btn.active ? btn.activeInk : btn.captionInk
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeSm
            font.weight: Font.Medium
        }
        Item { visible: btn.caption !== "" && btn.label !== ""; width: 6; height: 1 }
        Text {
            id: labelText
            visible: btn.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, btn.labelRoom)
            text: btn.label
            elide: Text.ElideRight
            maximumLineCount: 1
            color: btn.curInk
            font.family: btn.labelFamily
            font.pixelSize: btn.labelSize
            font.weight: btn.labelWeight
        }
    }

    Rectangle {
        visible: btn.mark
        anchors.bottom: parent.bottom; anchors.bottomMargin: 3
        anchors.horizontalCenter: parent.horizontalCenter
        width: 7; height: 2
        color: btn.curInk
    }

    Rectangle {
        visible: btn.badge > 0
        anchors.top: parent.top; anchors.right: parent.right
        width: Math.max(16, badgeText.implicitWidth + 6); height: 16
        radius: btn.square ? 0 : Theme.corner(8)
        color: Theme.text
        Text {
            id: badgeText
            anchors.centerIn: parent
            text: btn.badge > 99 ? "99+" : String(btn.badge)
            color: Theme.base
            font.family: Theme.fontMono
            font.pixelSize: Theme.sizeXs
            font.weight: Font.DemiBold
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => { if (e.button === Qt.RightButton) btn.secondary(); else btn.activated() }
    }
}

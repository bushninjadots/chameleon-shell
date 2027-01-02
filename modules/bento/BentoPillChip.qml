import QtQuick
import qs.services
import qs.components
import qs.modules.bar

// BentoPillChip — reusable Inkform pill button/toggle chip with optional LineIcon, FocusRing & tooltip.
Rectangle {
    id: root
    property string text: ""
    property string iconName: ""
    property string label: ""
    property bool active: false
    property bool nominal: false
    property bool compact: false
    property bool checkable: false
    property bool interactive: true
    readonly property alias action: hit
    signal activated()

    readonly property bool hasIcon: root.iconName !== ""
    readonly property bool hasText: root.text !== ""
    readonly property color accentColor: root.nominal ? Theme.nominal : Theme.signal
    readonly property int padH: root.compact ? 8 : 10

    implicitHeight: root.compact ? 22 : 26
    implicitWidth: (root.hasIcon && !root.hasText)
        ? implicitHeight
        : ((root.hasIcon ? 12 + (root.hasText ? 4 : 0) : 0) + (root.hasText ? cap.implicitWidth : 0) + padH * 2)
    radius: Theme.corner(6)
    scale: Theme.reducedMotion ? 1.0 : (hit.pressed && enabled && root.interactive ? 0.95 : 1.0)
    Behavior on scale { NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
    opacity: enabled && root.interactive ? 1 : 0.48
    PanelPlate { id: plate; hovered: hit.containsMouse && root.enabled && root.interactive; marked: root.active || hit.activeFocus; mark: root.active ? root.accentColor : Theme.signal }
    color: plate.styled ? "transparent" : root.active
         ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.16)
         : (hit.pressed && enabled && root.interactive ? Theme.base : hit.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72))
    border.width: plate.styled ? 0 : 1
    border.color: root.active ? accentColor : (hit.activeFocus || hit.containsMouse ? Theme.signal : Theme.outline)
    Behavior on color { ColorAnimation { duration: Theme.animQuick } }

    FocusRing { shown: hit.activeFocus; controlRadius: Theme.corner(6) }

    LineIcon {
        id: ico
        visible: root.hasIcon
        name: root.iconName || "dots"
        width: root.compact ? 11 : 12
        height: width
        color: root.active ? root.accentColor : (hit.containsMouse ? Theme.text : Theme.textSecondary)
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: root.hasText ? cap.left : undefined
        anchors.rightMargin: 4
        anchors.horizontalCenter: root.hasText ? undefined : parent.horizontalCenter
    }

    BentoLabel {
        id: cap
        visible: root.hasText
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter      // a stretched chip keeps its content centred
        anchors.horizontalCenterOffset: root.hasIcon ? 8 : 0    // half of the icon and its gap
        text: root.text
        color: root.active ? (root.nominal ? Theme.onTint(Theme.nominal, 0.16) : Theme.signalInk) : Theme.text
        font.pixelSize: root.compact ? Theme.sizeRead : Theme.sizeRead
        font.weight: root.active ? Font.DemiBold : Font.Medium
    }

    HintTip {
        shown: hit.containsMouse && root.label.length > 0 && !root.hasText
        delay: 420
        text: root.label
    }

    PanelAction {
        id: hit
        anchors.fill: parent
        anchors.margins: -1   // compact visual stays 22 px; real hit target is 24x24
        hoverEnabled: true
        enabled: root.enabled && root.interactive
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        label: root.label || root.text
        Accessible.role: root.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: root.checkable && root.active
        onActivated: root.activated()
    }
}

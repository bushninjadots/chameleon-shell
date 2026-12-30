import QtQuick
import qs.components
import qs.services

Rectangle {
    id: button
    required property string label
    property string iconName: ""
    property string actionName: label
    property bool primary: false
    property bool selected: false
    property bool checkable: false
    readonly property alias focusButton: hit
    signal activated()

    implicitHeight: primary ? 32 : 24
    implicitWidth: button.iconName !== "" ? 32 : (caption.implicitWidth + 14)
    radius: primary ? 16 : Theme.corner(6)
    clip: true
    scale: Theme.reducedMotion ? 1.0 : (hit.pressed ? 0.94 : 1.0)
    Behavior on scale { NumberAnimation { duration: Theme.animMs(100); easing.type: Easing.OutCubic } }
    color: button.primary
         ? (hit.pressed ? Qt.darker(Theme.signal, 1.15) : hit.containsMouse ? Qt.lighter(Theme.signal, 1.08) : Theme.signal)
         : button.selected ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
         : (hit.pressed ? Theme.base : hit.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72))
    border.width: button.primary ? 0 : 1
    border.color: enabled && (selected || hit.activeFocus || hit.containsMouse) ? Theme.signal : Theme.outline
    Behavior on color { ColorAnimation { duration: Theme.animMs(110) } }

    FocusRing { shown: hit.activeFocus; controlRadius: button.radius }

    Rectangle {
        id: inkRipple
        property real rx: button.width * 0.5
        property real ry: button.height * 0.5
        property real p: 1
        readonly property real maxD: Math.max(button.width, button.height) * 2.2
        x: rx - width / 2
        y: ry - height / 2
        width: p * maxD
        height: width
        radius: width / 2
        color: button.primary ? Theme.base : Theme.signal
        opacity: (1 - p) * 0.34
        visible: !Theme.reducedMotion && p > 0.005 && p < 0.995
    }
    NumberAnimation {
        id: rippleAnim
        target: inkRipple
        property: "p"
        from: 0; to: 1
        duration: Theme.animMs(320)
        easing.type: Easing.OutCubic
    }

    LineIcon {
        visible: button.iconName !== ""
        anchors.centerIn: parent
        name: button.iconName || "play"
        width: button.primary ? 13 : 12
        height: width
        color: !button.enabled ? Theme.muted
             : button.primary ? Theme.base
             : button.selected ? Theme.signal : Theme.text
        fill: button.primary && button.iconName === "play" ? Theme.base : "transparent"
    }

    BentoLabel {
        id: caption
        visible: button.iconName === ""
        anchors.centerIn: parent
        width: Math.min(implicitWidth, button.width - 8)
        horizontalAlignment: Text.AlignHCenter
        text: button.label
        font.pixelSize: Theme.sizeRead
        color: !button.enabled ? Theme.muted
             : button.primary ? Theme.base
             : button.selected ? Theme.signal : Theme.text
    }

    PanelAction {
        id: hit
        anchors.fill: parent
        label: button.actionName
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        Accessible.role: button.checkable ? Accessible.CheckBox : Accessible.Button
        Accessible.checked: button.selected
        onPressed: e => { inkRipple.rx = e.x; inkRipple.ry = e.y }
        onActivated: {
            if (!Theme.reducedMotion) rippleAnim.restart()
            button.activated()
        }
    }
}

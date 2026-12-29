import QtQuick
import qs.services
import qs.components

// MusicButton — round icon button for Inkform Music. ON state
// (shuffle / repeat / like) is Theme.nominal, mute sets its own onColor; disabled is b.host.soft; focus shows the FocusRing.
Item {
    id: b
    required property var host
    property string icon: "play"
    property real size: 44
    property bool on: false
    property color onColor: Theme.nominal
    property bool checkable: false
    property real glyph: 0.46                // the sign's share of the button
    property bool filled: false
    property bool enabledState: true
    property string label: ""
    property string sub: ""                 // tiny corner text ("10" on the ±10 s buttons)
    signal clicked()

    width: size
    height: size
    activeFocusOnTab: enabledState
    opacity: enabledState ? 1 : 0.55
    scale: ma.pressed ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: Theme.animMs(150); easing.type: Easing.OutCubic } }

    Accessible.role: Accessible.Button
    Accessible.name: b.label
    Accessible.checkable: b.checkable
    Accessible.checked: b.on
    Accessible.onPressAction: if (b.enabledState) b.clicked()
    Keys.onSpacePressed: e => { if (b.enabledState) b.clicked(); e.accepted = true }
    Keys.onReturnPressed: e => { if (b.enabledState) b.clicked(); e.accepted = true }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: ma.containsMouse && b.enabledState ? Qt.alpha(b.host.ink, 0.06) : "transparent"
    }
    LineIcon {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: b.icon === "play" ? 1.5 : 0
        width: Math.round(b.size * b.glyph)
        height: width
        name: b.icon
        color: b.on ? b.onColor : b.host.ink
        fill: b.filled ? color : "transparent"
    }
    Text {
        visible: b.sub !== ""
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter; verticalCenterOffset: 1 }
        text: b.sub
        color: b.host.soft
        font { family: Theme.fontMono; pixelSize: Theme.sizeXs; weight: Font.Bold }
    }
    FocusRing { shown: b.activeFocus; controlRadius: b.width / 2 }
    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        enabled: b.enabledState
        cursorShape: Qt.PointingHandCursor
        onClicked: b.clicked()
    }
}

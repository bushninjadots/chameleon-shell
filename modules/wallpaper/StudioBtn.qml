pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// StudioBtn — reusable tactical button chip for WallpaperStudio panels.
Rectangle {
    id: b
    property string text: ""
    property bool active: false
    property bool primary: false
    property bool enabledBtn: true
    property color accent: Theme.signal
    signal clicked()

    implicitWidth: Math.max(28, bLbl.implicitWidth + 12)
    implicitHeight: 28
    radius: Theme.corner(3)
    opacity: enabledBtn ? 1.0 : 0.42
    color: primary && enabledBtn ? accent : active ? Qt.rgba(accent.r, accent.g, accent.b, 0.18)
         : (bMa.containsMouse && enabledBtn ? Theme.elevated : Theme.surface)
    border.width: active || primary ? 1.5 : 1
    border.color: activeFocus ? Theme.signal : (active || primary || bMa.containsMouse) && enabledBtn ? accent : Theme.hairline
    // keyboard + assistive tech: every Studio action is reachable without a mouse
    activeFocusOnTab: enabledBtn
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (b.enabledBtn) b.clicked()
    Keys.onReturnPressed: if (b.enabledBtn) b.clicked()
    Keys.onEnterPressed: if (b.enabledBtn) b.clicked()
    Keys.onSpacePressed: if (b.enabledBtn) b.clicked()

    Text {
        id: bLbl
        anchors.centerIn: parent
        text: b.text
        color: b.primary && b.enabledBtn ? Theme.base : b.active ? b.accent : Theme.text
        font.family: Theme.font; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold
    }
    MouseArea {
        id: bMa
        anchors.fill: parent
        hoverEnabled: true
        enabled: b.enabledBtn
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: b.clicked()
    }
}

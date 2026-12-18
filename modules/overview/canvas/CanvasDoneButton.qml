pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// CanvasDoneButton — the edit rail's DONE (leaves edit mode); mouse, Tab + Enter/Space, and accessibility press.
Rectangle {
    id: done
    required property var host
    property bool focusable: true

    width: 70; height: 26
    color: doneMa.containsMouse ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
    border.width: done.host.faultline ? 0 : 1; border.color: Theme.signal
    Text {
        anchors.centerIn: parent; text: qsTr("DONE")
        font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold; font.letterSpacing: 1.5
        color: doneMa.containsMouse ? Theme.base : Theme.signal
    }
    MouseArea {
        id: doneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
        activeFocusOnTab: done.focusable
        Keys.onPressed: e => { if (done.host.controlKey(doneMa, e, () => done.host.toggleEdit(), null)) e.accepted = true }
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Done editing")
        Accessible.onPressAction: done.host.toggleEdit()
        onClicked: done.host.toggleEdit()
        CanvasFocusRing {}
    }
}

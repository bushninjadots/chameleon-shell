pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// WorkspaceIndexGhost — the window being carried between index rows (sandbox .wsx-ghost): icon + name in a signal
// outline, following the pointer on the index's springs.
Rectangle {
    id: ghost
    property var win: null
    readonly property var entry: ghost.win ? AppCatalog.entryForClass(ghost.win.cls) : null
    implicitWidth: content.implicitWidth + 20
    implicitHeight: content.implicitHeight + 10
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.86)
    border.width: 1
    border.color: Theme.signal
    Accessible.ignored: true

    Row {
        id: content
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        AppIcon {
            anchors.verticalCenter: parent.verticalCenter
            size: 14
            entry: ghost.entry
            appId: ghost.entry ? ghost.entry.id : (ghost.win ? ghost.win.cls : "")
            fallbackColor: Theme.signal
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: ghost.win ? AppCatalog.labelForEntry(ghost.entry, ghost.win.cls || ghost.win.title) : ""
            textFormat: Text.PlainText
            color: Theme.signal
            font.family: Theme.font
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Medium
        }
    }
}

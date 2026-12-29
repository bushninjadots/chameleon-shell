import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components

// AddMenu — the playlists a song can be added to, and a new one that MPD makes with the first song.
Controls.Popup {
    id: menu
    required property var host
    property string track: ""
    property real bottom: 0                      // where it ends, in its parent
    readonly property var names: host.mpd.storedPlaylists.map(x => x.name).concat([qsTr("Inkform picks")]).filter((v, i, a) => a.indexOf(v) === i)
    function toggle(file) { if (visible) close(); else { track = file; open() } }
    function follow(file) { if (visible && track !== file) close() }
    y: bottom - height - 8
    width: 280
    height: Math.min(270, 48 + names.length * 30)
    margins: 12
    padding: 8
    focus: true
    closePolicy: Controls.Popup.CloseOnEscape | Controls.Popup.CloseOnPressOutsideParent
    onOpened: { list.currentIndex = 0; list.forceActiveFocus() }
    background: Rectangle { radius: Theme.corner(6); color: menu.host.sheet; border.width: 1; border.color: Theme.outlineOf(menu.host.ink, 0.12) }
    contentItem: ColumnLayout {
        Text { text: qsTr("Add to"); color: menu.host.soft; font { family: Theme.font; pixelSize: menu.host.tMeta } bottomPadding: 6; leftPadding: 8 }
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: menu.names
            Controls.ScrollBar.vertical: ChameleonScrollBar {}
            Keys.onReturnPressed: currentItem?.pick()
            Keys.onSpacePressed: currentItem?.pick()
            delegate: Rectangle {
                id: row
                required property string modelData
                width: list.width; height: 30; radius: Theme.corner(4)
                color: area.containsMouse || (ListView.isCurrentItem && list.activeFocus) ? menu.host.line : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Add to %1").arg(modelData)
                Accessible.onPressAction: pick()
                function pick() {
                    if (menu.track === menu.host.mpd.currentFile) menu.host.mpd.addTo(modelData, menu.track, () => menu.host.flashAdded())
                    menu.close()
                }
                Text { anchors.verticalCenter: parent.verticalCenter; x: 8; width: parent.width - 20; elide: Text.ElideRight; text: row.modelData; textFormat: Text.PlainText; color: menu.host.ink; font { family: Theme.font; pixelSize: menu.host.tMeta } }
                MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: row.pick() }
            }
        }
    }
}

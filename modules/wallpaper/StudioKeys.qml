pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// StudioKeys — every key and gesture of the picture viewer, on one sheet.
Rectangle {
    id: root
    signal closed()
    readonly property var groups: [
        { t: qsTr("Look around"), keys: [["← →", qsTr("previous or next picture")], ["Home End", qsTr("first or last picture")], ["S", qsTr("start or stop the slideshow")], ["F", qsTr("whole screen or window")], ["Esc", qsTr("back")]] },
        { t: qsTr("Zoom"), keys: [[qsTr("Scroll"), qsTr("zoom where the pointer is")], [qsTr("Drag"), qsTr("move a zoomed picture")], [qsTr("Double-click"), qsTr("real size, or the whole picture")], ["+ −", qsTr("closer or further")], ["0 1", qsTr("whole picture, or real size")]] },
        { t: qsTr("Do something"), keys: [["R", qsTr("rotate")], ["H", qsTr("mirror")], ["X", qsTr("crop")], ["B", qsTr("before and after an upscale")], ["I", qsTr("details")], ["W", qsTr("set as wallpaper")], ["C", qsTr("copy")], ["Del", qsTr("move to trash")]] }
    ]
    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("All keys: %1").arg(groups.map(g => g.keys.map(k => k[0] + " " + k[1]).join(", ")).join(", "))
    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.8)
    MouseArea { anchors.fill: parent; onClicked: root.closed(); onWheel: event => event.accepted = true }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(root.width - 24, sheet.width + 40); height: Math.min(root.height - 24, sheet.height + 40)
        radius: Theme.corner(4); color: Theme.surface; border.width: 1; border.color: Theme.hairline
        clip: true
        Flickable {
            anchors { fill: parent; margins: 20 }
            contentWidth: width; contentHeight: sheet.height
            boundsBehavior: Flickable.StopAtBounds
            Flow {
                id: sheet
                width: Math.min(root.width - 64, 3 * 300 + 48)
                spacing: 24
                Repeater {
                    model: root.groups
                    Column {
                        id: group
                        required property var modelData
                        width: 300; spacing: 8
                        Text { text: group.modelData.t; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeLg; font.weight: Font.Bold }
                        Repeater {
                            model: group.modelData.keys
                            Row {
                                id: line
                                required property var modelData
                                spacing: 8
                                Item { width: 92; height: cap.height; Kbd { id: cap; text: line.modelData[0]; foregroundColor: Theme.text } }
                                Text { anchors.verticalCenter: parent.verticalCenter; text: line.modelData[1]; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd }
                            }
                        }
                    }
                }
            }
        }
    }
}

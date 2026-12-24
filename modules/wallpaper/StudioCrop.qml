pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "StudioViewer.js" as V

// StudioCrop — a frame over the whole picture: drag it, or its corners, choose a shape, and save the part inside as a new file.
Item {
    id: root
    property rect frame                      // where the picture is drawn
    property size pixels                     // its size as it is shown (turned)
    property real screenShape: 16 / 9
    property real shape: 0                   // width / height, 0 = free
    property var area: [0.1, 0.1, 0.8, 0.8]  // x, y, width, height as fractions of the picture
    signal saved(var area)
    signal cancelled()
    // a shape is given in pixels; the fractions it needs depend on the picture's own shape
    readonly property real ratio: shape > 0 && pixels.width > 0 ? shape * pixels.height / pixels.width : 0
    readonly property int outW: Math.round(area[2] * pixels.width)
    readonly property int outH: Math.round(area[3] * pixels.height)

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Crop. The part to keep is %1 × %2. Enter saves it, Escape cancels.").arg(outW).arg(outH)
    function save() { root.saved(root.area) }
    onVisibleChanged: if (visible) { shape = 0; area = [0.1, 0.1, 0.8, 0.8] }
    onRatioChanged: if (ratio > 0) area = V.shapeCrop(area, ratio)

    MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: event => event.accepted = true }

    readonly property real cutX: frame.x + area[0] * frame.width
    readonly property real cutY: frame.y + area[1] * frame.height
    readonly property real wide: area[2] * frame.width
    readonly property real tall: area[3] * frame.height
    component Shade: Rectangle { color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72) }
    Shade { x: 0; y: 0; width: root.width; height: root.cutY }
    Shade { x: 0; y: root.cutY + root.tall; width: root.width; height: root.height - y }
    Shade { x: 0; y: root.cutY; width: root.cutX; height: root.tall }
    Shade { x: root.cutX + root.wide; y: root.cutY; width: root.width - x; height: root.tall }

    Rectangle {
        x: root.cutX; y: root.cutY; width: root.wide; height: root.tall
        color: "transparent"
        border.width: 1; border.color: Theme.signal
        MouseArea {
            property point from
            property var start
            anchors.fill: parent
            cursorShape: Qt.SizeAllCursor
            onPressed: event => { from = mapToItem(root, event.x, event.y); start = root.area }
            onPositionChanged: event => {
                if (!pressed) return
                const p = mapToItem(root, event.x, event.y)
                root.area = V.moveCrop(start, (p.x - from.x) / root.frame.width, (p.y - from.y) / root.frame.height)
            }
        }
    }
    Repeater {
        model: [[0, 0], [1, 0], [0, 1], [1, 1]]
        Rectangle {
            id: corner
            required property var modelData
            x: root.cutX + modelData[0] * root.wide - width / 2
            y: root.cutY + modelData[1] * root.tall - height / 2
            width: 12; height: 12; radius: width / 2
            color: Theme.signal; border.width: 2; border.color: Theme.base
            MouseArea {
                anchors { fill: parent; margins: -10 }
                cursorShape: corner.modelData[0] === corner.modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                onPositionChanged: event => {
                    if (!pressed) return
                    const p = mapToItem(root, event.x, event.y)
                    root.area = V.pullCrop(root.area, corner.modelData[0], corner.modelData[1],
                        (p.x - root.frame.x) / root.frame.width, (p.y - root.frame.y) / root.frame.height, root.ratio)
                }
            }
        }
    }

    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 }
        width: Math.min(root.width - 16, tools.implicitWidth + 20); height: tools.implicitHeight + 12
        radius: Theme.corner(4); color: Theme.base; border.width: 1; border.color: Theme.hairline
        Row {
            id: tools
            anchors.centerIn: parent
            spacing: 4
            Repeater {
                model: [{ t: qsTr("Free"), s: 0 }, { t: qsTr("Screen"), s: root.screenShape }, { t: "16:9", s: 16 / 9 }, { t: "4:3", s: 4 / 3 }, { t: "1:1", s: 1 }, { t: "9:16", s: 9 / 16 }]
                StudioBtn {
                    id: shapeBtn
                    required property var modelData
                    text: modelData.t; active: Math.abs(root.shape - modelData.s) < 0.0001
                    onClicked: root.shape = modelData.s
                }
            }
            Text {
                width: 108; anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignHCenter
                text: root.outW + " × " + root.outH
                color: Theme.text; font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeMd
            }
            StudioBtn { text: qsTr("Save as new picture"); primary: true; onClicked: root.save() }
            StudioBtn { text: qsTr("Cancel"); onClicked: root.cancelled() }
        }
    }
}

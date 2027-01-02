pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.services
import "Collage.js" as C

// CollageLayouts — every collage layout as a small drawing with its name.
GridLayout {
    id: root
    readonly property var collage: WallpaperStudioService.collage
    readonly property var names: [
        { k: "mosaic", t: qsTr("Mosaic") }, { k: "feature", t: qsTr("One large") }, { k: "strips", t: qsTr("Strips") }, { k: "shards", t: qsTr("Shards") },
        { k: "slice", t: qsTr("Steps") }, { k: "rails", t: qsTr("Rails") }, { k: "glitch", t: qsTr("Glitch") }, { k: "editorial", t: qsTr("Ribbons") },
        { k: "prism", t: qsTr("Planes") }, { k: "portal", t: qsTr("Portal") }, { k: "diamond", t: qsTr("Diamond") } ]
    Layout.fillWidth: true
    columns: width < 270 ? 3 : 4
    columnSpacing: 4; rowSpacing: 4
    uniformCellWidths: true
    Repeater {
        model: root.names
        Rectangle {
            id: tile
            required property var modelData
            readonly property bool chosen: root.collage.mode === modelData.k
            readonly property var drawing: C.drawings[modelData.k]
            readonly property color ink: chosen ? Theme.signal : Theme.textSecondary
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            radius: Theme.corner(3)
            color: chosen ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.18) : mouse.containsMouse ? Theme.elevated : Theme.surface
            border.width: chosen ? 1.5 : 1
            border.color: chosen || activeFocus ? Theme.signal : mouse.containsMouse ? Theme.text : Theme.outline
            activeFocusOnTab: true
            Accessible.role: Accessible.RadioButton
            Accessible.name: modelData.t
            Accessible.checked: chosen
            Accessible.onPressAction: root.collage.mode = modelData.k
            Keys.onReturnPressed: root.collage.mode = modelData.k
            Keys.onSpacePressed: root.collage.mode = modelData.k

            Rectangle {
                anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 6 }
                width: 32; height: 18
                color: tile.drawing.behind ? Qt.rgba(tile.ink.r, tile.ink.g, tile.ink.b, 0.3) : "transparent"
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1; fillColor: tile.ink
                        PathMultiline { paths: tile.drawing.parts.map(part => part.concat([part[0]]).map(p => Qt.point(p[0], p[1]))) }
                    }
                }
            }
            Text {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 4 }
                text: tile.modelData.t
                color: tile.chosen ? Theme.signalInk : Theme.text
                font.family: Theme.font; font.pixelSize: Theme.sizeRead; font.weight: Font.Bold
            }
            MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.collage.mode = tile.modelData.k }
        }
    }
}

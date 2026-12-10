pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// WallColorRow — color-filter swatch strip shown when local COLOR sort is active.
Row {
    id: root
    signal picked(int choice)
    signal escapePressed()
    spacing: Theme.spaceXs

    Repeater {
        model: [{ name: "All colours" }].concat(WallpaperService.colorSamples)
        Rectangle {
            id: swatchButton
            required property int index
            required property var modelData
            readonly property bool selected: WallpaperService.colorChoice === index - 1
            width: 30; height: 23; radius: Theme.radiusMd
            color: Theme.elevated
            border.width: selected ? 2 : 1
            border.color: selected ? Theme.signal : Theme.hairline

            Text {
                anchors.centerIn: parent
                visible: swatchButton.index === 0
                text: "ALL"; color: Theme.text; font.family: Theme.font; font.pixelSize: Theme.sizeMd
            }
            Rectangle {
                anchors.fill: parent; anchors.margins: Theme.spaceXs
                visible: swatchButton.index !== 0; radius: Theme.radiusXs
                color: swatchButton.modelData.hue >= 0 ? Qt.hsla(swatchButton.modelData.hue, 0.8, 0.55, 1) : Qt.hsla(0, 0, 0.5, 1)
            }
            PanelAction {
                anchors.fill: parent
                label: swatchButton.modelData.name
                Accessible.description: swatchButton.selected ? "Selected" : ""
                onActivated: root.picked(swatchButton.index - 1)
                Keys.onEscapePressed: root.escapePressed()
            }
        }
    }
}

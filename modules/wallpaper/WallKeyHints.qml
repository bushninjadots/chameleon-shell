pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// WallKeyHints — the wallpaper switcher's keys, spelled out; `spatial` adds the ones only the card views have.
Flow {
    id: root
    property bool spatial: false
    readonly property var keys: [
        { k: "←→↑↓", l: qsTr("Browse") }, { k: "↵", l: qsTr("Apply") }, { k: "V", l: qsTr("Next view") },
        root.spatial ? { k: "G", l: qsTr("Adjust view") } : { k: "Space", l: qsTr("Bigger preview") },
        { k: "O", l: qsTr("Options") }, { k: "E", l: qsTr("Next effect") }, { k: "P", l: qsTr("Try on desktop") },
        { k: "R", l: qsTr("Random") }, { k: "F", l: qsTr("Star") }, { k: "/", l: qsTr("Search") }, { k: "Esc", l: qsTr("Close") }
    ]
    spacing: 8
    Repeater {
        model: root.keys
        Row {
            id: hint
            required property var modelData
            spacing: 4
            Kbd { id: cap; text: hint.modelData.k }
            Text { anchors.verticalCenter: cap.verticalCenter; text: hint.modelData.l; color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead }
        }
    }
}

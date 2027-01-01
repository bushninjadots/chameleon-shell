pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// EditorOptionRow — a labelled set of choices in both live editors: the name in a fixed left column, every choice as a
// chip wide enough for its word, wrapping to more lines when they need it.
Item {
    id: row
    property string title: ""
    property var choices: []             // [{ v, t, hint? }]
    property string current: ""
    property var currents: []            // for a set where several can be on at once
    signal picked(string v)
    width: parent ? parent.width : 0
    implicitHeight: chips.height
    height: implicitHeight
    EditorLabel { y: 6; text: row.title; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    Flow {
        id: chips
        x: 58; width: row.width - x
        spacing: 4
        Repeater {
            model: row.choices
            EditorChip {
                required property var modelData
                width: captionWidth + 16
                text: modelData.t
                hint: modelData.hint || ""
                active: row.currents.length ? row.currents.indexOf(modelData.v) >= 0 : row.current === modelData.v
                onPicked: row.picked(modelData.v)
            }
        }
    }
}

import QtQuick
import qs.services

// NotesHand — one hand of the small clock in the quick note's mark (NotesMark).
Rectangle {
    property real angle: 0
    x: parent.width / 2 - width / 2; y: parent.height / 2 - height
    width: 1.5
    antialiasing: true
    color: Theme.text
    transformOrigin: Item.Bottom
    rotation: angle
}

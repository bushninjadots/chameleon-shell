import QtQuick
import qs.services

// NotesTag — a note's name under its dot in the graph; `must`: the one that is pointed at or open, always there and in the focus colour
NotesText {
    id: tag
    property var n: null                         // the node
    property var at: null                        // where, null for no room
    property bool must: false
    property color ground: Theme.base
    role: "sub"
    visible: tag.at !== null
    x: tag.at ? tag.at.x : 0; y: tag.at ? tag.at.y : 0
    width: Math.min(tag.implicitWidth, tag.must ? 280 : 200)
    text: tag.n ? tag.n.text : ""
    color: tag.must ? Theme.signal : Theme.text
    opacity: tag.must ? 1 : 0.8
    Rectangle { z: -1; visible: tag.must; anchors { fill: parent; leftMargin: -3; rightMargin: -3 } color: tag.ground; opacity: 0.8 }
}

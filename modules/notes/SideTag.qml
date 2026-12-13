import QtQuick
import qs.services
import "../../services/notes/NotesLogic.js" as N

// SideTag — a note's or to-do's window tag as a faint "app · short title" line (NotesLogic.srcLabel). Nothing shows
// for an item without a tag. A click focuses that window if it still exists (NotesService.focusSrc by address); when
// it is gone nothing happens and the tag stays a label. The text is a real Text, muted, never over ink.
Text {
    id: root
    property var src: null                    // the item's src ({ app, title, addr }) or null
    readonly property string label: N.srcLabel(src)
    visible: label !== ""
    text: label
    textFormat: Text.PlainText
    color: Theme.textSecondary
    elide: Text.ElideRight
    maximumLineCount: 1
    font { family: Theme.font; pixelSize: Theme.sizeSm }
    Accessible.role: Accessible.StaticText
    Accessible.name: qsTr("window: %1").arg(label)

    MouseArea {
        width: Math.min(parent.width, root.contentWidth)   // only the text itself: a click beside a short tag hits the row
        height: parent.height
        enabled: root.visible
        cursorShape: Qt.PointingHandCursor
        onClicked: NotesService.focusSrc(root.src)
    }
}

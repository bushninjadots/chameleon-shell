import QtQuick
import qs.modules.island

// NotifSearch — the history's search field: type and the list narrows, Escape empties it (and closes the drawer once empty),
// up and down scroll the list. It starts empty each time the drawer opens.
IslandField {
    id: field
    property bool shown: false
    signal asked(string words)
    signal scrolled(real by)
    placeholder: qsTr("Search notifications…")
    hintStays: true
    onTextChanged: field.asked(field.text.trim())
    onShownChanged: { field.clear(); if (field.shown) Qt.callLater(field.takeFocus) }
    Keys.onUpPressed: field.scrolled(-48)
    Keys.onDownPressed: field.scrolled(48)
    Keys.onPressed: e => {
        if (e.key !== Qt.Key_PageUp && e.key !== Qt.Key_PageDown) return
        field.scrolled(e.key === Qt.Key_PageUp ? -320 : 320)
        e.accepted = true
    }
}

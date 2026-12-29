pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../services/notes/NotesWeb.js" as W

// NotesLinks — lies on the text of a note (a child of its TextEdit): every [[name of a note]] gets a line in the accent and opens that
// note on a click, unless the cursor is in it; its brackets step back. After an open [[ it offers names to finish it.
Item {
    id: links
    required property TextEdit edit
    property string selfId: ""
    property color ink: Theme.base
    property var marks: []                       // { x, y, w, h, id, dim }
    property string asked: ""                    // the words after an open [[
    property bool asking: false
    signal opened(string id)
    signal linked(string id)                     // a name was picked
    anchors.fill: parent

    function _spans(from, to) {                  // the boxes of a stretch of text, one for each line it runs over
        const out = []
        let a = links.edit.positionToRectangle(from), at = from
        for (let i = from + 1; i <= to; i++) {
            const r = links.edit.positionToRectangle(i)
            if (r.y === a.y && i < to) continue
            const end = r.y === a.y ? r : links.edit.positionToRectangle(i - 1)
            if (end.x > a.x) out.push({ x: a.x, y: a.y, w: end.x - a.x, h: a.height })
            a = r; at = i
        }
        return out
    }
    function draw() {
        const t = links.edit.text, out = []
        if (t.indexOf("[[") >= 0) {
            const names = W.titles(NotesService.items), c = links.edit.activeFocus ? links.edit.cursorPosition : -1
            W.links(t).forEach(l => {
                const id = names[l.name.trim().toLowerCase()] || ""
                if (id === "" || id === links.selfId) return
                const inside = c > l.from && c < l.to
                links._spans(l.from + 2, l.to - 2).forEach(b => out.push(Object.assign(b, { id: inside ? "" : id, dim: false, name: l.name })))
                if (!inside) [[l.from, l.from + 2], [l.to - 2, l.to]].forEach(p => links._spans(p[0], p[1]).forEach(b => out.push(Object.assign(b, { id: "", dim: true, name: "" }))))
            })
        }
        links.marks = out
        const w = links.edit.activeFocus ? W.typing(t, links.edit.cursorPosition) : null
        links.asking = w !== null
        links.asked = w ?? ""
    }
    function later() { Qt.callLater(links.draw) }
    function key(e) {
        if (links.asking && e.key === Qt.Key_Escape && pick.open) { links.asking = false; return true }
        return pick.key(e)
    }
    Component.onCompleted: links.later()
    onSelfIdChanged: links.later()
    onWidthChanged: links.later()
    Connections {
        target: links.edit
        function onTextChanged() { links.later() }
        function onCursorPositionChanged() { links.later() }
        function onActiveFocusChanged() { links.later() }
    }
    Connections { target: NotesService; function onItemsChanged() { links.later() } }
    Repeater {
        model: links.marks
        Item {
            id: mark
            required property var modelData
            x: mark.modelData.x; y: mark.modelData.y; width: mark.modelData.w; height: mark.modelData.h
            Rectangle { visible: mark.modelData.dim; anchors.fill: parent; color: links.ink; opacity: 0.68 }
            Rectangle { visible: !mark.modelData.dim; y: parent.height - 1; width: parent.width; height: 1; color: Theme.signal }
            MouseArea {
                anchors.fill: parent
                enabled: mark.modelData.id !== ""
                cursorShape: mark.modelData.id !== "" ? Qt.PointingHandCursor : Qt.IBeamCursor
                Accessible.role: Accessible.Link
                Accessible.name: mark.modelData.name
                Accessible.onPressAction: links.opened(mark.modelData.id)
                onClicked: links.opened(mark.modelData.id)
            }
        }
    }
    NotesPick {
        id: pick
        readonly property rect at: links.edit.cursorRectangle
        visible: links.asking && pick.options.length > 0
        ink: links.ink
        x: Math.max(0, Math.min(pick.at.x, links.width - width))
        y: pick.at.y + pick.at.height + 6
        options: {
            if (!links.asking) return []
            const q = links.asked.trim().toLowerCase()
            return NotesService.items.filter(n => n.id !== links.selfId && W.safeTitle(n.text) && n.text.toLowerCase().indexOf(q) >= 0).slice(0, 6).map(n => ({ id: n.id, text: n.text }))
        }
        onChosen: id => {
            const n = NotesService.items.find(x => x.id === id), c = links.edit.cursorPosition, w = W.typing(links.edit.text, c)
            if (!n || w === null) return
            const tail = links.edit.text.slice(c, c + 2) === "]]"
            links.edit.remove(c - w.length, c + (tail ? 2 : 0))      // edits, not a new text: Ctrl+Z in the note still works
            links.edit.insert(c - w.length, n.text.trim() + "]]")
            links.linked(id)
        }
    }
}

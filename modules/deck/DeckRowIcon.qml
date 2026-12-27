import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.services
import qs.components
import "../../services/deck/DeckRank.js" as Rank

// DeckRowIcon — the picture before a row: the program's own icon when your icon theme has one, else a line icon for what
// the row does. Dim when it is not installed.
Item {
    id: root
    required property var it
    property bool on: false
    readonly property string app: String(it.source === "app" ? it.cls || "" : it.kind === "key" || it.kind === "ipc" || it.source === "chain" || it.source === "run" ? "" : it.bin || "")
    readonly property string path: app.length < 2 ? "" : AppCatalog.iconForEntry(AppCatalog.entryForClass(app)) || Quickshell.iconPath(app.toLowerCase(), true) || ""
    readonly property bool failed: it.source === "run" && it.code !== 0 && it.code !== 130 && it.code !== 143
    width: 16; height: 16
    opacity: it.installed === false ? 0.45 : 1
    IconImage { id: img; anchors.fill: parent; visible: root.path !== "" && status === Image.Ready; source: root.path; asynchronous: true }
    LineIcon {
        anchors.centerIn: parent
        visible: !img.visible
        width: 14; height: 14
        name: Rank.glyph(root.it)
        color: root.failed ? Theme.warning : root.it.source === "run" && root.it.code === 0 ? Theme.nominal : root.on ? Theme.text : Theme.textSecondary
    }
}

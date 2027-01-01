import QtQuick
import qs.services
import qs.components

// DeckOutcome — how a run went and what it said: the background run of this row while it goes (Shift+Enter), or the one
// from History that is selected.
Column {
    id: root
    required property var leaf
    readonly property var it: leaf.it
    readonly property bool past: leaf.isRun
    readonly property bool live: it !== null && DeckService.runId === it.id
    readonly property int code: live ? DeckService.runCode : past ? it.code ?? -2 : -2
    readonly property bool stopped: live ? DeckService.runStopped : code === 130 || code === 143
    readonly property var lines: live ? DeckService.runLines : past ? it.out || [] : []
    visible: live || past
    spacing: 4; topPadding: 4

    ChamLabel {
        visible: root.past && (root.it.said || "") !== ""
        width: parent.width; wrapMode: Text.WrapAnywhere; bottomPadding: 6
        text: "$ " + (root.past ? root.it.said || "" : ""); font.letterSpacing: 0.4
    }
    ChamLabel {
        text: root.code === -1 ? qsTr("Running in background…") : root.code === 0 ? (root.past ? qsTr("✓ It worked") : qsTr("✓ Done"))
            : root.stopped ? qsTr("Stopped") : qsTr("[!] Failed (code %1)").arg(root.code)
        color: root.code === 0 ? Theme.nominal : root.code > 0 && !root.stopped ? Theme.warning : Theme.textSecondary
        font.pixelSize: Theme.sizeRead; font.letterSpacing: 1
    }
    Rectangle {
        width: parent.width; height: outT.implicitHeight + 12; radius: Theme.corner(4)
        color: Theme.base; border.width: 1; border.color: Theme.outline
        Text {
            id: outT
            x: 6; y: 6; width: parent.width - 12
            text: root.lines.length ? root.lines.join("\n") : !root.past ? qsTr("(no output yet)")
                : root.it.tui ? qsTr("It had its own window, so what it showed is not kept.") : qsTr("It said nothing.")
            textFormat: Text.PlainText; wrapMode: Text.WrapAnywhere
            color: Theme.textSecondary; font.family: Theme.font; font.pixelSize: Theme.sizeRead
        }
    }
}

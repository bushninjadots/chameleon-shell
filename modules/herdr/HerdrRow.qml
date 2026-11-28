import QtQuick
import QtQuick.Layouts
import qs.services

// One agent row (Figma §06, 22px): 2px state bar · glyph · agent · workspace (fills, elides) · wait.
// [!] needs you (signal) · ● working (nominal) · ✓ done (muted) · ! error (warning).
Item {
    id: row
    required property var workspace
    property bool selected: false
    signal activated()
    signal hovered()

    readonly property var agent: workspace.top
    readonly property string st: agent.state
    readonly property color accent: st === "needs" ? Theme.signal : st === "fault" ? Theme.warning : st === "working" ? Theme.nominal : Theme.muted
    readonly property string glyph: st === "needs" ? "[!]" : st === "fault" ? "!" : st === "working" ? "●" : st === "done" ? "✓" : "·"

    implicitHeight: 22
    Accessible.role: Accessible.ListItem
    Accessible.name: qsTr("%1, %2, %3 %4").arg(agent.address).arg(workspace.name).arg(st).arg(HerdrService.fmtWait(agent.waitS))

    Rectangle { anchors.fill: parent; color: row.selected ? Theme.elevated : "transparent" }
    RowLayout {
        anchors.fill: parent
        anchors.rightMargin: 6
        spacing: 6
        Rectangle { Layout.preferredWidth: 2; Layout.fillHeight: true; color: row.accent }
        HerdrLabel { text: row.glyph; size: "xs"; color: row.accent; elide: Text.ElideNone }
        HerdrLabel { text: row.agent.address; size: "xs"; color: Theme.muted; elide: Text.ElideNone }
        HerdrLabel {
            Layout.fillWidth: true
            text: row.workspace.name
            color: row.st === "done" || row.st === "idle" ? Theme.muted : Theme.text
        }
        HerdrLabel { text: HerdrService.fmtWait(row.agent.waitS); size: "xs"; color: row.accent; elide: Text.ElideNone }
    }
    HoverHandler { onHoveredChanged: if (hovered) row.hovered() }
    TapHandler { onTapped: row.activated() }
}

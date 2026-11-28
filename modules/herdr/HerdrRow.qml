import QtQuick
import QtQuick.Layouts
import qs.services

// One workspace row (Figma Herdr/WorkspaceRow, 18px): 2px state bar · workspace name (fills, elides) · agent · state + wait.
Item {
    id: row
    required property var workspace
    property bool selected: false
    signal activated()
    signal hovered()

    readonly property var agent: workspace.top
    readonly property string st: agent.state
    readonly property color accent: st === "needs" ? Theme.signal : st === "fault" ? Theme.warning : st === "working" ? Theme.nominal : Theme.muted
    readonly property string wait: HerdrService.fmtWait(agent.waitS)
    readonly property string meta: st === "needs" ? "[!] " + wait : st === "fault" ? "[!] ERR " + wait
                                  : st === "working" ? "RUN " + wait : st === "done" ? "DONE " + wait : "IDLE"

    implicitHeight: 18
    Accessible.role: Accessible.ListItem
    Accessible.name: qsTr("%1, %2, %3").arg(workspace.name).arg(agent.address).arg(meta)

    Rectangle { anchors.fill: parent; color: row.selected ? Theme.elevated : "transparent" }
    RowLayout {
        anchors.fill: parent
        anchors.rightMargin: 6
        spacing: 6
        Rectangle { Layout.preferredWidth: 2; Layout.fillHeight: true; color: row.accent }
        HerdrLabel {
            Layout.fillWidth: true
            text: row.workspace.name
            color: row.st === "done" || row.st === "idle" ? Theme.muted : Theme.text
        }
        HerdrLabel { text: row.agent.address; size: "xs"; color: Theme.muted }
        HerdrLabel { text: row.meta; size: "xs"; color: row.accent }
    }
    HoverHandler { onHoveredChanged: if (hovered) row.hovered() }
    TapHandler { onTapped: row.activated() }
}

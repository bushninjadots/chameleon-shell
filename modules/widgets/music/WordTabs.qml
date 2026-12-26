pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "../games"

// WordTabs — a few words side by side, the chosen one bold with a line under it. For the Your songs and Artist wiki widgets.
Row {
    id: tabs
    required property var host
    property var choices: []                     // [{ v, t }]
    property string current: ""
    property int px: host.plan.meta
    signal picked(string v)
    spacing: 2
    Accessible.role: Accessible.PageTabList
    Repeater {
        model: tabs.choices
        Item {
            id: tab
            required property var modelData
            readonly property bool now: modelData.v === tabs.current
            width: wide.implicitWidth + 16; height: Math.max(28, Math.round(tabs.px * 1.35 + 12))
            Rectangle { anchors.fill: parent; radius: Theme.corner(6); color: tabs.host.words; opacity: act.containsMouse ? 0.13 : 0 }
            GamesLabel { id: wide; visible: false; host: tabs.host; wrapMode: Text.NoWrap; text: tab.modelData.t; font { pixelSize: tabs.px; weight: Font.ExtraBold } }      // the row keeps its places when another one is chosen
            GamesLabel { host: tabs.host; anchors.centerIn: parent; wrapMode: Text.NoWrap; text: tab.modelData.t; font { pixelSize: tabs.px; weight: tab.now ? Font.ExtraBold : Font.Medium } }
            Rectangle { visible: tab.now; x: 8; width: parent.width - 16; height: 2; anchors.bottom: parent.bottom; color: tabs.host.accentPrimary }
            PanelAction { id: act; anchors.fill: parent; enabled: !tabs.host.still; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; label: tab.modelData.t; onActivated: tabs.picked(tab.modelData.v) }
        }
    }
}

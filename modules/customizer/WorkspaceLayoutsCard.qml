pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// WorkspaceLayoutsCard — WINDOWS › LAYOUT: per-workspace layout overrides.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Per-workspace layouts"
    advanced: true
    description: "Override the default tiling layout for a workspace. Default removes the override."
    badge: Object.keys(tab.wl).length + " RULES"
    open: false

    Repeater {
        model: tab.workspaceIds
        RowLayout {
            id: wsRow
            required property int modelData
            readonly property string cur: tab.wl[String(modelData)] || "default"
            Layout.fillWidth: true; spacing: 4
            CustomizerLabel { text: "WS " + String(wsRow.modelData).padStart(2, "0"); color: wsRow.cur === "default" ? Theme.muted : Theme.signal; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 44 }
            CustomizerChoice { text: "DEFAULT"; active: wsRow.cur === "default"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "default") }
            CustomizerChoice { text: "SCROLL"; active: wsRow.cur === "scrolling"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "scrolling") }
            CustomizerChoice { text: "DWINDLE"; active: wsRow.cur === "dwindle"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "dwindle") }
            CustomizerChoice { text: "MASTER"; active: wsRow.cur === "master"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "master") }
        }
    }
}

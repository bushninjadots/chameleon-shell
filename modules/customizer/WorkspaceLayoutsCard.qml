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
    description: "Give one workspace its own layout. DEFAULT follows Window layout above."
    badge: Object.keys(tab.wl).length + " SET"
    open: false

    Repeater {
        model: tab.workspaceIds
        RowLayout {
            id: wsRow
            required property int modelData
            readonly property string cur: tab.wl[String(modelData)] || "default"
            Layout.fillWidth: true; spacing: 4
            CustomizerLabel { text: "Workspace " + wsRow.modelData; color: wsRow.cur === "default" ? Theme.textSecondary : Theme.text; font.pixelSize: Theme.sizeRead; Layout.preferredWidth: 88 }
            CustomizerChoice { text: "DEFAULT"; active: wsRow.cur === "default"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "default") }
            CustomizerChoice { text: "SCROLLING"; active: wsRow.cur === "scrolling"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "scrolling") }
            CustomizerChoice { text: "DWINDLE"; active: wsRow.cur === "dwindle"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "dwindle") }
            CustomizerChoice { text: "MASTER"; active: wsRow.cur === "master"; implicitHeight: 24; onPicked: Hypr.setWorkspaceLayout(wsRow.modelData, "master") }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// WindowLayoutCard — WINDOWS › LAYOUT: the default tiling layout.
CustomizerCard {
    required property var tab   // HyprTab: its h/sc/dw/ma/de/an/wl shorthand, workspaceIds, liveLayout and ctx
    title: "Window layout"
    description: "How windows share the screen. SCROLLING puts them in a sideways strip, DWINDLE halves the space for each new one, MASTER keeps one big window beside the rest."
    badge: (tab.h.layout || "dwindle").toUpperCase() + (tab.h.layout === "scrolling" ? (" · " + Math.round(Number(tab.sc.column_width || 0.65) * 100) + "%") : "")

    CustomizerPicker {
        showLabel: true
        label: qsTr("Layout for all workspaces")
        options: [ { v: "scrolling", t: "SCROLLING" }, { v: "dwindle", t: "DWINDLE" }, { v: "master", t: "MASTER" } ]
        enabled: !Hypr.layoutApplying
        current: tab.h.layout || "dwindle"
        onChose: v => Hypr.setHyprOption("layout", v)
    }

    CustomizerLabel {
        visible: Hypr.layoutFeedback.length > 0
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: Hypr.layoutFeedback + (tab.liveLayout !== tab.h.layout ? " · Focused workspace uses " + tab.liveLayout : "")
        color: Theme.textSecondary
    }

}

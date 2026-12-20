pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// WindowActionsCard — not placed in any tab (unused): one-off commands for the focused scrolling workspace (they change windows, not
// settings, so they left WINDOWS › LAYOUT).
CustomizerCard {
    id: card
    readonly property bool scrolling: Hypr.focusedLayout === "scrolling"
    title: "Window actions"
    badge: String(Hypr.focusedLayout || "").toUpperCase()
    description: card.scrolling ? "Act on the focused scrolling workspace and its focused column."
                                : "These act on a scrolling workspace. The focused one uses " + (Hypr.focusedLayout || "another layout") + "."
    GridLayout {
        enabled: card.scrolling
        opacity: enabled ? 1 : 0.5
        Layout.fillWidth: true; columns: 4; rowSpacing: 3; columnSpacing: 3
        CustomizerChoice { text: "COL +"; hint: "Widen the focused column"; onPicked: Hypr.layoutMsg("colresize +conf") }
        CustomizerChoice { text: "COL −"; hint: "Narrow the focused column"; onPicked: Hypr.layoutMsg("colresize -conf") }
        CustomizerChoice { text: "PROMOTE"; hint: "Move the window into its own column"; onPicked: Hypr.layoutMsg("promote") }
        CustomizerChoice { text: "CENTER"; hint: "Centre the focused column"; onPicked: Hypr.layoutMsg("center") }
        CustomizerChoice { text: "FIT ACT"; hint: "Fit the focused column"; onPicked: Hypr.layoutMsg("fit active") }
        CustomizerChoice { text: "FIT ALL"; hint: "Fit every visible column"; onPicked: Hypr.layoutMsg("fit visible") }
        CustomizerChoice { text: "SWAP ←"; hint: "Swap with the column on the left"; onPicked: Hypr.layoutMsg("swapcol l") }
        CustomizerChoice { text: "SWAP →"; hint: "Swap with the column on the right"; onPicked: Hypr.layoutMsg("swapcol r") }
    }
}

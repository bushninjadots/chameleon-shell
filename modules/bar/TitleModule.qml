import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components

// TitleModule — the focused window as "APP · title"; the text letter-flips in (FlipText) whenever focus or the title
// changes. An empty workspace shows "WORKSPACE 2 · EMPTY". Click opens the
// workspace overview. Holds Hypr.windowUsers only while effectively visible on a bar.
Module {
    id: root
    readonly property var monitor: bar ? Hyprland.monitorFor(bar.screen) : null
    readonly property int wsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
    readonly property var win: Hypr.activeWindow
    readonly property bool here: win && win.workspace && win.workspace.id === root.wsId
    // "org.mozilla.firefox" is Firefox to anyone
    readonly property string cls: { const c = root.here ? String(win["class"] || "window").trim() : "", s = c.slice(c.lastIndexOf(".") + 1) || c; return root.capitals ? c.toUpperCase() : s.charAt(0).toUpperCase() + s.slice(1) }
    readonly property string rawTitle: root.here ? String(win.title || "").trim() : ""
    readonly property bool redundant: root.rawTitle.length === 0 || root.rawTitle.toUpperCase() === root.cls.toUpperCase()
    readonly property string label: root.here
        ? (root.redundant ? root.cls : root.cls + " · " + root.rawTitle)
        : root.word(qsTr("Workspace %1 · empty")).arg(root.wsId)
    readonly property string iconTag: root.here ? root.cls.slice(0, 4) : "--"
    readonly property string stateTag: root.here ? (win.fullscreen ? root.word(qsTr(" · full screen")) : win.floating ? root.word(qsTr(" · floating")) : "") : ""
    readonly property real maxW: root.compactPressure ? 120 : root.density === "full" ? 280 : 170
    tip: root.label + root.stateTag + qsTr(" · click for the workspace overview")
    implicitWidth: well.implicitWidth
    implicitHeight: well.implicitHeight
    activeFocusOnTab: root.bar !== null && !Ui.editMode
    Accessible.role: Accessible.Button
    Accessible.name: "Focused window: " + root.label + root.stateTag + ". Opens the workspace overview"
    Accessible.onPressAction: root.openOverview(true)
    Keys.onSpacePressed: root.openOverview(true)
    Keys.onReturnPressed: root.openOverview(true)

    function openOverview(fromKeyboard) {
        if (root.bar && root.bar.popouts && typeof root.bar.popouts.toggleNamed === "function")
            root.bar.popouts.toggleNamed("overview", Boolean(fromKeyboard))
        else Ui.workspaceOverviewOpen = true
    }

    property bool _held: false
    readonly property bool _want: root.bar !== null && root.effectiveVisible
    on_WantChanged: { if (_want !== _held) { Hypr.windowUsers += _want ? 1 : -1; _held = _want } }
    Component.onCompleted: { if (_want) { Hypr.windowUsers += 1; _held = true } }
    Component.onDestruction: if (_held) { Hypr.windowUsers -= 1; _held = false }

    BarWell {
        id: well
        mod: root
        padX: 9
        hovered: mouse.containsMouse
        pressed: mouse.pressed
        focused: root.activeFocus
        FlipText {
            visible: !root.vertical && root.density !== "icon"
            width: Math.min(implicitWidth, root.maxW)
            value: root.label
            elide: Text.ElideRight
            font.family: Theme.font; font.pixelSize: Theme.sizeSm; font.capitalization: root.capitals ? Font.AllUppercase : Font.MixedCase
            color: root.here ? Theme.text : Theme.textSecondary
        }
        FlipText {
            visible: root.vertical || root.density === "icon"
            value: root.iconTag
            font.family: Theme.font; font.pixelSize: Theme.sizeXs
            color: root.here ? Theme.text : Theme.textSecondary
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; enabled: !Ui.editMode; cursorShape: Qt.PointingHandCursor; onClicked: root.openOverview(false) }
}

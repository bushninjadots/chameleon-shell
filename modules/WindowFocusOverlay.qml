pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// WindowFocusOverlay — click-through layer (empty input mask) that frames windows on the visible workspace.
//   focused window, by geometry.windowFocus.mode:
//     hairline  quiet 1px frame (minimal)
//     clamps    3px signal clamps + [SYS.CHECK // ACTIVE_WINDOW] nameplate + class tag + W×H and XP/Y stamps
//     none      nothing
//   other windows (only when hud.multiWindow is on): 1px hairline + 8px corner ticks + [WIN // class] tab
// Geometry: `hyprctl clients -j` + `activewindow -j`, refreshed on Hyprland window events (debounced).
// Fullscreen windows are never framed.
PanelWindow {
    id: win
    readonly property var wf: ShellState.geometry.windowFocus || {}
    readonly property string mode: wf.mode || "hairline"
    readonly property real pad: wf.padding !== undefined ? wf.padding : 6
    readonly property real thickness: wf.thickness !== undefined ? Number(wf.thickness) : (mode === "clamps" ? 2 : (ShellState.barValue("top", "borderSize") || 1))
    readonly property string focusColorName: wf.color || ""
    readonly property color focusColor: Theme.namedColor(focusColorName, mode === "clamps" ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.45))
    readonly property real focusRadius: ShellState.barValue("top", "cornerRadius") || 0
    readonly property real focusChamfer: Math.min(ShellState.barValue("top", "chamferSize") || 0, 14)
    readonly property real focusAngle: ShellState.barValue("top", "chamferAngle") || 45
    readonly property bool multi: (ShellState.hud || {}).multiWindow === true
    readonly property var mon: Hyprland.monitorFor(screen)

    // [{ addr, x, y, w, h, cls, focused }] in this screen's coordinates
    property var wins: []

    visible: (win.mode !== "none" || win.multi) && win.wins.length > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-focus"
    WlrLayershell.layer: WlrLayer.Top

    Process {
        id: query
        command: ["sh", "-c", "hyprctl activewindow -j; printf '\\n@@@\\n'; hyprctl clients -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("\n@@@\n")
                let act = null, clients = []
                try { act = JSON.parse(parts[0]) } catch (e) {}
                try { clients = JSON.parse(parts[1]) } catch (e) {}
                if (!win.mon) { win.wins = []; return }
                const ws = win.mon.activeWorkspace ? win.mon.activeWorkspace.id : -1
                const sx = win.mon.x, sy = win.mon.y
                const fullscreen = clients.some(c => c.workspace && c.workspace.id === ws && (c.fullscreen || 0) > 0)
                if (fullscreen) { win.wins = []; return }
                win.wins = clients
                    .filter(c => c.mapped !== false && !c.hidden && c.workspace && c.workspace.id === ws && c.monitor === win.mon.id)
                    .map(c => ({ addr: c.address, x: c.at[0] - sx, y: c.at[1] - sy, w: c.size[0], h: c.size[1],
                                 cls: (c.class || "window").toUpperCase(), focused: !!act && act.address === c.address }))
            }
        }
    }
    Timer { id: debounce; interval: 40; onTriggered: if (!query.running) query.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (["activewindowv2", "movewindowv2", "windowtitlev2", "closewindow", "openwindow", "fullscreen",
                 "workspacev2", "focusedmonv2", "changefloatingmode", "resizewindow", "configreloaded"].indexOf(e.name) !== -1)
                debounce.restart()
        }
    }
    // floating windows can be dragged without an event per frame; poll gently while something is shown
    Timer { interval: 500; repeat: true; running: win.wins.length > 0 && win.mode !== "none"; onTriggered: debounce.restart() }
    onMultiChanged: debounce.restart()
    Component.onCompleted: query.running = true

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.8
    }

    Repeater {
        // model = count: frames persist across refreshes, so moves animate instead of flickering
        model: win.wins.length
        Item {
            id: frame
            required property int index
            readonly property var modelData: win.wins[index] || ({ x: 0, y: 0, w: 0, h: 0, cls: "", focused: false })
            readonly property bool focused: modelData.focused
            readonly property bool show: focused ? win.mode !== "none" : win.multi
            readonly property bool heavy: focused && win.mode === "clamps"
            readonly property real p: focused ? win.pad : 2
            visible: show
            // padded, kept inside the screen so edge-to-edge windows still show every corner
            readonly property real x0: Math.max(2, modelData.x - p)
            readonly property real y0: Math.max(2, modelData.y - p)
            x: x0; y: y0
            width: Math.min(win.width - 2, modelData.x + modelData.w + p) - x0
            height: Math.min(win.height - 2, modelData.y + modelData.h + p) - y0
            Behavior on x { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }

            // perimeter: focused in hairline mode, and every unfocused window in multi mode
            AdaptiveContainer {
                anchors.fill: parent
                visible: !frame.heavy
                fillMode: "none"
                borderMode: {
                    if (!frame.focused) return "hairline"
                    const b = ShellState.barValue("top", "border") || "hairline"
                    return (b === "dashed" || b === "glow" || b === "double-bevel") ? b : "hairline"
                }
                borderSize: frame.focused ? win.thickness : 1
                radius: win.focusRadius
                chamfer: win.focusChamfer
                chamferAngle: win.focusAngle
                borderColorName: frame.focused ? win.focusColorName : ""
                strokeColor: frame.focused ? win.focusColor : Theme.hairline
            }
            // ticks on unfocused windows
            CornerBrackets {
                anchors.fill: parent
                visible: !frame.focused
                bracketSize: 6; strokeWidth: 1
                chamfer: Math.min(win.focusChamfer, 3)
                chamferAngle: win.focusAngle
                color: Theme.muted
            }
            Rectangle {
                visible: !frame.focused && frame.height > 60
                x: 6; y: 4; height: 12; width: wtab.implicitWidth + 8
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.85)
                border.width: 1; border.color: Theme.hairline
                Mono { id: wtab; anchors.centerIn: parent; text: "[WIN // " + frame.modelData.cls + "]"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            }

            // heavy clamps on the focused window
            CornerBrackets {
                anchors.fill: parent
                visible: frame.heavy
                bracketSize: 16
                strokeWidth: Math.max(1, win.thickness)
                chamfer: win.focusChamfer > 0 ? Math.min(win.focusChamfer, 6) : 3
                chamferAngle: win.focusAngle
                color: win.focusColor
            }
            Rectangle {
                visible: frame.heavy
                // above the frame, unless that would land on the bar: then just inside the top edge
                x: 10; y: frame.y < 70 ? 4 : -17; height: 14; width: tab.implicitWidth + 12
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
                border.width: 1; border.color: win.focusColor
                Mono { id: tab; anchors.centerIn: parent; text: "[SYS.CHECK // ACTIVE_WINDOW]"; color: win.focusColor; font.pixelSize: Theme.sizeXs }
            }
            Rectangle {
                visible: frame.heavy
                anchors.right: parent.right; anchors.rightMargin: 24; y: frame.y < 70 ? 5 : -15
                height: 12; width: tag.implicitWidth + 10
                color: Theme.textSecondary
                Mono { id: tag; anchors.centerIn: parent; text: frame.modelData.cls; color: Theme.base; font.pixelSize: Theme.sizeXs }
            }
            Mono {
                visible: frame.heavy
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                text: frame.modelData.w + "×" + frame.modelData.h + "   XP " + Math.round(frame.modelData.x) + " / Y " + Math.round(frame.modelData.y)
                color: Theme.muted; font.pixelSize: Theme.sizeXs
            }
        }
    }
}

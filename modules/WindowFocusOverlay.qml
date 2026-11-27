pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// WindowFocusOverlay — click-through layer framing focused & unfocused windows using the unified
// ShellState.geometry.frame contract (none | brackets | hairline | double-bevel | stepped).
// Fullscreen windows are never framed. Hidden cleanly when inactive so Wayland unmaps the surface.
PanelWindow {
    id: win
    readonly property var wf: ShellState.geometry.windowFocus || {}
    readonly property var fc: ShellState.geometry.frame || {}

    // Unified active frame mode (falls back cleanly to legacy windowFocus.mode: clamps -> brackets)
    readonly property string activeMode: {
        if (fc.activeFrameMode) return fc.activeFrameMode
        const leg = wf.mode || "hairline"
        return leg === "clamps" ? "brackets" : leg
    }
    readonly property string unfocusedMode: fc.unfocusedFrameMode || ((ShellState.hud || {}).multiWindow === true ? "ticks" : "none")
    readonly property bool showUnfocused: unfocusedMode !== "none" && ((ShellState.hud || {}).multiWindow === true || fc.unfocusedFrameMode !== undefined)
    readonly property bool linkGeo: fc.linkFrameGeometry !== false

    readonly property real pad: wf.padding !== undefined ? Number(wf.padding) : 6
    readonly property real thickness: wf.thickness !== undefined ? Number(wf.thickness)
                                    : (!linkGeo && fc.frameStrokeWidth !== undefined ? Number(fc.frameStrokeWidth)
                                       : (activeMode === "brackets" ? 2 : (ShellState.barValue("top", "borderSize") || 1)))
    readonly property real bracketLen: fc.bracketLength !== undefined ? Number(fc.bracketLength) : 16
    readonly property string focusColorName: wf.color || ""
    readonly property color focusColor: Theme.namedColor(focusColorName, activeMode === "hairline" ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.5) : Theme.signal)
    readonly property real focusRadius: linkGeo ? (ShellState.barValue("top", "cornerRadius") || 0) : (fc.frameRadius !== undefined ? Number(fc.frameRadius) : 0)
    readonly property real focusChamfer: linkGeo ? Math.min(ShellState.barValue("top", "chamferSize") || 0, 14) : (fc.frameChamfer !== undefined ? Number(fc.frameChamfer) : 8)
    readonly property real focusAngle: ShellState.barValue("top", "chamferAngle") || 45
    readonly property bool showTab: fc.showFrameTab !== false
    readonly property string tabStyle: fc.frameTabStyle || "clipped"
    readonly property bool showCoords: fc.showFrameCoords !== false

    readonly property string outputName: screen ? screen.name : ""
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null

    // [{ addr, x, y, w, h, cls, focused }] in this screen's coordinates
    property var wins: []

    visible: (win.activeMode !== "none" || win.showUnfocused) && win.wins.length > 0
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
    Timer { interval: 500; repeat: true; running: win.wins.length > 0 && (win.activeMode !== "none" || win.showUnfocused); onTriggered: debounce.restart() }
    onShowUnfocusedChanged: debounce.restart()
    Component.onCompleted: query.running = true

    component Mono: Text {
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold; font.letterSpacing: 0.8
    }

    Repeater {
        model: win.wins.length
        Item {
            id: frame
            required property int index
            readonly property var modelData: win.wins[index] || ({ x: 0, y: 0, w: 0, h: 0, cls: "", focused: false })
            readonly property bool focused: modelData.focused
            readonly property bool show: focused ? win.activeMode !== "none" : win.showUnfocused
            readonly property bool heavy: focused && (win.activeMode === "brackets" || win.activeMode === "double-bevel" || win.activeMode === "stepped")
            readonly property real p: focused ? win.pad : 2
            visible: show

            readonly property real x0: Math.max(2, modelData.x - p)
            readonly property real y0: Math.max(2, modelData.y - p)
            x: x0; y: y0
            width: Math.min(win.width - 2, modelData.x + modelData.w + p) - x0
            height: Math.min(win.height - 2, modelData.y + modelData.h + p) - y0
            Behavior on x { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }

            // Perimeter frame: hairline / double-bevel / stepped for focused, hairline for unfocused
            AdaptiveContainer {
                anchors.fill: parent
                visible: frame.focused ? (win.activeMode === "hairline" || win.activeMode === "double-bevel" || win.activeMode === "stepped")
                                       : (win.unfocusedMode === "hairline" || win.unfocusedMode === "ticks")
                fillMode: "none"
                borderMode: frame.focused ? win.activeMode : "hairline"
                borderSize: frame.focused ? win.thickness : 1
                radius: win.focusRadius
                chamfer: win.focusChamfer
                chamferAngle: win.focusAngle
                borderColorName: frame.focused ? win.focusColorName : ""
                strokeColor: frame.focused ? win.focusColor : Theme.hairline
            }

            // Corner ticks on unfocused windows
            CornerBrackets {
                anchors.fill: parent
                visible: !frame.focused && win.unfocusedMode === "ticks"
                bracketSize: 6; strokeWidth: 1
                chamfer: Math.min(win.focusChamfer, 3)
                chamferAngle: win.focusAngle
                color: Theme.muted
            }
            Rectangle {
                visible: !frame.focused && win.showTab && frame.height > 60
                x: 6; y: 4; height: 12; width: wtab.implicitWidth + 8
                radius: win.tabStyle === "pill" ? 6 : 0
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.85)
                border.width: 1; border.color: Theme.hairline
                Mono { id: wtab; anchors.centerIn: parent; text: "[WIN // " + frame.modelData.cls + "]"; color: Theme.muted; font.pixelSize: Theme.sizeXs }
            }

            // Heavy corner clamps on focused window (brackets mode, or subtle reinforcement on double-bevel)
            CornerBrackets {
                anchors.fill: parent
                visible: frame.focused && win.activeMode === "brackets"
                bracketSize: win.bracketLen
                strokeWidth: Math.max(1, win.thickness)
                chamfer: win.focusChamfer > 0 ? Math.min(win.focusChamfer, 6) : 3
                chamferAngle: win.focusAngle
                color: win.focusColor
            }

            // Active window nameplate tab (respects showFrameTab & frameTabStyle)
            Rectangle {
                visible: frame.heavy && win.showTab
                x: 10; y: frame.y < Math.max(54, ShellState.topBarReservedHeight + 22) ? 4 : -17
                height: 14; width: tab.implicitWidth + 12
                radius: win.tabStyle === "pill" ? 7 : 0
                color: win.tabStyle === "pill" ? win.focusColor : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
                border.width: win.tabStyle === "minimal" ? 0 : 1
                border.color: win.focusColor
                Mono {
                    id: tab; anchors.centerIn: parent
                    text: win.tabStyle === "minimal" ? frame.modelData.cls : "[SYS.CHECK // ACTIVE_WINDOW]"
                    color: win.tabStyle === "pill" ? Theme.base : win.focusColor
                    font.pixelSize: Theme.sizeXs
                }
            }
            Rectangle {
                visible: frame.heavy && win.showTab && win.tabStyle !== "minimal"
                anchors.right: parent.right; anchors.rightMargin: 24
                y: frame.y < Math.max(54, ShellState.topBarReservedHeight + 22) ? 5 : -15
                height: 12; width: tag.implicitWidth + 10
                radius: win.tabStyle === "pill" ? 6 : 0
                color: Theme.textSecondary
                Mono { id: tag; anchors.centerIn: parent; text: frame.modelData.cls; color: Theme.base; font.pixelSize: Theme.sizeXs }
            }
            Mono {
                visible: frame.heavy && win.showCoords
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                text: frame.modelData.w + "×" + frame.modelData.h + "   XP " + Math.round(frame.modelData.x) + " / Y " + Math.round(frame.modelData.y)
                color: Theme.hudMuted; font.pixelSize: Theme.sizeXs
            }
        }
    }
}

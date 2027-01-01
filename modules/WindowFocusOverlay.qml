pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "WindowFocusRules.js" as WFR

// WindowFocusOverlay — click-through layer framing focused & unfocused windows using the unified
// ShellState.geometry.frame contract (none | hairline | double-bevel | stepped).
// Fullscreen windows are never framed. Hidden cleanly when inactive so Wayland unmaps the surface.
PanelWindow {
    id: win
    readonly property var wf: ShellState.geometry.windowFocus || {}
    readonly property var fc: ShellState.geometry.frame || {}

    // the frame contract lives in WindowFocusRules.js (checked by tools/frames-check.mjs)
    readonly property var modes: WFR.modes(ShellState.geometry, ShellState.windowLineless)
    readonly property string activeMode: modes.active
    readonly property string unfocusedMode: modes.unfocused
    readonly property bool showUnfocused: modes.showUnfocused
    readonly property var litEdge: WFR.litEdge(ShellState.geometry)
    property var urgent: ({})           // bare addresses of windows asking for attention
    readonly property bool linkGeo: fc.linkFrameGeometry !== false

    readonly property real pad: ShellState.windowFocusPadding
    readonly property real thickness: ShellState.windowFocusStroke
    readonly property bool bezelActive: ShellState.bezelWidth > 0
    readonly property real innerWidth: width - ShellState.bezelLeft - ShellState.bezelRight
    readonly property real innerHeight: height - ShellState.bezelRimTop - ShellState.bezelRimBottom
    readonly property var cutoutInsets: ShellState.bezelFocusInsets(innerWidth, innerHeight)
    readonly property string focusColorName: wf.color || ""
    readonly property color focusColor: Theme.windowLine   // WindowFocusRules.line; unset: the wallpaper colour
    // a pill bar (cornerRadius 999) must not round a window frame into an ellipse: inherited radius caps at 14, like the chamfer
    readonly property real focusRadius: linkGeo ? (bezelActive ? ShellState.bezelEffectiveRadius(innerWidth, innerHeight) : Math.min(ShellState.barValue("top", "cornerRadius") || 0, 14)) : (fc.frameRadius !== undefined ? Number(fc.frameRadius) : 0)
    readonly property real focusChamfer: linkGeo ? (bezelActive ? ShellState.bezelEffectiveChamfer(innerWidth, innerHeight) : Math.min(ShellState.barValue("top", "chamferSize") || 0, 14)) : (fc.frameChamfer !== undefined ? Number(fc.frameChamfer) : 8)
    readonly property real focusAngle: (bezelActive && linkGeo) ? 45 : ShellState.barValue("top", "chamferAngle") || 45
    readonly property bool showTab: modes.showTab
    readonly property string tabStyle: fc.frameTabStyle || "clipped"
    // top of the free space above a frame: the top bar (and bezel rim), in this screen's coordinates
    readonly property real barBottom: ShellState.topBarReservedHeight + (bezelActive ? ShellState.bezelRimTop : 0) + 2

    readonly property string outputName: screen ? screen.name : ""
    readonly property var mon: screen ? Hyprland.monitorFor(screen) : null

    // [{ addr, x, y, w, h, cls, focused }] in this screen's coordinates
    property var wins: []
    // WF-06 / WF-17: where frames must not draw (floating windows above them, window sides past the screen edge)
    readonly property var holes: WFR.frameHoles(wins, litEdge.on ? Math.max(pad, 3 * litEdge.glow) : pad, width, height)
    readonly property var byAddr: { const m = {}; for (const w of wins) m[w.addr] = w; return m }
    // Hyprland's open special workspace (scratchpad) on this monitor by name, "" when closed (activespecialv2)
    property string specialName: ""
    readonly property real gapsIn: Number(Hypr.edgeValue(Hypr.decorationValue("gaps_in", 6), "top"))
    readonly property real hyprRounding: Number(Hypr.decorationValue("rounding", 4))

    visible: ShellState.barGeometryReady && win.wantsWindows && win.wins.length > 0 && !WindowMatch.joined(win.outputName)
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.namespace: "chameleon-focus"
    // Bottom: frames live in the window gaps, under windows and under the bar and its popouts (frames audit, line 466);
    // on Top they could stack above the bar and cut through popout headers
    WlrLayershell.layer: WlrLayer.Bottom

    function syncFromHypr() {
        if (!win.mon) { win.wins = []; return }
        const act = Hypr.activeWindow
        const clients = Hypr.clients || []
        const ws = WFR.frameWorkspace(win.mon.activeWorkspace ? win.mon.activeWorkspace.id : -1, win.specialName)
        const sx = win.mon.x, sy = win.mon.y
        if (WFR.hidesFrames(clients, ws)) { win.wins = []; return }   // true fullscreen only; maximized keeps its frame
        win.wins = WFR.framedClients(clients, ws)
            .filter(c => c.mapped !== false && !c.hidden && c.monitor === win.mon.id)
            .map(c => ({ addr: c.address, x: c.at[0] - sx, y: c.at[1] - sy, w: c.size[0], h: c.size[1],
                         cls: (c.class || "window").toUpperCase(), focused: !!act && act.address === c.address, floating: c.floating === true }))
    }
    Connections {
        target: Hypr
        function onWindowsUpdated() { win.syncFromHypr() }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            const settle = WFR.settleMs(e.name, (Hypr.cfg || {}).animations)   // WF-07: step aside while Hyprland animates
            if (settle > 0 && win.wantsWindows) { win.settling = true; settleTimer.interval = settle; settleTimer.restart() }
            if (win.litEdge.on) win.urgent = WFR.urgentAfter(win.urgent, e.name, e.data, Hypr.activeWindow ? Hypr.activeWindow.address : "")
            if (e.name !== "activespecialv2" || !win.mon) return
            const f = String(e.data).split(",")   // "special:x,special:x,MONITOR"; empty names when it closes
            if (f[f.length - 1] !== win.mon.name) return
            win.specialName = f.length >= 3 ? f[1] : ""
            win.syncFromHypr(); Hypr.refreshWindows()
        }
    }
    property bool settling: false
    Timer { id: settleTimer; onTriggered: win.settling = false }
    // WF-08: drags of the focused floating window. Asked over Quickshell's own socket (no program is started); the full
    // window list is read again only when the window really moved
    readonly property var dragged: win.wantsWindows ? WFR.dragCandidate(win.wins) : null
    readonly property string draggedAt: {
        const o = dragged ? Hyprland.toplevels.values.find(t => t.lastIpcObject?.address === dragged.addr)?.lastIpcObject : null
        return o && o.at && o.size ? [o.at[0] - win.mon.x, o.at[1] - win.mon.y, o.size[0], o.size[1]].join(",") : ""
    }
    onDraggedAtChanged: if (dragged && draggedAt && draggedAt !== [dragged.x, dragged.y, dragged.w, dragged.h].join(",")) Hypr.refreshWindows()
    Timer { interval: 500; repeat: true; running: win.dragged !== null; onTriggered: Hyprland.refreshToplevels() }
    // hold a Hypr window-feed ref only while a frame mode is on
    readonly property bool wantsWindows: activeMode !== "none" || showUnfocused || litEdge.on
    property bool _held: false
    function holdFeed(on) {
        if (on && !_held) { Hypr.windowUsers++; _held = true; syncFromHypr(); Hypr.refreshWindows() }   // another screen may already hold the feed
        else if (!on && _held) { Hypr.windowUsers = Math.max(0, Hypr.windowUsers - 1); _held = false; wins = [] }
    }
    onWantsWindowsChanged: holdFeed(wantsWindows)
    onShowUnfocusedChanged: Hypr.refreshWindows()
    Component.onCompleted: {
        const sp = win.mon && win.mon.lastIpcObject ? win.mon.lastIpcObject.specialWorkspace : null
        win.specialName = sp && sp.name ? String(sp.name) : ""
        holdFeed(wantsWindows); syncFromHypr(); Hypr.refreshWindows()
    }
    Component.onDestruction: holdFeed(false)

    component Mono: Text {
        textFormat: Text.PlainText
        font.family: Theme.font; font.features: Theme.fontFeatures; font.pixelSize: Theme.sizeRead
        font.weight: Font.Bold; font.letterSpacing: 0.8
    }

    Item {
        id: cutout
        x: win.cutoutInsets.left
        y: win.cutoutInsets.top
        width: Math.max(0, win.width - x - win.cutoutInsets.right)
        height: Math.max(0, win.height - y - win.cutoutInsets.bottom)
        clip: win.bezelActive
        // out quickly when a move starts, back once Hyprland's animation has landed (instant with reduced motion)
        opacity: win.settling ? 0 : 1
        // NumberAnimation, not OpacityAnimator: render-thread animators stall while this layer is unmapped (empty workspace)
        Behavior on opacity { NumberAnimation { duration: win.settling ? Theme.animTap : Theme.animQuick; easing.type: Easing.OutCubic } }
        // masked only while there is a hole to cut (a floating window over a frame, or a window past the edge)
        layer.enabled: win.holes.length > 0
        layer.effect: MultiEffect { maskEnabled: true; maskInverted: true; maskSource: holeMask; maskThresholdMin: 0.5; maskSpreadAtMin: 0 }
    }
    Item {
        id: holeMask
        x: cutout.x; y: cutout.y; width: cutout.width; height: cutout.height
        visible: false
        layer.enabled: win.holes.length > 0
        Repeater {
            model: win.holes
            Rectangle {
                required property var modelData
                x: modelData.x - cutout.x; y: modelData.y - cutout.y
                width: modelData.w; height: modelData.h
                color: "white"
            }
        }
    }

    MusicBands { id: heard; wanted: win.litEdge.on && win.litEdge.music && win.visible && win.wins.some(w => w.focused || win.litEdge.showUnfocused); output: win.outputName }
    Repeater {
        parent: cutout
        model: ScriptModel { values: win.litEdge.on ? win.wins.map(w => w.addr) : [] }
        Item {
            id: litSlot
            required property string modelData   // window address
            x: -cutout.x; y: -cutout.y; z: 1
            WindowLitEdge { overlay: win; w: win.byAddr[litSlot.modelData] || ({ x: 0, y: 0, w: 0, h: 0, addr: "", focused: false }); music: heard }
        }
    }

    Repeater {
        parent: cutout
        // keyed by window address (WF-16): a closing window takes its own delegate, the others stay put
        model: ScriptModel { values: win.wins.map(w => w.addr) }
        Item {
            id: frame
            required property string modelData   // window address
            readonly property var w: win.byAddr[modelData] || ({ x: 0, y: 0, w: 0, h: 0, cls: "", focused: false })
            readonly property bool focused: w.focused
            readonly property bool show: focused ? win.activeMode !== "none" : win.showUnfocused
            readonly property bool heavy: focused && (win.activeMode === "double-bevel" || win.activeMode === "stepped")
            // a tiled frame stays inside its half of the gap (WF-09); floating windows keep the full pad
            readonly property real p: focused ? WFR.effectivePad(win.pad, win.gapsIn, w.floating === true) : 2
            readonly property real strokeInset: win.bezelActive ? (focused ? win.thickness : 1) / 2 : 0
            readonly property real x0: Math.max(strokeInset, w.x - p - cutout.x)
            readonly property real y0: Math.max(strokeInset, w.y - p - cutout.y)
            readonly property real x1: Math.min(cutout.width - strokeInset, w.x + w.w + p - cutout.x)
            readonly property real y1: Math.min(cutout.height - strokeInset, w.y + w.h + p - cutout.y)
            readonly property real cornerLimit: Math.min(width, height) * 0.45
            // chips hang above the frame in the free space (bar or the window above); never inside the window over its content
            readonly property real obstacle: WFR.obstacleAbove(w, win.wins, win.barBottom)
            readonly property bool chipsAbove: WFR.chipPlacement(w.y - p, obstacle, 14) === "above"
            readonly property real chamfer: Math.max(0, Math.min(win.focusChamfer, cornerLimit))
            // concentric with Hyprland's rounded window corner when the frame is round (WF-04)
            readonly property real radius: Math.max(0, Math.min(WFR.frameRadius(win.hyprRounding, p, win.linkGeo, win.focusChamfer, win.focusRadius), cornerLimit))
            // when a window gains focus its plate and tag decode in, once
            // (180ms OutCubic; instant with reduced motion via Theme.animMs; nothing runs at rest)
            onFocusedChanged: if (focused) { plateDec.play(); tagDec.play() }
            visible: show && x1 > x0 && y1 > y0
            x: x0; y: y0
            width: Math.max(0, x1 - x0)
            height: Math.max(0, y1 - y0)
            Behavior on x { enabled: !win.bezelActive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
            Behavior on y { enabled: !win.bezelActive; NumberAnimation { duration: Theme.animTap; easing.type: Easing.OutCubic } }
            // width/height snap: animating them rebuilds the AdaptiveContainer outline every frame

            // Perimeter frame: hairline / double-bevel / stepped for focused, hairline for unfocused
            AdaptiveContainer {
                anchors.fill: parent
                visible: frame.focused ? (win.activeMode === "hairline" || win.activeMode === "double-bevel" || win.activeMode === "stepped" || win.activeMode === "glow")
                                       : (win.unfocusedMode === "hairline" || win.unfocusedMode === "ticks")
                fillMode: "none"; lineless: false       // the modes above have asked already
                borderMode: frame.focused ? win.activeMode : "hairline"
                borderSize: frame.focused ? win.thickness : 1
                radius: frame.radius
                chamfer: frame.chamfer
                chamferAngle: win.focusAngle
                borderColorName: frame.focused ? win.focusColorName : ""
                strokeColor: frame.focused ? win.focusColor : Theme.hairline
            }

            Rectangle {
                visible: !frame.focused && win.showTab && frame.chipsAbove && frame.width >= wtab.implicitWidth + 14
                x: 6; y: -14; height: 12; width: wtab.implicitWidth + 8
                radius: win.tabStyle === "pill" ? 6 : 0
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.85)
                border.width: 1; border.color: Theme.hairline
                Mono { id: wtab; anchors.centerIn: parent; text: "[WIN // " + frame.w.cls + "]"; color: Theme.muted; font.pixelSize: Theme.sizeRead }
            }

            Decoder { id: plateDec; enabled: frame.focused && win.showTab; target: win.tabStyle === "minimal" ? frame.w.cls : "[SYS.CHECK // ACTIVE_WINDOW]" }
            Decoder { id: tagDec; enabled: frame.focused && win.showTab; target: frame.w.cls }


            // Active window nameplate tab (respects showFrameTab & frameTabStyle)
            Rectangle {
                visible: frame.heavy && win.showTab && frame.chipsAbove && frame.width >= width + 10
                x: 10; y: -17
                height: 14; width: tab.implicitWidth + 12
                radius: win.tabStyle === "pill" ? 7 : 0
                color: win.tabStyle === "pill" ? win.focusColor : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.92)
                border.width: win.tabStyle === "minimal" ? 0 : 1
                border.color: win.focusColor
                Mono {
                    id: tab; anchors.centerIn: parent
                    text: plateDec.shown   // decodes into place when the window gains focus (R1)
                    color: win.tabStyle === "pill" ? Theme.base : win.focusColor
                    font.pixelSize: Theme.sizeRead
                }
            }
            Rectangle {
                visible: frame.heavy && win.showTab && frame.chipsAbove && win.tabStyle !== "minimal" && frame.width >= width + 24
                anchors.right: parent.right; anchors.rightMargin: 24
                y: -15
                height: 12; width: tag.implicitWidth + 10
                radius: win.tabStyle === "pill" ? 6 : 0
                color: Theme.textSecondary
                Mono { id: tag; anchors.centerIn: parent; text: tagDec.shown; color: Theme.base; font.pixelSize: Theme.sizeRead }
            }
        }
    }
}

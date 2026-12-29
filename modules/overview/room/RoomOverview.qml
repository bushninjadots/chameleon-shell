pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.services
import "RoomMath.js" as RM
import "RoomLayout.js" as RL
import "../canvas/CanvasMath.js" as CM
import "../canvas/CanvasSearch.js" as CS

// RoomOverview — the dark room, the workspace overview you step back into (layout.overviewLook "room"). Your real windows
// hang in depth, the wallpaper goes dark and one cool light follows the pointer. A plain Item with the inputs and signals of
// CanvasOverview, so WorkspaceOverview and the offscreen check host either. Motion: RoomMotion; places: RoomMath.
Item {
    id: root
    property bool open: false
    property bool live: true
    property var workspaces: []
    property var takenIds: []                  // every workspace id on every monitor (for the new one's id)
    property var clients: []
    property int activeId: -1
    property string focusedAddress: ""
    property var screenRect: ({ x: 0, y: 0, w: 1920, h: 1080 })
    property var reserved: [0, 0, 0, 0]
    property string wallpaper: ""
    property string outputName: "DP-1"
    property var appsList: []
    property var asks: null                    // the agent that waits for you: { addr, app, text }
    property var frame: null                   // the inside of the screen frame { x0, y0, x1, y1, outline, below }; the frame, its notches and widgets stay in view around the room
    property real rounding: 0                  // the windows' own corners, as Hyprland rounds them

    property bool tiling: true                 // the dwindle layout, where a window can be put on any side of another or into its tabs
    property bool splitsFree: true             // it splits any way you like (dwindle:preserve_split), not only along the longer side

    signal closeRequested()
    signal goWorkspace(int id)
    signal focusWindow(string addr)
    signal moveWindow(string addr, int wsId, string mode)
    signal closeWindowRequested(string addr)
    signal launchApp(string appId)
    signal runCapture(string kind)

    property string phase: "idle"              // idle | waiting (for the first pictures) | room | closing
    readonly property bool shown: open || phase !== "idle"
    readonly property real clock: phase === "idle" ? 0 : Math.max(0.01, motion.veil)
    readonly property bool running: live && shown && phase !== "waiting"
    readonly property bool framed: frame !== null
    readonly property var hole: frame || ({ x0: 0, y0: 0, x1: width, y1: height, outline: "" })
    readonly property bool ink: !InkLevel.plain && (ShellState.layout || {}).overviewInk !== "off"
    property int spared: 0                     // the dust was too much for this graphics card: 1 less of it, 2 only a torn edge (RoomMotion)
    readonly property int dustSteps: !ink ? 0 : spared > 0 ? (spared > 1 ? 1 : 24) : InkLevel.light || BatteryWatch.discharging || (ShellState.layout || {}).overviewInk === "subtle" ? 40 : 72

    // ── what is there ──
    readonly property var wsList: CM.workspaceList(workspaces, activeId, takenIds, 12)
    readonly property int newId: { const w = wsList.find(w => w.isNew); return w ? w.id : -1 }
    readonly property var wins: {
        const all = RM.windows(clients, screenRect), ids = wsList.map(w => w.id), out = {}
        for (const a in all) if (ids.indexOf(all[a].ws) >= 0) out[a] = all[a]
        return out
    }
    function idxOf(id) { return wsList.findIndex(w => w.id === id) }
    function countOn(id) { return RM.countOn(wins, id) }
    function planeBack(id) { return Math.abs(idxOf(id) - frontIdx) > 1 }

    // ── which one you face ── kept by id, so one that comes or goes cannot turn you around
    property int selectedId: -1
    readonly property int frontIdx: { const at = idxOf(selectedId); return at >= 0 ? at : Math.max(0, idxOf(activeId)) }
    readonly property int frontId: wsList[frontIdx] ? wsList[frontIdx].id : -1
    property string keyWin: ""                 // a window picked with the keyboard, on the workspace in front
    readonly property string pickAddr: keyWin && wins[keyWin] && wins[keyWin].ws === frontId ? keyWin : ""
    function face(i) { if (i >= 0 && i < wsList.length) { keyWin = ""; closeAddr = ""; selectedId = wsList[i].id } }
    property string closeAddr: ""              // a closer look at one window: it comes right up to you (Space, or the right button held)
    readonly property string nearAddr: open && !searching && !heldAddr && wins[closeAddr] ? closeAddr : ""
    function turn(step) { face(RM.clamp(frontIdx + step, 0, wsList.length - 1)) }

    // ── search ──
    property string query: ""
    property int selIdx: 0
    onQueryChanged: { selIdx = 0; closeAddr = "" }
    readonly property bool searching: open && query.trim() !== ""
    readonly property var matches: searching ? CS.filterMatches(wsList, clients, appsList, query, "ALL").filter(m => ["edit", "hud", "fold"].indexOf(m.cmdId) < 0) : []
    readonly property var match: matches.length ? matches[Math.min(selIdx, matches.length - 1)] : null
    readonly property int foundWs: match && match.wsId > 0 && idxOf(match.wsId) >= 0 ? match.wsId : -1
    readonly property string foundAddr: match && wins[match.addr] ? match.addr : ""

    // ── the pointer ── the light is where it is; until it moves it hangs over the middle
    property point pointer: Qt.point(-1, -1)
    readonly property point lamp: pointer.x < 0 ? Qt.point(width / 2, height * 0.4) : pointer
    property string hoverAddr: ""
    property int hoverWs: -1
    property var drag: null                    // { addr, from, x0, y0, moved }
    readonly property string heldAddr: drag && drag.moved ? drag.addr : ""
    property int dropWs: -1
    property string dropMode: "split"          // split | stack | float, or left | right | up | down | tab of the window dropOn
    property string dropOn: ""
    readonly property bool landing: heldAddr !== "" && actions.landing.running      // let go: on its way to its new place
    // what the workspaces will look like: the windows make room before you let go
    readonly property var plan: heldAddr && tiling ? RL.plan(wins, heldAddr, dropWs, dropOn, dropMode, screenRect, splitsFree) : null
    function fitOf(id) { for (const a in wins) if (wins[a].ws === id) return wins[a].fit; return 1 }

    // ── how a window looks for what is going on: [x, y, forward, w, h, shade, blur, hot] ──
    function ownPose(w) {
        const U = width / 1920, back = planeBack(w.ws)
        const r = plan && plan.rects[w.addr] || w
        let fwd = 0, shade = back ? 0.98 : 1.08, blur = back ? 0 : -0.6, hot = 0
        if (phase === "closing") { shade = 1; blur = -0.6 }
        else if (heldAddr === w.addr) { shade = 1.12; hot = 1 }
        else if (heldAddr && dropMode === "tab" && dropOn === w.addr) { shade = 0.7; blur = 0.4 }
        else if (nearAddr) {
            if (w.addr === nearAddr) { shade = 1.14; hot = 1 }
            else { shade = 0.3; blur = 2 }
        } else if (searching) {
            if (w.addr === foundAddr) { fwd = -220 * U; shade = 1.16; hot = 1 }
            else if (w.ws === foundWs) { shade = foundAddr ? 0.7 : 1.1; blur = foundAddr ? 0.6 : -0.6 }
            else { shade = 0.34; blur = 2.2 }
        } else {
            if (asks && asks.addr === w.addr) { fwd = -300 * U; shade = 1.14; hot = 0.85 }
            if (w.addr === pickAddr) { fwd = -200 * U; hot = 1 }
            else if (w.addr === focusedAddress && w.ws === frontId && !pickAddr) hot = Math.max(hot, 0.4)
            if (w.addr === hoverAddr && !drag) { fwd -= 60 * U; shade += 0.08 }
        }
        return [r.x, r.y, fwd, r.w, r.h, shade, blur, hot]
    }
    // any of this changed: the same moment may change several, so look once
    readonly property var layoutKey: [wins, wsList, frontIdx, foundWs, foundAddr, searching, pickAddr, hoverAddr, heldAddr, nearAddr, landing, plan, focusedAddress, asks, width, height]
    onLayoutKeyChanged: Qt.callLater(settle)
    function settle() { if (shown && motion._begun) motion.retarget() }
    onPointerChanged: motion.wake()

    // ── opening and closing ──
    readonly property alias motion: motionItem
    RoomMotion { id: motionItem; ov: root }
    onOpenChanged: {
        if (open) {
            if (phase === "idle") {
                selectedId = activeId; keyWin = ""; pointer = Qt.point(-1, -1); phase = "waiting"
                patience.restart(); pictureSoon()
            } else { selectedId = activeId; phase = "room"; motion.wake(); settle() }
            input.forceActiveFocus()
        } else if (phase !== "idle") {
            actions.cancel()
            const to = goingTo > 0 ? goingTo : activeId
            goingTo = -1; hoverAddr = ""; keyWin = ""; closeAddr = ""
            if (phase === "waiting") { finished(); return }
            phase = "closing"; selectedId = to
            motion.retarget(); motion.wake()
        }
    }
    property int goingTo: -1                   // the workspace you walk into, before Hyprland has switched to it
    function start() {
        if (phase !== "waiting") return
        patience.stop(); phase = "room"
        const to = selectedId                  // a key was already pressed: from the desktop first, then turn
        selectedId = activeId; motion.begin(); selectedId = to; motion.wake()
    }
    // the windows in front must have their pictures before they cover the real ones; a blink at most
    function pictureCame() {
        if (phase !== "waiting") return
        for (let i = 0; i < sheets.count; i++) { const s = sheets.itemAt(i); if (!s || s.win && s.win.ws === activeId && !s.ready) return }
        if (sheets.count >= Object.keys(wins).length && sheets.count > 0) start()
    }
    function pictureSoon() { Qt.callLater(pictureCame) }
    Timer { id: patience; interval: 160; onTriggered: root.start() }
    function finished() { phase = "idle"; motion.reset(); query = ""; hoverWs = -1; actions.cancel() }

    readonly property alias actions: actionsApi
    RoomActions { id: actionsApi; ov: root }
    RoomKeys { id: keysApi; ov: root }
    function handleKey(e) { return keysApi.handleKey(e) }

    // ── the room ──
    readonly property alias input: search.input
    Accessible.role: Accessible.Pane
    Accessible.name: qsTr("Workspace overview")
    opacity: motion.veil
    // what the frame leaves open, as a picture: the shaders draw nothing outside it
    Item {
        id: openShape
        anchors.fill: parent
        Rectangle { anchors.fill: parent; visible: root.hole.outline === ""; color: Theme.text }
        Shape {
            anchors.fill: parent; visible: root.hole.outline !== ""; preferredRendererType: Shape.CurveRenderer
            ShapePath { fillColor: Theme.text; strokeColor: "transparent"; PathSvg { path: root.hole.outline } }
        }
    }
    readonly property alias opening: openTex
    ShaderEffectSource { id: openTex; width: 1; height: 1; visible: false; sourceItem: openShape; hideSource: true; smooth: true }
    // the room itself. Once it stands still it is kept as one picture, so the music's line and the numbers, which go on
    // moving, do not draw the wallpaper and every window again with each step
    Item {
        id: stage
        anchors.fill: parent; z: -100000
        readonly property bool kept: root.phase === "room" && !motionItem.awake && !root.drag
        layer.enabled: kept
        RoomBackdrop { anchors.fill: parent; ov: root; z: -100000 }
        Repeater { model: ScriptModel { values: root.wsList.map(w => w.id) } RoomPlace { required property int modelData; ov: root; wsId: modelData } }
        Repeater {
            id: sheets
            model: ScriptModel { values: root.shown ? Object.keys(root.wins) : [] }
            onItemAdded: root.pictureSoon()
            RoomWindow { required property string modelData; ov: root; addr: modelData }
        }
        RoomDrop { ov: root }
    }
    // behind the windows while they move, on the kept picture when nothing can lie over it
    RoomLine { id: musicLine; ov: root; parent: stage.kept ? root : stage }
    readonly property real music: musicLine.shown       // the visualiser line is there
    readonly property alias costs: costsItem
    RoomCost { id: costsItem; ov: root }
    MouseArea {
        id: mouse
        anchors.fill: parent; z: -99999
        enabled: root.open
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: root.searching ? Qt.ArrowCursor : root.heldAddr ? Qt.ClosedHandCursor : root.hoverAddr || root.hoverWs > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
        property real turned: 0
        onPositionChanged: m => { if (m.x !== root.pointer.x || m.y !== root.pointer.y) root.actions.move(m.x, m.y, m.modifiers) }
        onPressed: m => root.actions.press(m.x, m.y, m.button)
        onReleased: m => root.actions.release(m.x, m.y, m.button)
        onCanceled: root.actions.cancel()
        onWheel: w => {
            turned += w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x
            if (Math.abs(turned) >= 120) { const s = turned > 0 ? -1 : 1; turned = 0; if (root.searching) keysApi.choose(s); else if (root.nearAddr) keysApi.next(s); else root.turn(s) }
        }
    }
    RoomSearch { id: search; anchors.fill: parent; z: 20000; ov: root }
    RoomSwell { z: 19000; ov: root }
    RoomFoot { anchors.fill: parent; z: 20001; ov: root }
}

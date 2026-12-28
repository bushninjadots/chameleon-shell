import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.activity
import "./NotchFit.js" as NotchFit

// NotchActivity — the activity pop-up of a bar with a notch: the notch itself grows down and out into it and back, one
// outline all the way (no panel hung under it). NotchMotionHost adds `tick` to the first bay like NotchTicker's.
// While it is on it takes notifications and songs over from the ticker; lyrics stay the ticker's.
// Click: what it is about (ActivityService.activateCurrent, or that module's own panel). Right click: away with it.
Item {
    id: na
    required property var bar
    required property Item hostBox
    required property var ticker
    anchors.fill: parent

    readonly property bool armed: ActivityService.enabled && Boolean(bar && bar.activeBar && !bar.isRuler && !bar.pillMode && bar.baseNotches && bar.baseNotches.length > 0)
    function handles(kind) { return armed && ActivityService.hasEvent(kind) }
    // a panel of the bar, the Control Center and the editor go first
    readonly property bool blocked: Ui.editMode || Boolean(bar && ((bar.popouts && bar.popouts.open) || (bar.bentoView || "") !== "" || bar.herdrPinned))
    readonly property bool open: armed && !blocked && presence.phase !== "none" && (presence.isNews || !(bar.news && bar.news.opens))      // what only stays up steps aside for the voice

    UsersDemand { service: ActivityService; active: na.armed }
    UsersDemand { service: MprisService; active: na.open && presence.mode === "media" }

    ActivityPresence {
        id: presence
        on: na.armed; bar: na.bar; over: over.hovered
        visual: na.armed && ActivityService.visualiserStays && ContextProfile.allows("music", ""); lyrics: visual && ActivityService.lyricsEnabled
        focusedScreen: !na.bar || !na.bar.screen || !Hyprland.focusedMonitor || na.bar.screen.name === Hyprland.focusedMonitor.name
    }

    property real p: open ? 1 : 0
    Behavior on p { NumberAnimation { duration: Theme.animMs(na.open ? 260 : 180); easing.type: na.open ? Easing.OutCubic : Easing.InCubic } }

    // ── room ──
    readonly property var restBay: armed ? NotchFit.bay(bar.baseNotches[0], hostBox.width) : null
    readonly property real sidePad: 8
    readonly property real round: restBay && restBay.radius > 0 ? Math.max(restBay.radius, Math.min(18, restBay.radius * 1.7)) : 0   // a deeper bay, rounder corners
    readonly property real shoulder: restBay ? restBay.slope + round + sidePad : 0
    readonly property bool slim: presence.phase === "slim"
    property bool _slim: false              // kept while it closes
    onSlimChanged: if (open) _slim = slim
    onOpenChanged: if (open) _slim = slim
    readonly property real bandH: Math.ceil(face.implicitHeight) + (_slim ? 8 : 20)
    readonly property real wantDepth: ticker.occDepth + bandH
    readonly property real wantW: Math.min(hostBox.width * 0.5, face.implicitWidth + 2 * shoulder)
    // while it is up, a change of size travels too
    property real depthNow: wantDepth
    property real widthNow: wantW
    Behavior on depthNow { enabled: na.p > 0.5; NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
    Behavior on widthNow { enabled: na.p > 0.5; NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
    readonly property var tick: p > 0.001 ? ({ p: p, depth: 0, totalDepth: depthNow, width: widthNow, radius: round }) : null
    readonly property real maxDepth: armed ? Math.max(110, wantDepth) : 0       // the surface keeps room for the tallest one

    readonly property var liveBay: armed && bar.notchList.length > 0 ? NotchFit.bay(bar.notchList[0], hostBox.width) : null
    readonly property var band: NotchFit.tickerBand(liveBay, ticker.occDepth, Math.ceil(face.implicitHeight), bar ? bar.barH : 34, sidePad, Boolean(bar && bar.isBottom))

    // the moving screen frame keeps close to the grown notch, so its line is the pop-up's outline (NotchFrameBack). Over a window
    // it lies still there, right under the outline drawn above the window. A bar off the frame hangs its pop-up like a panel.
    property bool overWindows: false
    FrameLinkReporter {
        bar: na.bar; part: "notch"
        value: {
            if (na.p <= 0.001 || !na.liveBay || !na.restBay) return null
            const b = na.bar, l = na.liveBay, c = na.hostBox.x + l.cx, fused = b.frameMode === "fused"
            if (fused) return { x0: c - l.width / 2, x1: c + l.width / 2, reach: 0, amount: na.p, still: na.overWindows }
            const grown = Math.max(0, b.notchDepth - na.restBay.depth), off = b.isBottom ? b.height - na.hostBox.y - na.hostBox.height : na.hostBox.y
            return { x0: c - l.width / 2 - 8, x1: c + l.width / 2 + 8, edge: off + b.barH + na.restBay.depth, reach: grown / na.p, grown: grown, amount: na.p }
        }
    }

    // the parts of the grown surface beside the notch: DynamicBar lets clicks there through to the windows
    readonly property bool cut: p > 0.001 && armed
    readonly property real cutY: bar && !bar.isBottom ? bar.barH + restBay_depth : 0
    readonly property real restBay_depth: restBay ? restBay.depth : 0
    readonly property real half: Math.max(restBay ? restBay.width : 0, wantW) / 2 + 4
    readonly property alias leftOf: leftGap
    readonly property alias rightOf: rightGap
    Item { id: leftGap; y: na.cutY; width: na.cut && na.restBay ? Math.max(0, na.restBay.cx - na.half) : 0; height: na.cut ? Math.max(0, na.wantDepth - na.restBay_depth) : 0 }
    Item { id: rightGap; y: na.cutY; x: na.cut && na.restBay ? na.restBay.cx + na.half : 0; width: na.cut ? Math.max(0, na.hostBox.width - x) : 0; height: leftGap.height }

    readonly property var _panelOf: ({ volume: "volume", charging: "battery", timer: "time", recording: "record" })
    function activate() {
        if (ActivityService.activateCurrent()) return
        if (presence.mode === "media") { Ui.musicOpen = true; return }
        const name = _panelOf[presence.mode] || ""
        if (name && bar.popouts && bar.popouts.triggers.some(t => t.name === name)) { ActivityService.clearTransient(); bar.popouts.toggleNamed(name) }
    }

    function sendAway() { if (presence.mode === "media" && !presence.isNews) presence.away = String(MprisService.title); ActivityService.clearTransient() }

    Item {
        id: box
        visible: na.p > 0.01 && na.band.width > 24
        x: na.band.x; width: na.band.width
        y: bar && bar.isBottom ? Math.round((na.bandH - face.implicitHeight) / 2) : na.bar ? na.bar.barH + na.ticker.occDepth + Math.round((na.bandH - face.implicitHeight) / 2) - 2 : 0
        height: Math.max(0, Math.min(face.implicitHeight, na.band.bandDepth))
        clip: true
        opacity: Math.max(0, Math.min(1, (na.p - 0.4) / 0.6))
        activeFocusOnTab: visible
        Accessible.role: Accessible.Button
        Accessible.name: presence.shown ? [presence.shown.title, presence.shown.sub, presence.shown.trail].filter(s => s).join(", ") : ""
        Accessible.onPressAction: na.activate()
        Keys.onReturnPressed: na.activate()
        Keys.onSpacePressed: na.activate()
        Keys.onEscapePressed: na.sendAway()

        HoverHandler { id: over; blocking: false }
        TapHandler { onTapped: na.activate() }
        TapHandler { acceptedButtons: Qt.RightButton; onTapped: na.sendAway() }
        ActivityFace {
            id: face
            width: parent.width; height: implicitHeight
            view: presence.shown; slim: na._slim; strip: true; output: na.bar ? na.bar.outputName : ""; hovered: over.hovered
            maxW: Math.max(160, Math.min(400, na.hostBox.width * 0.5 - 2 * na.shoulder))
            onStopped: CaptureService.recordToggle("screen")
            onJumped: address => { HerdrService.jumpToAgent(address, true); ActivityService.clearTransient() }
            onDismissed: ActivityService.clearTransient()
        }
    }
    QtObject {
        id: hold     // under the pointer it stays
        readonly property bool want: na.open && over.hovered
        property bool _held: false
        function sync() { if (want !== _held) { _held = want; ActivityService.setHoldPause(want ? 1 : -1) } }
        onWantChanged: sync()
        Component.onDestruction: if (_held) ActivityService.setHoldPause(-1)
    }
}

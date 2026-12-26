import QtQuick
import qs.services
import qs.components
import qs.modules.activity

// ActivityPillBody — the activity pop-up inside BarPopoutStage, for bars without a notch (islands, pill, full, frameless)
// when layout.activityPill.enabled is true. The same face as in a notch (activity/ActivityFace).
Item {
    id: root
    required property var popouts
    required property bool active
    required property bool cockpit

    readonly property string mode: presence.mode
    readonly property string title: ""
    readonly property string meta: ""
    readonly property real panelW: Math.ceil(face.implicitWidth) + 24
    implicitHeight: face.implicitHeight

    UsersDemand { service: MprisService; active: root.active && root.mode === "media" }
    UsersDemand { service: LyricsService; active: root.active && ActivityService.lyricsEnabled && MprisService.playing }
    ActivityPresence { id: presence; bar: root.popouts ? root.popouts.bar : null }

    // setHoldPause takes a delta: hold once while this island is open and under the pointer or pinned
    QtObject {
        readonly property bool want: root.active && (over.hovered || Boolean(root.popouts && root.popouts.pinned))
        property bool _held: false
        function sync() { if (want !== _held) { _held = want; ActivityService.setHoldPause(want ? 1 : -1) } }
        onWantChanged: sync()
        Component.onCompleted: sync()
        Component.onDestruction: { if (_held) ActivityService.setHoldPause(-1); _held = false }
    }

    Accessible.role: Accessible.Button
    Accessible.name: presence.shown ? [presence.shown.title, presence.shown.sub, presence.shown.trail].filter(s => s).join(", ") : ""
    Accessible.onPressAction: root.activate()
    function activate() { if (ActivityService.activateCurrent()) root.popouts.close() }

    HoverHandler { id: over; blocking: false }
    TapHandler { onTapped: root.activate() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: { root.popouts.close(); ActivityService.clearTransient() } }
    ActivityFace {
        id: face
        width: root.width; height: implicitHeight
        view: presence.shown; slim: presence.phase === "slim"; hovered: over.hovered; maxW: 400
        onStopped: CaptureService.recordToggle("screen")
        onJumped: address => { HerdrService.jumpToAgent(address, true); root.popouts.close(); ActivityService.clearTransient() }
        onDismissed: { root.popouts.close(); ActivityService.clearTransient() }
    }
}

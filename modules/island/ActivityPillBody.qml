import QtQuick
import qs.services
import qs.components
import qs.modules.activity
import qs.modules.news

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
    // as wide as the island it hangs from, or clearly wider: a few px more leave no room for the shoulders between them
    readonly property var hangs: root.popouts ? root.popouts.hostBounds : null
    readonly property real hostW: hangs && !root.popouts.continuousBar ? Math.max(0, hangs.x2 - hangs.x1) : 0
    readonly property real wantW: Math.ceil(told ? news.implicitWidth : face.implicitWidth) + 24
    readonly property real panelW: hostW < 200 || hostW > 440 || wantW > hostW + 40 ? wantW : wantW <= hostW ? hostW : hostW + 40
    implicitHeight: told ? news.implicitHeight : face.implicitHeight
    // the spoken news takes the panel while a voice talks (modules/news); what has just happened goes first
    readonly property var bar: popouts ? popouts.bar : null
    readonly property bool toldNow: Boolean(bar && bar.news && bar.news.opens) && !(ActivityService.enabled && presence.isNews && presence.phase !== "none")
    property bool told: false
    property bool _card: false
    property string _look: "edge"
    function keep() { if (active) { told = toldNow; if (told) { _card = NewsVoice.card; _look = NewsVoice.look } } }      // kept while it closes
    onToldNowChanged: keep()
    onActiveChanged: keep()
    Component.onCompleted: keep()
    Connections { target: NewsVoice; function onCardChanged() { root.keep() } }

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

    Accessible.role: Accessible.Button; Accessible.ignored: root.told
    Accessible.name: presence.shown ? [presence.shown.title, presence.shown.sub, presence.shown.trail].filter(s => s).join(", ") : ""
    Accessible.onPressAction: root.activate()
    function activate() { if (ActivityService.activateCurrent()) root.popouts.close() }

    HoverHandler { id: over; blocking: false }
    TapHandler { enabled: !root.told; onTapped: root.activate() }
    TapHandler { enabled: !root.told; acceptedButtons: Qt.RightButton; onTapped: { root.popouts.close(); ActivityService.clearTransient() } }
    NewsFace {
        id: news
        visible: root.told
        width: root.width; height: implicitHeight
        here: root.active && root.told; card: root._card; look: root._look; upturned: Boolean(root.bar && root.bar.isBottom)
    }
    ActivityFace {
        id: face
        visible: !root.told
        width: root.width; height: implicitHeight
        view: presence.shown; slim: presence.phase === "slim"; output: String((root.popouts && root.popouts.bar && root.popouts.bar.outputName) || ""); hovered: over.hovered; maxW: 400
        onStopped: CaptureService.recordToggle("screen")
        onJumped: address => { HerdrService.jumpToAgent(address, true); root.popouts.close(); ActivityService.clearTransient() }
        onDismissed: { root.popouts.close(); ActivityService.clearTransient() }
    }
}

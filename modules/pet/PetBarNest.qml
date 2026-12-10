pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// PetBarNest — Cham moves into an empty gap of the top bar for a while (chameleon-til). He walks to the nearer screen
// edge, climbs it, crawls under the bar to below the gap, hops up into it at bar size, then lives there: strolls the
// gap, looks at the islands, naps, bops while music plays, watches the prism roll, and grins when clicked. Then he
// drops back to the floor. A full-screen Top layer whose only input region is Cham himself. Emits finished(landX).
// Reduced motion: he fades in, sits still in the gap and fades out.
PanelWindow {
    id: root
    required property real startX          // his centre on the floor, screen-local
    required property real floorY
    required property var gap               // { x0, x1, y, h }: the free span of the bar and its band centre
    property color skinColor: Theme.prismTertiary
    readonly property bool reduced: Theme.reducedMotion
    signal finished(real landX)

    readonly property real sw: screen ? screen.width : 1920
    readonly property bool leftSide: startX < sw / 2
    readonly property real edgeX: leftSide ? 26 : sw - 26
    readonly property real small: Math.max(0.4, Math.min(0.62, gap.h / 58))   // his body fits the bar band
    readonly property real homeX: (gap.x0 + gap.x1) / 2
    readonly property real underY: gap.y + gap.h / 2 + 26                       // crawling upside down under the bar
    readonly property real turn: leftSide ? 1 : -1
    function travel(d) { return Theme.animMs(Math.max(260, Math.abs(d) / 380 * 1000)) }

    property real px: startX
    property real py: floorY
    property real rot: 0
    property real size: 1
    property real face: 1                   // 1 looking right, -1 left
    property real gait: 0
    property bool walking: true
    property bool living: false
    property real look: 0
    property string eyes: "open"
    property real bop: 0
    property real hopY: 0

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: root.living ? hit : null }   // click-through until he has moved in
    WlrLayershell.namespace: "chameleon-pet-nest"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Item {
        id: actor
        x: root.px - 40; y: root.py - 46 + root.hopY      // PetBody's centre is (40, 46)
        width: 80; height: 80
        opacity: 0
        transform: [
            Translate { y: -Math.abs(Math.sin(root.gait)) * 2 - root.bop * 2 },
            Scale { origin.x: 40; origin.y: 46; xScale: root.size * root.face; yScale: root.size * (1 - root.bop * 0.06) },
            Rotation { origin.x: 40; origin.y: 46; angle: root.rot }
        ]
        PetBody {
            skinColor: root.skinColor
            eyeL: root.look; eyeR: root.look + 0.6
            eyeMode: root.eyes
            camo: root.eyes === "closed" ? 0.5 : 0
        }
    }
    // the only clickable part of the layer: Cham in his gap
    MouseArea {
        id: hit
        enabled: root.living
        x: root.px - 22 * root.size; y: root.py - 24 * root.size + root.hopY
        width: 44 * root.size; height: 44 * root.size
        cursorShape: Qt.PointingHandCursor
        onClicked: root.cheer()
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Cham, the desk pet, in the bar. Press to cheer him")
        Accessible.onPressAction: root.cheer()
    }

    NumberAnimation on gait {
        from: 0; to: Math.PI * 2; duration: 380; loops: Animation.Infinite
        running: root.walking && !root.reduced && actor.opacity > 0
    }
    // music: a head bob on the beat-ish while he stands about
    SequentialAnimation on bop {
        loops: Animation.Infinite
        running: root.living && !root.walking && !root.reduced && root.eyes !== "closed" && MprisService.playing
        NumberAnimation { from: 0; to: 1; duration: 240; easing.type: Easing.OutQuad }
        NumberAnimation { from: 1; to: 0; duration: 260; easing.type: Easing.InQuad }
        onRunningChanged: if (!running) root.bop = 0
    }

    function hop(h) { if (!root.reduced) { hopAnim.height = h; hopAnim.restart() } }
    function cheer() { root.eyes = "happy"; root.hop(10); cheerEnd.restart() }
    Timer { id: cheerEnd; interval: 1600; onTriggered: if (root.eyes === "happy") root.eyes = "open" }
    SequentialAnimation {
        id: hopAnim
        property real height: 8
        NumberAnimation { target: root; property: "hopY"; to: -hopAnim.height; duration: Theme.animMs(140); easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "hopY"; to: 0; duration: Theme.animMs(180); easing.type: Easing.InQuad }
    }

    SequentialAnimation {
        id: arrive
        running: !root.reduced
        NumberAnimation { target: actor; property: "opacity"; to: 1; duration: Theme.animMs(120) }
        NumberAnimation { target: root; property: "px"; to: root.edgeX; duration: root.travel(root.startX - root.edgeX); easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "rot"; to: 90 * root.turn; duration: Theme.animMs(240); easing.type: Easing.OutBack }
        NumberAnimation { target: root; property: "py"; to: root.underY; duration: root.travel(root.floorY - root.underY); easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "rot"; to: 180 * root.turn; duration: Theme.animMs(240); easing.type: Easing.OutBack }
        NumberAnimation { target: root; property: "px"; to: root.homeX; duration: root.travel(root.edgeX - root.homeX); easing.type: Easing.InOutSine }
        ParallelAnimation {                  // flips up into the gap, shrinking to bar size
            NumberAnimation { target: root; property: "py"; to: root.gap.y + 3; duration: Theme.animMs(360); easing.type: Easing.OutBack }
            NumberAnimation { target: root; property: "rot"; to: 360 * root.turn; duration: Theme.animMs(360); easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "size"; to: root.small; duration: Theme.animMs(360); easing.type: Easing.OutCubic }
        }
        ScriptAction { script: { root.rot = 0; root.walking = false; root.living = true; root.hop(6); life.restart(); stay.restart() } }
    }
    SequentialAnimation {
        running: root.reduced
        ScriptAction { script: { root.px = root.homeX; root.py = root.gap.y + 3; root.size = root.small; root.walking = false; root.living = true; stay.restart() } }
        NumberAnimation { target: actor; property: "opacity"; to: 1; duration: Theme.animMs(300) }
    }

    // life in the gap: every few seconds pick something to do
    Timer {
        id: life
        interval: 3000; repeat: true
        running: root.living && !root.reduced
        onTriggered: {
            if (stroll.running || root.eyes === "happy") return
            const r = Math.random()
            if (root.eyes === "closed") { if (r < 0.35) { root.eyes = "open"; root.hop(4) } return }
            if (r < 0.45) root.walkTo(root.gap.x0 + 14 + Math.random() * Math.max(0, root.gap.x1 - root.gap.x0 - 28))
            else if (r < 0.6 && !MprisService.playing) root.eyes = "closed"
            else root.look = (Math.random() * 2 - 1) * Math.PI
            life.interval = 2500 + Math.random() * 3500
        }
    }
    function walkTo(x) {
        root.face = x >= root.px ? 1 : -1
        stroll.to = x; stroll.duration = Theme.animMs(Math.max(300, Math.abs(x - root.px) / 60 * 1000))   // a slow stroll
        root.walking = true; stroll.restart()
    }
    NumberAnimation { id: stroll; target: root; property: "px"; easing.type: Easing.InOutSine; onStopped: root.walking = false }

    Connections {
        target: Ui
        enabled: root.living
        function onPrismRollsChanged() {      // the prism turned: look at it, a little startle
            if (root.eyes === "closed") root.eyes = "open"
            const p = Ui.prismItem
            root.face = p && p.barWin && (p.barWin.screenOriginX || 0) + p.mapToItem(null, p.width / 2, 0).x < root.px ? -1 : 1
            root.look = 0
            root.hop(5)
        }
    }

    // after a while he moves out again
    Timer { id: stay; interval: 60000 + Math.random() * 90000; onTriggered: leave.start() }
    SequentialAnimation {
        id: leave
        ScriptAction { script: { root.living = false; stroll.stop(); root.walking = false; root.eyes = "open"; root.bop = 0 } }
        NumberAnimation { target: root; property: "hopY"; to: -10; duration: Theme.animMs(160); easing.type: Easing.OutQuad }
        ParallelAnimation {
            NumberAnimation { target: root; property: "hopY"; to: 0; duration: Theme.animMs(620) }
            NumberAnimation { target: root; property: "py"; to: root.floorY; duration: Theme.animMs(620); easing.type: Easing.InQuad }
            NumberAnimation { target: root; property: "size"; to: 1; duration: Theme.animMs(620); easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "rot"; to: 360 * root.face; duration: Theme.animMs(620); easing.type: Easing.InOutCubic }
            NumberAnimation { target: actor; property: "opacity"; to: root.reduced ? 0 : 1; duration: Theme.animMs(300) }
        }
        ScriptAction { script: root.finished(root.px) }
    }
}

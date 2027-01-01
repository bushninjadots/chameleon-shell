import QtQuick
import qs.services

// InkformPull — the Inkform launcher draws on the screen behind it: words and lines come loose from the picture of the screen
// (InkformGround) and fly into the ring (shaders/inkform-pull), and the background around the ring bends towards it
// (shaders/inkform-warp). A burst as the launcher opens, a few more with every letter typed; some circle in the ring for a while,
// still to be read. Once they have dissolved the clock stops; the bend stays, and so do the places the first words were taken
// from, until InkformLeave gives everything back or pours it into a new window.
Item {
    id: root
    required property var ground               // InkformGround
    property bool on: false                    // there is a picture, and the launcher shows
    property bool bends: false                 // nothing lies over the screen, so the bent picture meets the real one
    property point ringAt: Qt.point(0, 0)
    property real ringR: 100
    property rect keep: Qt.rect(0, 0, 0, 0)    // the results
    property rect quiet: Qt.rect(0, 0, 0, 0)   // the query: what circles in the ring fades there
    property rect nearby: Qt.rect(0, 0, 0, 0)  // the window in use: most words come from there; empty: from all around
    property var leave: null                   // InkformLeave
    readonly property bool leaving: root.leave?.on ?? false
    readonly property bool circling: root.leave?.circling ?? false
    readonly property real back: root.leave?.back ?? 0
    property color ink: Theme.text
    property color tint: Theme.prismPrimary
    property real time: 0
    property var starts: [-100, -100, -100, -100, -100, -100, -100, -100]
    property int _next: 0
    readonly property real landed: Math.max.apply(null, root.starts) + 7     // the longest flight, its delay, and the rounds in the ring
    readonly property bool allowed: (root.on || root.leaving) && root.ground.real && root.lively
    readonly property bool lively: !InkLevel.plain && !InkLevel.light && !BatteryWatch.discharging
    // letters are only taken from around the ring
    Binding { target: root.ground; property: "readIn"; value: root.lively ? Qt.rect(root.ringAt.x - 4 * root.ringR, root.ringAt.y - 3.4 * root.ringR, 8 * root.ringR, 6.8 * root.ringR) : Qt.rect(0, 0, 0, 0) }
    readonly property bool flying: root.allowed && (root.leaving ? root.circling : root.time < root.landed)   // on the way home the clock stands still
    readonly property vector4d view: Qt.vector4d(ground.origin.x / shotW, ground.origin.y / shotH, width / shotW, height / shotH)
    readonly property real shotW: Math.max(1, ground.screen?.width ?? 1)
    readonly property real shotH: Math.max(1, ground.screen?.height ?? 1)
    Accessible.ignored: true

    function burst() {
        if (!root.allowed || root.leaving) return
        root.starts = [0, 0.12, 0.35, 0.65, 1.0, 1.4, 1.85, 2.3].map(d => root.time + d)
        root._next = 4
    }
    // one more wave: of the last four, the one that began first, if it has landed; the places of the first four stay empty
    function tug(field) {
        if (field && root.allowed && !root.leaving) letters.typed(field)
        if (!root.allowed || root.leaving || root.time < root.starts[root._next] + 3.5) return
        const s = root.starts.slice(); s[root._next] = root.time
        root.starts = s; root._next = 4 + (root._next - 3) % 4
    }
    onAllowedChanged: { root.starts = [-100, -100, -100, -100, -100, -100, -100, -100]; root._next = 4; if (allowed) burst() }
    onLeavingChanged: if (!leaving) burst()      // opened again before it was gone
    InkformLetters { id: letters; parent: root.parent; anchors.fill: parent; z: 5; opacity: root.opacity * (root.leave?.cover ?? 1); pull: root }
    // a slow screen drops pictures, and lands no later
    FrameAnimation { running: root.flying; onTriggered: root.time += Math.min(0.12, frameTime) }

    ShaderEffect {
        id: warp
        property real drawn: root.allowed && root.bends ? (root.flying ? 1 : 0.72) : 0
        // it lets go at once when the launcher leaves: something new is about to show there
        readonly property real amount: drawn * (1 - Math.min(1, root.back * 1.5)) * (1 - Math.min(1, (root.leave?.hold ?? 0) * 2.5))
        Behavior on drawn { NumberAnimation { duration: Theme.animMs(1100); easing.type: Easing.InOutCubic } }
        readonly property real t: root.time
        readonly property real ringR: root.ringR
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector4d view: Qt.vector4d((root.ground.origin.x + x) / root.shotW, (root.ground.origin.y + y) / root.shotH, width / root.shotW, height / root.shotH)
        readonly property var shot: root.ground.sharp
        width: root.ringR * 4.2; height: width
        x: root.ringAt.x - width / 2; y: root.ringAt.y - height / 2
        visible: amount > 0.001 && root.ground.real
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-warp.frag.qsb")
    }
    ShaderEffect {
        anchors.fill: parent
        visible: root.allowed && (root.flying || root.leaving || root.bends)
        readonly property real t: root.time
        readonly property vector2d res: Qt.vector2d(Math.max(1, width), Math.max(1, height))
        readonly property vector4d view: root.view
        readonly property vector2d ringC: Qt.vector2d(root.ringAt.x, root.ringAt.y)
        readonly property real ringR: root.ringR
        readonly property real holes: root.bends ? 1 : 0
        readonly property vector4d startsA: Qt.vector4d(root.starts[0], root.starts[1], root.starts[2], root.starts[3])
        readonly property vector4d startsB: Qt.vector4d(root.starts[4], root.starts[5], root.starts[6], root.starts[7])
        readonly property vector4d keep: Qt.vector4d(root.keep.x, root.keep.y, root.keep.width, root.keep.height)
        readonly property vector4d quiet: Qt.vector4d(root.quiet.x, root.quiet.y, root.quiet.width, root.quiet.height)
        readonly property vector4d nearby: Qt.vector4d(root.nearby.x, root.nearby.y, root.nearby.width, root.nearby.height)
        readonly property vector4d goal: root.leave ? Qt.vector4d(root.leave.goal.x, root.leave.goal.y, root.leave.goal.width, root.leave.goal.height) : Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d going: root.leave ? Qt.vector4d(root.back, root.leave.hold, root.leave.pour, root.leave.dry) : Qt.vector4d(0, 0, 0, 0)
        readonly property color ink: root.ink
        readonly property color tint: root.tint
        readonly property var shot: root.ground.sharp
        readonly property real cols: 3 * 192 - 1        // 96 pieces, two quads each
        mesh: GridMesh { resolution: Qt.size(575, 1) }
        vertexShader: Qt.resolvedUrl("../../components/shaders/inkform-pull.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../components/shaders/inkform-pull.frag.qsb")
    }
}

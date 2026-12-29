pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import qs.services
import "RoomMath.js" as RM

// RoomWindow — one real window hanging in the dark room: RoomPicture's live picture on a sheet in perspective
// (components/shaders/overview-sheet). RoomMotion says where, the pointer brings the light. RoomOverview handles the mouse.
ShaderEffect {
    id: sheet
    required property var ov                    // RoomOverview
    required property string addr
    readonly property var win: ov.wins[addr] || null
    readonly property var p: ov.motion.rev >= 0 && ov.motion.poses[addr] || [0, 0, 0, 0, 0, 0, 0, 100, 100, 1, 0, 0]
    readonly property bool back: win && ov.planeBack(win.ws)
    readonly property real d: Math.max(0.05, (eye + p[2] + p[6]) / eye)

    readonly property var src: picture
    readonly property real yaw: p[3]
    readonly property real eye: RM.eye(ov.width)
    readonly property real gone: ov.motion.rev >= 0 ? ov.motion.dustOf(addr) : 0
    readonly property real pad: gone > 0 ? 560 : 170
    readonly property real shade: p[9]
    readonly property real blur: p[10]
    readonly property real hot: RM.clamp(p[11], 0, 1)
    readonly property real seed: win ? win.order * 3.7 + win.w * 0.013 : 0
    readonly property real lamp: 1 - RM.clamp(ov.motion.n, 0, 1)
    readonly property real steps: Math.max(1, ov.dustSteps)
    readonly property var opening: ov.opening
    readonly property real corner: win && !win.full ? Math.min(ov.rounding * RM.mix(win.fit, 1, ov.motion.n), size.x / 2, size.y / 2) : 0
    readonly property vector2d size: Qt.vector2d(p[7], p[8])
    // a window that gets narrower shows less of itself, as the real one will, instead of being squeezed
    readonly property real k: win ? RM.mix(win.fit, 1, ov.motion.n) : 1
    readonly property vector2d part: win ? Qt.vector2d(RM.clamp(size.x / (win.w * k), 0.05, 1), RM.clamp(size.y / (win.h * k), 0.05, 1)) : Qt.vector2d(1, 1)
    readonly property vector2d mid: Qt.vector2d(p[0], p[1])
    readonly property vector2d cam: Qt.vector2d(ov.width / 2, ov.height / 2)
    readonly property vector4d pos: Qt.vector4d(p[4], p[5], p[2] + p[6], 0)
    readonly property vector2d light: Qt.vector2d((ov.lamp.x - cam.x - mid.x / d) * d - pos.x + size.x / 2, (ov.lamp.y - cam.y - mid.y / d) * d - pos.y + size.y / 2)
    readonly property color tint: Theme.signal
    // what it costs: its share of one processor core, as a hairline on its lower edge. Below 1 % there is none
    readonly property var use: ov.costs.of(win)
    property real cost: use && use[0] >= 0.01 ? Math.min(1, use[0]) : 0
    // it glides only while the room moves anyway: a glide every two seconds would redraw everything for nothing
    Behavior on cost { enabled: sheet.ov.motion.awake; NumberAnimation { duration: Theme.animMs(320); easing.type: Easing.OutCubic } }

    anchors.fill: parent
    z: ov.heldAddr === addr || ov.nearAddr === addr ? 9000 : -Math.round(p[2] + p[6]) - (win && win.ws === ov.frontId ? 0 : 60) + (win ? win.order * 0.001 : 0)
    opacity: win ? (1 - RM.soft(0.46, 0.61, gone)) * (win.ws === ov.frontId ? 1 : 1 - RM.soft(back ? 0.3 : 0.75, 1, ov.motion.n)) : 0
    visible: opacity > 0.002
    cullMode: ShaderEffect.NoCulling
    vertexShader: Qt.resolvedUrl("../../../components/shaders/overview-sheet.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../../../components/shaders/overview-sheet.frag.qsb")

    ShaderEffectSource {
        id: picture
        // the workspace you stand at is read as large as the real windows, because it starts and ends as the desktop; the
        // others hang further away and need less. Never more than the window has: it is read again with each of its frames
        readonly property bool whole: sheet.win !== null && (sheet.win.ws === sheet.ov.frontId || sheet.ov.nearAddr === sheet.addr)
        readonly property real most: whole ? 3840 : sheet.back ? 720 * Math.min(2, Screen.devicePixelRatio) : 1280
        readonly property real k: Math.min(Screen.devicePixelRatio, most / Math.max(1, content.width, content.height))
        width: 1; height: 1
        visible: false
        sourceItem: content
        hideSource: true
        smooth: true; mipmap: true
        textureSize: Qt.size(Math.max(1, Math.round(content.width * k)), Math.max(1, Math.round(content.height * k)))
    }
    RoomPicture {
        id: content
        width: sheet.win ? sheet.win.w : 100; height: sheet.win ? sheet.win.h : 100
        addr: sheet.addr; cls: sheet.win ? sheet.win.cls : ""
        shown: sheet.ov.live && sheet.ov.shown
        live: shown && sheet.win !== null && (sheet.win.ws === sheet.ov.frontId || sheet.win.ws === sheet.ov.foundWs || sheet.ov.hoverAddr === sheet.addr || sheet.ov.nearAddr === sheet.addr || sheet.ov.heldAddr === sheet.addr)
        onHasContentChanged: sheet.ov.pictureSoon()
    }
    readonly property alias ready: content.hasContent
}

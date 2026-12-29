import QtQuick
import "Skull.js" as S

// SkullLook — the Skull look of the visualiser screen, after a poster: rings, a skull that turns to the pointer, a jaw that hangs
// from the sound line and drops with the beat, all in the wallpaper's colours. Click and it screams, cross the line and it
// swings, take the jaw and pull. The bones are drawings on a relief (tools/skull/draw.py), moved by Skull.js.
Item {
    id: look
    required property var stage                  // VisualsStage
    readonly property var place: S.place(look.width, look.height)
    readonly property int dots: Math.min(1080, look.height)
    property var now: S.rest()
    property bool wasDown: false

    // ── colours ── they glide after the stage's inks
    function parts(c) { return { h: Math.max(0, c.hslHue), s: c.hslSaturation, l: c.hslLightness } }
    function solid(c) { return Qt.rgba(c[0], c[1], c[2], 1) }
    readonly property var poster: S.colours(look.parts(look.stage.inks[0]), look.parts(look.stage.inks[1]), look.parts(look.stage.inks[2]), look.stage.all)
    property var worn: null                      // { ground, bone, light }, each r, g, b
    readonly property var shown: look.worn || look.poster
    readonly property color ground: look.solid(look.shown.ground)
    readonly property color bone: look.solid(look.shown.bone)
    readonly property color light: look.solid(look.shown.light)

    Connections {
        target: look.stage
        enabled: look.visible
        function onFramesChanged() {
            const p = look.stage.pointer, m = look.place
            look.now = S.step(look.now, look.stage.heard, p ? { x: (p.x / look.width - 0.5) * m.broad, y: m.middle + (p.y / look.height - 0.5) * m.high, down: p.down, was: look.wasDown, on: true } : null, m, look.stage.passed, look.stage.calm)
            look.worn = S.glide(look.worn, look.poster, look.stage.passed)
            look.wasDown = p ? p.down : false
        }
    }

    // ── where the parts lie ──
    readonly property var pose: S.pose(look.now)
    readonly property real lift: look.now.nod * 22 - look.now.scream * 14
    readonly property real gape: look.place.hang * look.now.jaw
    readonly property var lampAt: S.turned({ x: 0, y: S.LAMP, z: 40 }, look.pose)
    readonly property real from: Math.max(look.lampAt.y, S.turned({ x: 0, y: 128, z: 105 }, look.pose).y + 5) + look.lift
    readonly property real shut: 1 - S.clamp(look.now.jaw * 3.2, 0, 1)     // shut, the jaw turns with the skull

    readonly property var jawPose: ({ pitch: look.pose.pitch * (0.75 + 0.25 * look.shut) + look.now.jaw * 0.10, yaw: look.pose.yaw * (0.8 + 0.2 * look.shut), roll: look.pose.roll + look.now.swing * 0.0016 * (1 - look.shut) })
    readonly property real jawY: look.gape + (look.lift - 22) * look.shut
    readonly property var bite: S.turned({ x: 0, y: S.TEETH, z: 125 }, look.jawPose)      // the edge of its teeth

    Image { id: skull; visible: false; asynchronous: true; mipmap: true; source: Qt.resolvedUrl("skull/skull.png") }
    Image { id: skullRelief; visible: false; asynchronous: true; source: Qt.resolvedUrl("skull/skull-relief.png") }
    Image { id: jaw; visible: false; asynchronous: true; mipmap: true; source: Qt.resolvedUrl("skull/jaw.png") }
    Image { id: jawRelief; visible: false; asynchronous: true; source: Qt.resolvedUrl("skull/jaw-relief.png") }
    readonly property bool ready: [skull, skullRelief, jaw, jawRelief].every(i => i.status === Image.Ready)

    SkullPart { anchors.fill: parent; look: look; stage: look.stage; shader: "visuals-skull"; blending: false }
    SkullJaw { look: look; art: jaw; relief: jawRelief }
    SkullBone {
        look: look; art: skull; relief: skullRelief
        turn: Qt.vector4d(look.pose.pitch, look.pose.yaw, look.pose.roll, deep)
        at: Qt.vector4d(0, look.lift, 862 * unit, 979 * unit)
        pivot: Qt.vector4d(434.4 * unit, 508.1 * unit, 1, 0)
        eyes: Qt.vector4d(-97 + look.now.x * 34, -34 + look.now.y * 24, 97 + look.now.x * 34, -34 + look.now.y * 24)
        lamp: Qt.vector4d(look.lampAt.x, look.lampAt.y + look.lift, (22 + 11 * look.now.level + 14 * look.now.scream) * (1 - look.shut), (0.45 + 0.75 * look.now.level + 0.5 * look.now.scream) * (1 - 0.5 * look.shut))
    }
    SkullPart {
        anchors.fill: parent; look: look; stage: look.stage
        shader: "visuals-skull-line"
        visible: look.gape > 20
        cord: Qt.vector4d(look.lampAt.x, look.from, look.bite.y + look.jawY + 5, look.now.swing + look.bite.x)
        play: Qt.vector4d(S.mix(230, 560, look.place.wide), S.mix(0.24, 0.14, look.place.wide), S.mix(0.74, 0.90, look.place.wide), 0)
    }
    SkullJaw { look: look; art: jaw; relief: jawRelief; front: true }
}

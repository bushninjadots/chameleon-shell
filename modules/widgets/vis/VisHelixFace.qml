pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "../../../services/widgets/HelixMath.js" as HM
import "../../../services/widgets/VisShapeFields.js" as VF

// VisHelixFace — Inkhelix: a DNA helix drawn in ink. A kick swells the strands and runs from the low end to the high end,
// each rung is one pitch, melodies unroll the curls, cymbals throw drops, and silence winds it down to one still line.
// The drawing is two shaders (components/shaders/helix.*, helix-ink.*) moved by a few uniforms (HelixMath.step). The clock
// runs only while there is something to show; reduced motion keeps the helix still and lets the levels light it.
Item {
    id: face
    property var host: null
    readonly property QtObject widgetInk: host && host.widgetInk ? host.widgetInk : Theme
    readonly property QtObject vis: host ? host.widgetVisual : null
    readonly property var wd: host ? host.shapeSrc || ({}) : ({})
    readonly property bool plain: GraphicsInfo.api === GraphicsInfo.Software || InkLevel.off
    readonly property bool motionOn: vis ? vis.motionOn : !Theme.reducedMotion
    readonly property bool sounding: host ? host.sounding : false
    readonly property bool wanted: sounding || WidgetLayoutService.editMode       // the editor shows it wound up
    readonly property var levels: host ? host.spectrum : []
    readonly property var fit: HM.fit(Math.max(1, width), Math.max(1, height), String(wd.helixAngle || ""))
    property var s: HM.rest()
    property real dragged: 0
    property real _due: 0

    readonly property bool fourInks: (!host || host.tone === "prism") && wd.helixInks !== "theme"
    readonly property var inks: {
        // line art, not text: half way to the readable ink, so a mid-tone wallpaper keeps the colours apart
        const raw = fourInks ? Theme.helixInks : null, a = c => Qt.tint(Qt.color(c), face.widgetInk.adapt ? Qt.alpha(face.widgetInk.adapt(Qt.color(c)), 0.5) : "transparent")
        if (raw) return raw.map(a)
        const c = host ? host.customInks : [Theme.prismPrimary, Theme.prismTertiary, Theme.prismSecondary, Theme.text]
        return [c[0], c[1], c[2], c[1], c[0], face.widgetInk.text, c[0]].map(a)
    }

    clip: true
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Helix visualiser")

    // reduced motion: a still helix, lit by the levels as they come
    function hold() { if (!motionOn) s = Object.assign(HM.rest(), { form: 1, bands: Array.from({ length: 32 }, (_, i) => Number(levels[i]) || 0) }) }
    onMotionOnChanged: hold()
    onLevelsChanged: hold()
    Component.onCompleted: hold()

    FrameAnimation {
        running: face.visible && (face.host ? face.host.canListen : false) && face.motionOn && (face.wanted || face.s.form > 0)
        onTriggered: {
            face._due += Math.min(0.05, frameTime)
            if (face._due < (InkLevel.light ? 0.031 : 0.0145)) return      // 60 pictures a second are enough, 30 with light ink
            const dt = face._due
            face._due = 0
            face.s = HM.step(face.s, dt, face.levels, { on: face.wanted, react: VF.read("helixReact", face.wd.helixReact),
                turn: VF.read("helixTurn", face.wd.helixTurn), held: drag.active ? face.dragged : undefined })
            face.dragged = 0
        }
    }
    DragHandler {      // spin it by hand; it keeps the push
        id: drag
        property real last: 0
        target: null
        enabled: face.motionOn && !WidgetLayoutService.editMode
        cursorShape: active ? Qt.ClosedHandCursor : Qt.ArrowCursor
        onActiveChanged: last = 0
        onTranslationChanged: {
            const at = -face.fit.dy * translation.x + face.fit.dx * translation.y
            face.dragged -= (at - last) / face.fit.rad * 0.9
            last = at
        }
    }

    component Ink: ShaderEffect {
        function m(a, i) { return Qt.matrix4x4(...a.slice(i, i + 16)) }
        anchors.fill: parent
        visible: !face.plain
        blending: true
        Accessible.ignored: true
        readonly property matrix4x4 specA: m(face.s.bands, 0)
        readonly property matrix4x4 specB: m(face.s.bands, 16)
        readonly property matrix4x4 beatA: m(face.s.beats, 0)
        readonly property matrix4x4 beatB: m(face.s.beats, 16)
        readonly property vector4d axis: Qt.vector4d(face.fit.x, face.fit.y, face.fit.dx, face.fit.dy)
        readonly property color ink0: face.inks[0]
        readonly property color ink1: face.inks[1]
        readonly property color ink2: face.inks[2]
        readonly property color ink3: face.inks[3]
        readonly property color ink4: face.inks[4]
        readonly property color inkHi: face.inks[5]
        readonly property color thread: face.inks[6]
        readonly property vector2d box: Qt.vector2d(width, height)
        property real grains: 1
        property real first: 0
        readonly property real cols: 3 * grains
        readonly property real len: face.fit.len
        readonly property real rad: face.fit.rad
        readonly property real spin: face.s.spin
        readonly property real spin2: face.s.spin2
        readonly property real time: face.s.time
        readonly property real form: face.s.form
        readonly property real mid: face.s.mid
        readonly property real treble: face.s.treble
        readonly property real beatK: face.s.k
        readonly property real px: Math.max(0.72, Math.min(1.25, face.fit.rad / 95))
        readonly property real glow: Theme.isLight ? 0 : 1
    }
    Ink {
        mesh: GridMesh { resolution: Qt.size(36 * 443 - 1, 1) }      // 36 ribbons
        vertexShader: Qt.resolvedUrl("../../../components/shaders/helix.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../../../components/shaders/helix.frag.qsb")
    }
    Repeater {      // loose grains [first, how many]: drops and what a kick shakes loose, then the body of ink, seen only while it winds up or down
        model: [[0, 3752], [3752, 10248]]
        Ink {
            required property var modelData
            required property int index
            visible: !face.plain && (index === 0 || face.s.form < 1)
            first: modelData[0]; grains: modelData[1]
            mesh: GridMesh { resolution: Qt.size(3 * grains - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../../components/shaders/helix-ink.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/helix-ink.frag.qsb")
        }
    }

    // without a graphics card, or without ink: rungs and the ends of the strands, plainly
    Repeater {
        model: face.plain ? 32 : 0
        Item {
            id: rung
            required property int index
            readonly property real f: (index + 0.5) / 32
            readonly property real a: f * HM.TURNS * 2 * Math.PI + face.s.spin
            readonly property real level: face.s.bands[index]
            x: face.fit.x + face.fit.dx * (f - 0.5) * face.fit.len
            y: face.fit.y + face.fit.dy * (f - 0.5) * face.fit.len
            rotation: Math.atan2(face.fit.dy, face.fit.dx) * 180 / Math.PI
            opacity: face.s.form
            Rectangle {
                readonly property real full: face.fit.rad * 2
                x: -1; y: -full / 2; width: 2; height: full
                color: face.inks[0]; opacity: 0.25 + 0.75 * Math.min(1, rung.level)
                transform: Scale { origin.y: face.fit.rad; yScale: Math.abs(Math.cos(rung.a)) }
            }
            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    readonly property real side: index * 2 - 1
                    x: -4; y: Math.cos(rung.a) * side * face.fit.rad - 4
                    width: 8; height: 8; radius: width / 2
                    color: face.inks[index ? 5 : 3]
                    opacity: 0.55 + 0.45 * Math.sin(rung.a) * side
                }
            }
        }
    }
}

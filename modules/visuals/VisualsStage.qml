import QtQuick
import qs.services
import qs.components
import "Visuals.js" as V

// VisualsStage — the picture of the visualiser screen. A look is a shader that draws what the music does now; most also
// have a second one that takes the last picture, bends it a little and draws into it (`bend` and `memory`): that is where
// the trails, the smoke and the echoes come from. A new look fades in over the old one and begins with its trails.
Item {
    id: stage
    property bool live: false                    // frames run
    property bool anyway: false                  // also with less motion on
    property bool paced: false                   // someone else calls tick(), at their own pace
    property bool calm: false
    property bool all: false                     // all colours, not the wallpaper's
    property int pixels: 420000                  // of the picture that is bent again and again
    property string output: ""
    property string look: ""
    property var pointer: null                   // { x, y, down }, for the looks that take it
    property real passed: 0.016                  // seconds since the frame before
    property int frames: 0                       // drawn so far
    readonly property alias listening: ears.listening

    property var heard: V.rest()
    MusicBands { id: ears; wanted: stage.live; anyway: stage.anyway; output: stage.output }

    // ── colours ── they glide from one wallpaper's to the next's
    function lit(c) { const v = V.vivid(c.hslHue, c.hslSaturation, c.hslLightness); return Qt.hsla(v.h, v.s, v.l, 1) }
    function spun(i) { const v = V.wheel(stage.turned, i); return Qt.hsla(v.h, v.s, v.l, 1) }
    property real turned: 0
    readonly property var inks: stage.all ? [stage.spun(0), stage.spun(1), stage.spun(2)] : [stage.ownA, stage.ownB, stage.ownC]
    property color ownA: stage.lit(Theme.prismPrimary)
    property color ownB: stage.lit(Theme.prismSecondary)
    property color ownC: stage.lit(Theme.prismTertiary)
    Behavior on ownA { ColorAnimation { duration: Theme.animMs(900) } }
    Behavior on ownB { ColorAnimation { duration: Theme.animMs(900) } }
    Behavior on ownC { ColorAnimation { duration: Theme.animMs(900) } }

    // ── two layers ── the newer lies on top
    property int second: 0                      // 1: layerB is the newer
    property real mix: 1
    onLookChanged: {
        if (!stage.look) return
        const now = stage.second ? layerB : layerA, next = stage.second ? layerA : layerB
        if (now.look === stage.look) return
        if (!now.look) { now.look = stage.look; return }
        next.look = stage.look
        stage.second = 1 - stage.second
        stage.mix = stage.live ? 0 : 1
    }
    readonly property bool trails: V.look(stage.look).bend === true

    // ── frames ── sixty a second are enough, and the trails are made for that
    property real _due: 0
    property real _passed: 0
    function tick(dt) {
        stage.heard = V.hear(stage.heard, ears.bands, dt, stage.calm)
        stage.turned = (stage.turned + dt) % 3600
        if (stage.mix < 1) stage.mix = Math.min(1, stage.mix + dt / 1.6)
        if (stage.trails) kept.scheduleUpdate()
        stage.passed = dt
        stage.frames++
    }
    FrameAnimation {
        running: stage.live && !stage.paced
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            stage._due += dt
            stage._passed += dt
            if (stage._due < 0.0145) return
            stage._due = Math.min(0.016, Math.max(0, stage._due - 1 / 60))    // what is left over counts: 75 or 144 Hz keep to sixty too
            stage.tick(stage._passed)
            stage._passed = 0
        }
    }

    // ── the picture before this one ──
    readonly property var small: V.trail(stage.width, stage.height, stage.pixels)
    readonly property alias memory: kept
    VisualsPass {
        id: bend
        stage: stage
        width: stage.small.w; height: stage.small.h
        visible: stage.trails
        blending: false
        shader: stage.trails ? "visuals-" + stage.look + "-bend" : ""
    }
    ShaderEffectSource {
        id: kept
        width: 1; height: 1
        visible: false
        sourceItem: bend
        hideSource: true
        recursive: true
        live: false
        smooth: true
        format: ShaderEffectSource.RGBA16F       // eight bits leave grey ghosts that never fade
        textureSize: Qt.size(stage.small.w, stage.small.h)
    }

    VisualsLayer { id: layerA; stage: stage; anchors.fill: parent; z: stage.second ? 0 : 1; visible: look !== "" && (stage.second === 0 || stage.mix < 1); opacity: stage.second ? 1 : V.smooth(stage.mix) }
    VisualsLayer { id: layerB; stage: stage; anchors.fill: parent; z: stage.second ? 1 : 0; visible: look !== "" && (stage.second === 1 || stage.mix < 1); opacity: stage.second ? V.smooth(stage.mix) : 1 }
}

pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import "ProceduralCatalog.js" as Catalog
import "koi"
import "ascii"

// ProceduralWallpaperContent — the procedural wallpapers as one full-size item: Faultline (port of the pen.dev sandbox
// wallpaper.js, components/shaders/wall-faultline.frag.qsb) or Silk (components/SilkField.qml in your chosen colours).
// Plain Item so it can be mounted offscreen (tools/pen-wall-check.mjs); ProceduralWallpaper.qml hosts it per screen.
// ASCII (ascii/AsciiField.qml) is live: its look time advances at config.fps × ascii.speed (ascii.idleFps under windows),
// the pointer lens stirs the field and pulse() sweeps a bright front across it; not live, it holds one still frame.
// Koi (koi/KoiPond.qml, a port of ascii-koi) is a live pond: koi swim at config.fps (koi.idleFps while windows cover
// the screen), the pointer draws a curious koi, paw() / feed() are the host's clicks, pulse() startles them and notify()
// drops food. Silk is live: drift advances at config.fps × silk.speed while live, the pointer parts the ribbons and pulse() kicks a
// wave across them. Faultline is static: the picture is fixed by the seed and never drifts. Frames run only while something eases: the pointer lens
// (pointer / pointerInside from the host's HoverHandler, 1 - exp(-9 dt) follow) or an event ripple (pulse(), 0.82 s).
// Once both settle the timer stops, so an idle desktop costs no frames and no uniform writes. Gated on visible && active
// && !reducedMotion.
Item {
    id: root

    property string choice: ""          // layout.wallProcedural: style or entry name ("" = nothing drawn)
    property var params: null           // layout.wallProceduralParams
    property bool active: true          // host: false while a fullscreen window covers the screen
    property Item imprintItem: null     // Faultline skin: window blocks (WallImprint), read as dot "pressure"
    property bool idle: false           // host: windows cover this screen's workspace (Koi drops to its idleFps)
    property string tag: "pond"         // host: the screen's name (Koi's glyph atlas file is per screen)
    readonly property var config: Catalog.resolve(root.choice, root.params)
    readonly property bool live: root.visible && root.active && !Theme.reducedMotion && !ContextProfile.lowMotion && root.config !== null && root.width > 0
    // status can sit at Uncompiled on a node that already draws (seen offscreen), so only Error counts as failure
    readonly property bool failed: fx.item !== null && fx.item.status === ShaderEffect.Error
    readonly property string shaderLog: fx.item && typeof fx.item.log === "string" ? fx.item.log : ""
    readonly property real time: 0              // Faultline's drift phase; frozen (static picture)
    readonly property bool silk: root.config !== null && root.config.style === "silk"
    readonly property bool koi: root.config !== null && root.config.style === "koi"
    readonly property bool ascii: root.config !== null && root.config.style === "ascii"
    property real asciiTime: 40                 // ASCII's look time (s), advanced by asciiTick; a still frame shows t = 40
    property real drift: 0                      // Silk's shader time (s), advanced by silkTick
    // Silk colours: a PALETTES set or custom hues at fixed lightness, or Matugen's prism tokens; Theme.base underneath
    function _hsl(h, s, l) { return Qt.hsla(h / 360, s, l, 1) }
    readonly property var silkColors: {
        const c = root.silk ? root.config.silk : null
        if (!c || c.theme) return null
        return { crest: root._hsl(c.crest, c.vivid, 0.72), body: root._hsl(c.body, c.vivid * 0.9, 0.5),
                 glow: root._hsl(c.glow, c.vivid, 0.62), base: Theme.base }
    }
    // faultline pointer lens + event ripple (sandbox wallpaper.js interaction)
    property point pointer: Qt.point(0.5, 0.5)    // target, 0..1 of the item
    property bool pointerInside: false
    readonly property bool interactive: root.live
    // true while the lens or a ripple still eases; the frame timer runs only then
    property bool easing: false
    readonly property bool animating: root.interactive && root.easing
    // guarded until construction ends: a host's initial pointer binding would otherwise read config mid-creation
    property bool _built: false
    onPointerChanged: if (root._built && root.interactive && root.pointerInside) root.easing = true
    onPointerInsideChanged: if (root._built && root.interactive) root.easing = true
    Component.onCompleted: root._built = true
    property real lensX: 0.5
    property real lensY: 0.5
    property real lensStrength: 0
    property real pulsePhase: 1                   // 0 → 1 over 0.82 s; 1 = idle
    property int pulseDir: 1
    readonly property real pulseStrength: root.interactive && root.pulsePhase < 1 ? Math.sin(root.pulsePhase * Math.PI) : 0
    function pulse(direction) {
        if (!root.interactive) return
        if (root.koi) { if (fx.item) fx.item.ripple(direction === -1 ? -1 : 1); return }
        root.pulseDir = direction === -1 ? -1 : 1
        root.pulsePhase = 0
        root.easing = true
        if (root.silk && fx.item) fx.item.kick(root.pulseDir)
    }
    // Silk: the whole field glides sideways with a workspace switch (direction = the switch's); no-op for Faultline
    function glide(direction) {
        if (root.interactive && root.silk && fx.item) fx.item.glide(direction === -1 ? -1 : 1)
    }
    // Koi: the host's clicks (pixels of this item) and a new notification; no-ops for the other styles
    function paw(x, y) { if (root.interactive && root.koi && fx.item) fx.item.paw(x, y) }
    function feed(x, y) { if (root.interactive && root.koi && fx.item) fx.item.feed(x, y) }
    function notify() {
        if (!root.interactive) return
        if (root.koi) { if (fx.item) fx.item.drop() } else root.pulse(1)
    }
    // pointer lens + ripple easing, shared by both styles: 1 - exp(-9 dt) follow; clears easing once settled
    function ease(dt) {
        const a = 1 - Math.exp(-dt * 9);
        root.lensX += (root.pointer.x - root.lensX) * a;
        root.lensY += (root.pointer.y - root.lensY) * a;
        const want = root.pointerInside ? 1 : 0;
        root.lensStrength += (want - root.lensStrength) * a;
        if (root.lensStrength < 0.002) root.lensStrength = 0;
        if (root.pulsePhase < 1) root.pulsePhase = Math.min(1, root.pulsePhase + dt / 0.82);
        // settled: the lens sits on the pointer at full (or zero) strength and no ripple runs, so stop drawing
        if ((!root.pointerInside || (Math.abs(root.pointer.x - root.lensX) < 0.001 && Math.abs(root.pointer.y - root.lensY) < 0.001))
            && Math.abs(want - root.lensStrength) < 0.002 && root.pulsePhase >= 1) { root.lensStrength = want; root.easing = false; }
    }
    onInteractiveChanged: if (!root.interactive) { root.lensStrength = 0; root.pulsePhase = 1; root.easing = false }
    property double lastTick: 0

    Accessible.role: Accessible.Graphic
    Accessible.name: root.config ? "Procedural wallpaper: " + root.config.name : ""

    // Theme.base under the shader: shows while the shader loads or when no style is chosen
    Rectangle {
        anchors.fill: parent
        color: Theme.base
        visible: root.failed || !root.config
    }

    // the imprint texture: soft because it is rendered at 1/8 size and sampled linearly; an empty 1 px item when unused
    Item { id: noImprint; width: 1; height: 1 }
    ShaderEffectSource {
        id: imprintTex
        visible: false
        sourceItem: root.imprintItem || noImprint
        hideSource: root.imprintItem !== null
        live: root.imprintItem !== null && root.active
        smooth: true
        textureSize: root.imprintItem ? Qt.size(Math.max(1, Math.round(root.width / 8)), Math.max(1, Math.round(root.height / 8))) : Qt.size(1, 1)
    }

    // a Loader, so "off" builds no ShaderEffect at all (its default shader would look for a 'source' texture)
    Loader {
        id: fx
        anchors.fill: parent
        active: root.config !== null
        sourceComponent: root.silk ? silkComp : root.koi ? koiComp : root.ascii ? asciiComp : faultComp
    }

    Component {
        id: silkComp
        SilkField {
            id: silkFx
            standing: true
            look: root.config.silk.look
            time: root.drift
            wallpaperTint: false
            colors: root.silkColors ?? (({ crest: Theme.prismPrimary, body: Theme.prismSecondary, glow: Theme.prismTertiary, base: Theme.base }))
            audio: Qt.vector4d(music.bass, music.mids, music.highs, 0)
            mouseStrength: root.interactive ? root.lensStrength : 0
            mousePos: root.interactive && root.lensStrength > 0.01 ? Qt.vector2d(root.pointer.x * silkFx.width, root.pointer.y * silkFx.height) : Qt.vector2d(-999, -999)
            pulse: music.flare * 0.6
        }
    }

    Component {
        id: koiComp
        KoiPond {
            config: root.config.koi
            fps: root.config.fps
            live: root.live
            idle: root.idle
            tag: root.tag
            pointer: root.pointer
            pointerInside: root.pointerInside
        }
    }

    Component {
        id: asciiComp
        AsciiField {
            config: root.config.ascii
            time: root.asciiTime
            lens: Qt.vector4d(root.lensX, root.lensY, root.interactive ? root.lensStrength : 0, 0)
            pulse: Qt.vector4d(root.pulseDir === -1 ? 1 - root.pulsePhase : root.pulsePhase, root.pulseStrength, 0, 0)
        }
    }

    Component {
        id: faultComp
        ShaderEffect {
            id: shader
            readonly property real rs: root.config ? root.config.renderScale : 1
            blending: false
            layer.enabled: shader.rs < 1
            layer.smooth: true
            layer.textureSize: Qt.size(shader.res.width, shader.res.height)

            property real time: root.time
            property real seed: root.config ? root.config.seed : 0
            property real hue: !root.config ? 0 : root.config.hueFrom === "signal" ? Catalog.hueOf(Theme.signal, root.config.hue) : root.config.hueFrom === "nominal" ? Catalog.hueOf(Theme.nominal, root.config.hue) : root.config.hue
            property real hueSpread: root.config ? root.config.hueSpread : 0
            property real saturation: root.config ? root.config.saturation : 0
            property real bands: root.config ? root.config.bands : 9
            property real zoom: root.config ? root.config.scale : 1     // sandbox "scale" (Item.scale is taken)
            property real light: Theme.base.hslLightness > 0.5 ? 1 : 0
            property size res: Qt.size(Math.max(1, Math.round(root.width * shader.rs)), Math.max(1, Math.round(root.height * shader.rs)))
            property color accent: Theme.signal
            property color accent2: Theme.nominal
            property color ink: Theme.base
            property vector4d lens: Qt.vector4d(root.lensX, root.lensY, root.interactive ? root.lensStrength : 0, 0)
            property vector4d pulse: Qt.vector4d(root.pulseDir === -1 ? 1 - root.pulsePhase : root.pulsePhase, root.pulseStrength, 0, 0)
            property var imprint: imprintTex                            // only wall-faultline.frag samples it
            fragmentShader: root.config ? Qt.resolvedUrl("../../components/shaders/wall-faultline.frag.qsb") : ""
        }
    }

    // Silk music drive (holds a cava ref only while live and a player is playing)
    SilkAudio {
        id: music
        active: root.live && root.silk
        strength: root.silk ? root.config.silk.music : 0
    }
    // full frame rate while something moves (music, pointer, a kick or glide); idleFps for the slow drift alone
    readonly property bool silkBusy: root.silk && (music.moving || root.easing || (fx.item !== null && fx.item.moving === true))

    // Silk: one tick per frame while live; it advances the drift, steps the music drive and eases the pointer lens
    Timer {
        id: silkTick
        interval: Math.max(16, Math.round(1000 / (!root.silk ? 30 : root.silkBusy ? root.config.fps : Math.min(root.config.fps, root.config.silk.idleFps))))
        repeat: true
        running: root.live && root.silk
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
            root.drift += dt * root.config.silk.speed * (1 + 0.8 * Math.min(1.5, music.mids));
            music.step(dt);
            root.ease(dt);
        }
    }

    Timer {
        interval: Math.max(16, Math.round(1000 / (root.config ? root.config.fps : 30)))
        repeat: true
        running: root.animating && !root.silk && !root.koi && !root.ascii
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
            root.ease(dt);
        }
    }

    // ASCII: one tick per frame while live (config.fps on a bare desktop, ascii.idleFps under windows); advances the look
    // time and eases the pointer lens / ripple. Not live: no ticks, the field holds its last (or first) frame.
    Timer {
        id: asciiTick
        interval: Math.max(16, Math.round(1000 / (!root.ascii ? 30 : root.idle && !root.easing ? Math.min(root.config.fps, root.config.ascii.idleFps) : root.config.fps)))
        repeat: true
        running: root.live && root.ascii
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
            root.asciiTime += dt * root.config.ascii.speed;
            root.ease(dt);
        }
    }
}

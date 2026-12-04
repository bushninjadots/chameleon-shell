pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import "ProceduralCatalog.js" as Catalog

// ProceduralWallpaperContent — one procedural wallpaper (port of the pen.dev sandbox wallpaper.js styles contours /
// planes / field / grid / terrain) as a full-size ShaderEffect running components/shaders/wall-<style>.frag.qsb.
// Plain Item so it can be mounted offscreen (tools/pen-wall-check.mjs); ProceduralWallpaper.qml hosts it per screen.
// Motion: a Timer capped at the style's fps (15-30) advances `time` only while visible && active && !reducedMotion;
// otherwise the last frame stays (no frames, no uniform writes). Renders at renderScale of the item size, upscaled.
// Faultline only: a pointer lens (pointer / pointerInside, set by the host's HoverHandler) and an event ripple (pulse()),
// both eased on the same capped tick as the sandbox's interaction (1 - exp(-9 dt) follow, 0.82 s pulse), 0 when idle.
Item {
    id: root

    property string choice: ""          // layout.wallProcedural: style or entry name ("" = nothing drawn)
    property var params: null           // layout.wallProceduralParams
    property bool active: true          // host: false while a fullscreen window covers the screen
    property Item imprintItem: null     // Faultline skin: window blocks (WallImprint), read as dot "pressure"
    readonly property var config: Catalog.resolve(root.choice, root.params)
    readonly property bool animating: root.visible && root.active && !Theme.reducedMotion && root.config !== null && root.config.speed > 0 && root.width > 0
    // status can sit at Uncompiled on a node that already draws (seen offscreen), so only Error counts as failure
    readonly property bool failed: fx.item !== null && fx.item.status === ShaderEffect.Error
    readonly property string shaderLog: fx.item ? fx.item.log : ""
    property real time: 0
    // faultline pointer lens + event ripple (sandbox wallpaper.js interaction)
    property point pointer: Qt.point(0.5, 0.5)    // target, 0..1 of the item
    property bool pointerInside: false
    readonly property bool interactive: root.animating && root.config !== null && root.config.style === "faultline"
    property real lensX: 0.5
    property real lensY: 0.5
    property real lensStrength: 0
    property real pulsePhase: 1                   // 0 → 1 over 0.82 s; 1 = idle
    property int pulseDir: 1
    readonly property real pulseStrength: root.interactive && root.pulsePhase < 1 ? Math.sin(root.pulsePhase * Math.PI) : 0
    function pulse(direction) {
        if (!root.interactive) return
        root.pulseDir = direction === -1 ? -1 : 1
        root.pulsePhase = 0
    }
    onInteractiveChanged: if (!root.interactive) { root.lensStrength = 0; root.pulsePhase = 1 }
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
        live: root.imprintItem !== null
        smooth: true
        textureSize: root.imprintItem ? Qt.size(Math.max(1, Math.round(root.width / 8)), Math.max(1, Math.round(root.height / 8))) : Qt.size(1, 1)
    }

    // a Loader, so "off" builds no ShaderEffect at all (its default shader would look for a 'source' texture)
    Loader {
        id: fx
        anchors.fill: parent
        active: root.config !== null
        sourceComponent: ShaderEffect {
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
            fragmentShader: root.config ? Qt.resolvedUrl("../../components/shaders/wall-" + root.config.style + ".frag.qsb") : ""
        }
    }

    Timer {
        interval: Math.max(16, Math.round(1000 / (root.config ? root.config.fps : 30)))
        repeat: true
        running: root.animating
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            const dt = Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
            root.time = (root.time + dt * root.config.speed) % 7200;
            if (!root.interactive) return;
            const a = 1 - Math.exp(-dt * 9);
            root.lensX += (root.pointer.x - root.lensX) * a;
            root.lensY += (root.pointer.y - root.lensY) * a;
            root.lensStrength += ((root.pointerInside ? 1 : 0) - root.lensStrength) * a;
            if (root.lensStrength < 0.002) root.lensStrength = 0;
            if (root.pulsePhase < 1) root.pulsePhase = Math.min(1, root.pulsePhase + dt / 0.82);
        }
    }
}

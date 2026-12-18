pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import "KoiPaint.mjs" as KP
import "../ProceduralCatalog.js" as Catalog

// KoiPond — the "koi" procedural wallpaper: koi drawn in text characters swimming in a pond. A port of ASCII Koi by
// pursurer (https://github.com/pursurer/ascii-koi, MIT; see LICENSE-ascii-koi), technique informed by
// stackedlol/ascii-sharks (MIT). The simulation runs in a WorkerScript (KoiWorker.mjs). On the GPU (KoiGpuView) the
// worker sends each koi's spine and koi-pond.frag works out every character cell, so every koi is re-sampled every frame
// for ~1 ms of worker time; under the software renderer (no ShaderEffect) the worker rasterises the cells and
// KoiCanvasView replays them on two Canvases, at a lower rate. Frames run only while live (visible, uncovered, motion
// allowed): config.fps while the desktop is bare or something happens, config.idleFps while windows cover most of it.
// With reduced motion it draws one still frame and stops. tools/koi-bench.mjs measures it.
Item {
    id: pond

    property var config: null           // ProceduralCatalog koi block: { count, palette, theme, schemes, fixed, speed, idleFps, cell }
    property int fps: 24
    property bool live: false           // host: visible && active && motion allowed
    property bool idle: false           // host: the screen's workspace has windows, so only gaps show
    property point pointer: Qt.point(0.5, 0.5)     // 0..1 of the item
    property bool pointerInside: false

    readonly property string family: Theme.fontMono
    // the cell: upstream's 10 x 13 px at 1080p (glyphs at 0.74 of the row), from the type scale and the chosen size
    readonly property int cw: Math.max(6, Math.round(Theme.sizeMd * 0.9 * (pond.config ? pond.config.cell : 1) * Math.max(0.7, Math.min(1, pond.width / 1500))))
    readonly property int ch: Math.round(pond.cw * 1.3)
    readonly property int cols: Math.ceil(pond.width / pond.cw)
    readonly property bool dark: Theme.base.hslLightness < 0.5
    function rgb(c) { return [Math.round(c.r * 255), Math.round(c.g * 255), Math.round(c.b * 255)] }
    function hslOf(c) { return { h: c.hslHue < 0 ? -1 : c.hslHue * 360, s: c.hslSaturation, l: c.hslLightness } }
    // the schemes the koi wear: the catalog's, or the theme's prism colours as saddles
    readonly property var cfg: {
        if (!pond.config) return null
        const c = Object.assign({}, pond.config)
        if (c.theme) c.schemes = Catalog.themeSchemes([pond.hslOf(Theme.prismPrimary), pond.hslOf(Theme.prismSecondary), pond.hslOf(Theme.prismTertiary)])
        return c
    }
    // what the pond is built from; a change rebuilds the atlas and re-inits the worker (the koi keep swimming)
    readonly property var spec: pond.cfg && pond.width > 0 && pond.height > 0
        ? { w: Math.round(pond.width), h: Math.round(pond.height), cw: pond.cw, ch: pond.ch, most: pond.cfg.count,
            water: pond.rgb(Theme.base), ink: pond.rgb(Theme.text), dark: pond.dark, cfg: pond.cfg, gpu: pond.gpu } : null
    readonly property var palette: pond.spec ? KP.palette(pond.spec.water, pond.spec.ink, pond.spec.dark, pond.spec.cfg) : null
    readonly property int rows: Math.ceil(pond.height / pond.ch)
    // koi-pond.frag needs a scene graph with shaders; the software one gets the Canvas replay
    readonly property bool gpu: GraphicsInfo.api !== GraphicsInfo.Software
    onSpecChanged: rebuild.restart()

    // the frame being shown and what KoiPaint needs to place it
    property var frame: null
    property var view: null
    property string atlasUrl: ""
    property string pawUrl: ""          // the cat paw's mark glyphs (KoiPaint.drawPawAtlas)
    property int gen: 0
    property string tag: "pond"         // host: the screen's name; two ponds must not share a tag (one atlas file each)
    readonly property string atlasDir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property bool ready: false
    property bool pending: false        // a tick is out with the worker
    property bool busy: false           // a paw, food or rings: full frame rate
    property double lastTick: 0
    property double lastNotice: 0
    property int shown: 0               // koi in the last GPU frame (tools/pen-wall-check.mjs)
    property real workerMs: 0           // the worker's time for the last tick (KoiWorker reports it)
    signal painted(real ms)             // GUI-thread ms each frame took to hand over (tools/koi-bench.mjs)
    property var workerPhases: null     // [sim, raster, water, encode] ms of the last tick (tools/koi-bench.mjs)

    // GPU: fps, idleFps while windows cover the desktop. Canvas replay (software renderer): at most 24, half that while the
    // koi only swim (each koi re-sampled ~6x a second there)
    readonly property int topRate: pond.gpu ? pond.fps : Math.min(24, pond.fps)
    readonly property int rate: pond.idle && !pond.busy ? Math.min(pond.topRate, pond.config ? pond.config.idleFps : 10) : pond.gpu || pond.busy ? pond.topRate : Math.max(1, Math.round(pond.topRate / 2))

    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("Koi pond")

    Timer {
        id: rebuild
        interval: 60
        onTriggered: {
            if (!pond.spec) return
            pond.ready = false
            worker.sendMessage(Object.assign({ cmd: "init" }, pond.spec))
            pond.view = { cw: pond.cw, ch: pond.ch, cols: pond.cols, vw: pond.spec.w, vh: pond.spec.h, P: pond.palette, t: 0 }
            const s = KP.atlasSize(pond.atlasPalette, pond.cw, pond.ch)
            atlas.width = s.w
            atlas.height = s.h
            atlas.requestPaint()
            const ps = KP.pawAtlasSize(pond.cw, pond.ch)
            pawAtlas.width = ps.w
            pawAtlas.height = ps.h
            pawAtlas.requestPaint()
        }
    }

    // the glyph atlas, drawn once per palette / cell: white glyphs the shader tints (GPU), or one row per glyph colour
    readonly property var atlasPalette: pond.gpu ? ({ rows: [16777215] }) : pond.palette
    Canvas {
        id: atlas
        visible: false
        renderStrategy: Canvas.Immediate
        onPaint: {
            if (!pond.palette) return
            KP.drawAtlas(atlas.getContext("2d"), pond.atlasPalette, pond.cw, pond.ch, pond.family)
            // saved to a short file url: drawImage() looks an image up by its url on every stamp, so a data: url (tens of
            // kB of text) or an Image item costs ~100x more per glyph; the GPU view loads the same file as a texture
            pond.gen++
            const path = pond.atlasDir + "/chameleon-koi-" + pond.tag + "-" + (pond.gen % 2) + ".png"
            if (!atlas.save(path)) { console.warn("[!] koi: cannot write the glyph atlas to " + path); return }
            pond.atlasUrl = "file://" + path
        }
    }
    // the paw's marks as stamps, the same way (a paw draws ~200 a frame)
    Canvas {
        id: pawAtlas
        visible: false
        renderStrategy: Canvas.Immediate
        onPaint: {
            if (!pond.palette) return
            KP.drawPawAtlas(pawAtlas.getContext("2d"), pond.palette, pond.cw, pond.ch, pond.family)
            const path = pond.atlasDir + "/chameleon-koi-" + pond.tag + "-paw-" + (pond.gen % 2) + ".png"
            if (pawAtlas.save(path)) pond.pawUrl = "file://" + path
        }
    }
    // the view has its atlas (and, on the GPU, the markings): one full frame, then the timer takes over while live
    function markReady() {
        if (pond.ready) return
        pond.ready = true
        pond.kick()
    }

    WorkerScript {
        id: worker
        source: "KoiWorker.mjs"
        onMessage: m => {
            if (m.lut) { if (pond.gpu && body.item) body.item.setLut(m.lut); return }
            if (!m.frame || (pond.gpu !== (m.koi !== undefined))) { pond.pending = false; return }   // a tick from before a switch
            pond.pending = false
            pond.frame = m.frame
            pond.busy = m.busy
            pond.workerMs = m.ms
            pond.workerPhases = m.ph || null
            pond.shown = m.koi ? m.koi.length / 32 : 0
            if (pond.view) pond.view.t = m.frame.t
            if (body.item) body.item.apply(m)
        }
    }

    Loader {
        id: body
        anchors.fill: parent
        sourceComponent: pond.gpu ? gpuView : canvasView
    }
    Component {
        id: gpuView
        KoiGpuView { pond: pond }
    }
    Component {
        id: canvasView
        KoiCanvasView { pond: pond }
    }

    // one tick: real time since the last one (times the speed). Canvas replay only: a raster stride that re-samples each
    // koi about six times a second, and enough caustic rows that the water is redrawn ~3x a second
    function tick(full) {
        if (!pond.ready || pond.pending) return
        const now = Date.now()
        const dt = full ? 0 : Math.min(0.25, Math.max(0, (now - pond.lastTick) / 1000)) * (pond.config ? pond.config.speed : 1)
        pond.lastTick = now
        pond.pending = true
        const r = Math.max(1, pond.rate)
        worker.sendMessage({ cmd: "tick", dt: dt, stride: full ? 1 : Math.max(1, Math.round(r / 6)),
                             waterRows: full ? 0 : Math.ceil((pond.height / pond.ch) / Math.max(1, Math.round(r / 3))) })
    }
    // after a rebuild: one full frame (the water at once), then the timer takes over while live
    function kick() { pond.lastTick = Date.now(); pond.tick(true) }
    Timer {
        interval: Math.max(16, Math.round(1000 / Math.max(1, pond.rate)))
        repeat: true
        running: pond.live && pond.ready
        onRunningChanged: pond.lastTick = Date.now()
        onTriggered: pond.tick(false)
    }

    // events, all in pond pixels; only while live (a still pond takes no input)
    function paw(x, y) { if (pond.live && pond.ready) worker.sendMessage({ cmd: "paw", x: x, y: y }) }
    function feed(x, y, n) { if (pond.live && pond.ready) worker.sendMessage({ cmd: "feed", x: x, y: y, n: n || 0 }) }
    // a workspace switch: a ripple from the side the switch came from, startling the koi near it
    function ripple(direction) {
        if (!pond.live || !pond.ready) return
        const x = pond.width * (direction === -1 ? 0.7 : 0.3), y = pond.height * 0.5
        worker.sendMessage({ cmd: "startle", x: x, y: y, n: 0.8 })
    }
    // a new notification: a few pellets dropped somewhere along the upper third
    function drop() {
        if (!pond.live || !pond.ready) return
        const x = pond.width * (0.25 + 0.5 * Math.random()), y = pond.height * (0.2 + 0.15 * Math.random())
        worker.sendMessage({ cmd: "feed", x: x, y: y, n: 4 })
    }
    // the pointer resting on the bare desktop: the nearest idle koi leans over to look (the engine limits it to one every 3 s)
    onPointerChanged: {
        if (!pond.live || !pond.ready || !pond.pointerInside) return
        const now = Date.now()
        if (now - pond.lastNotice < 500) return
        pond.lastNotice = now
        worker.sendMessage({ cmd: "notice", x: pond.pointer.x * pond.width, y: pond.pointer.y * pond.height })
    }
}

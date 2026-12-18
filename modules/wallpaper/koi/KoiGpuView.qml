pragma ComponentBehavior: Bound
import QtQuick
import "KoiPaint.mjs" as KP

// KoiGpuView — the Koi pond drawn by koi-pond.frag: the worker sends each koi's spine (KoiGpu.koi, 32 numbers a koi) and
// the shader works out every cell, the water included, so a frame costs the GUI thread ~2 × koi matrix writes and a
// small overlay paint. Three textures feed it: the glyph atlas KoiPond saves (white glyphs), the markings table
// (KoiGpu.lut, painted once per init) and a cols × rows overlay of wake / ring / drop cells (KoiPaint.overlay). Food,
// bubbles and the cat paw are brief, so they stay on a Canvas that is only shown while one is out.
// The software renderer has no ShaderEffect: KoiPond uses KoiCanvasView there.
Item {
    id: gv

    required property Item pond
    property var runs: null             // KoiGpu.lut runs
    property var last: null             // the overlay frame painted last
    property bool extrasOn: false
    readonly property int lutRows: 48   // KoiGpu.LUT_H
    readonly property int lutKoi: 24    // KoiGpu.MOST
    readonly property matrix4x4 zero: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property bool ringsOn: false
    property rect exBox: Qt.rect(0, 0, 1, 1)
    property real canvasMs: 0           // the overlay / extras paints since the last frame (counted with the next one)
    anchors.fill: parent

    function rgb(c) { return Qt.vector4d(c[0] / 255, c[1] / 255, c[2] / 255, 1) }
    function scheme(i) {
        const P = gv.pond.palette, k = P && P.koi[i] ? P.koi[i] : null;
        if (!k)
            return Qt.matrix4x4();
        const c = [k.red, k.white, k.black, k.fin].map(v => v.map(x => Math.min(255, Math.max(0, x)) / 255));
        return Qt.matrix4x4(c[0][0], c[0][1], c[0][2], 1, c[1][0], c[1][1], c[1][2], 1, c[2][0], c[2][1], c[2][2], 1, c[3][0], c[3][1], c[3][2], 1);
    }
    function m4(k, o) {
        return Qt.matrix4x4(k[o], k[o + 1], k[o + 2], k[o + 3], k[o + 4], k[o + 5], k[o + 6], k[o + 7], k[o + 8], k[o + 9], k[o + 10], k[o + 11], k[o + 12], k[o + 13], k[o + 14], k[o + 15]);
    }
    function setLut(runs) {
        gv.runs = runs;
        lut.requestPaint();
        gv.checkReady();
    }
    function checkReady() {
        if (gv.runs && mask.status === Image.Ready)
            gv.pond.markReady();
    }
    // a worker frame: { frame, koi: [32 numbers a koi, deepest first], ... }
    function apply(m) {
        const a = Date.now(), k = m.koi, n = Math.min(24, k.length / 32);
        for (let i = 0; i < n; i++) {
            fx["k" + i + "a"] = gv.m4(k, i * 32);
            fx["k" + i + "b"] = gv.m4(k, i * 32 + 16);
        }
        fx.grid = Qt.vector4d(gv.pond.cols, gv.pond.rows, n, m.frame.t);
        if (m.rings || gv.ringsOn) {
            const r = m.rings;
            for (let j = 0; j < 4; j++)
                fx["r" + j] = r ? gv.m4(r, j * 16) : gv.zero;
            gv.ringsOn = r !== null;
        }
        // the overlay only while it has cells (or to clear the last ones)
        const fr = m.frame, has = fr.glyphs.length > 0 || fr.shade.length > 0;
        if (has || (gv.last && (gv.last.glyphs.length > 0 || gv.last.shade.length > 0))) {
            gv.last = fr;
            overlay.requestPaint();
        }
        const ex = fr.food.length > 0 || fr.bubbles.length > 0 || fr.paws.length > 0;
        if (ex) {
            // the canvas covers only what is out (64 px steps), so a pellet costs a small texture, not a screen
            const b = KP.extrasBox(gv.pond.view, fr), q = 64;
            const x0 = Math.max(0, Math.floor(b[0] / q) * q), y0 = Math.max(0, Math.floor(b[1] / q) * q);
            const x1 = Math.min(gv.width, Math.ceil(b[2] / q) * q), y1 = Math.min(gv.height, Math.ceil(b[3] / q) * q);
            const c = gv.exBox;
            if (!gv.extrasOn || x0 < c.x || y0 < c.y || x1 > c.x + c.width || y1 > c.y + c.height)
                gv.exBox = Qt.rect(x0, y0, Math.max(1, x1 - x0), Math.max(1, y1 - y0));
        }
        if (ex || gv.extrasOn) {
            gv.extrasOn = ex;
            extras.requestPaint();
        }
        gv.pond.painted(Date.now() - a + gv.canvasMs);
        gv.canvasMs = 0;
    }

    Image {
        id: mask
        visible: false
        cache: false
        smooth: true
        source: gv.pond.atlasUrl
        onStatusChanged: gv.checkReady()
    }
    Canvas {
        id: lut
        width: 128              // KoiGpu.LUT_W
        height: gv.lutRows * gv.lutKoi
        smooth: false
        onPaint: KP.lut(lut.getContext("2d"), lut.width, lut.height, gv.lutRows, gv.runs)
    }
    ShaderEffectSource {
        id: lutTex
        visible: false
        sourceItem: lut
        hideSource: true
        smooth: false
    }
    Canvas {
        id: overlay
        width: Math.max(1, gv.pond.cols)
        height: Math.max(1, gv.pond.rows)
        smooth: false
        renderStrategy: Canvas.Threaded
        onPaint: {
            const a = Date.now();
            KP.overlay(overlay.getContext("2d"), overlay.width, overlay.height, gv.last);
            gv.canvasMs += Date.now() - a;
        }
    }
    ShaderEffectSource {
        id: overlayTex
        visible: false
        sourceItem: overlay
        hideSource: true
        smooth: false
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        blending: false
        readonly property var pal: gv.pond.palette
        property vector4d view: Qt.vector4d(gv.width, gv.height, gv.pond.cw, gv.pond.ch)
        property vector4d grid: Qt.vector4d(gv.pond.cols, gv.pond.rows, 0, 0)
        property vector4d look: Qt.vector4d(gv.pond.dark ? 1 : 0, Math.max(0.5, gv.pond.cw * 0.05), gv.lutRows, gv.lutRows * gv.lutKoi)
        property vector4d waterC: fx.pal ? gv.rgb(fx.pal.water) : Qt.vector4d(0, 0, 0, 1)
        property vector4d inkC: fx.pal ? gv.rgb(fx.pal.ink) : Qt.vector4d(1, 1, 1, 1)
        property vector4d shadeC: !fx.pal || fx.pal.dark ? Qt.vector4d(0, 0, 0, 1) : gv.rgb(fx.pal.water.map(v => v * 0.55))
        property vector4d eyeC: fx.pal ? gv.rgb(fx.pal.eye) : Qt.vector4d(0, 0, 0, 1)
        property matrix4x4 sc0: gv.scheme(0)
        property matrix4x4 sc1: gv.scheme(1)
        property matrix4x4 sc2: gv.scheme(2)
        property matrix4x4 sc3: gv.scheme(3)
        property var atlas: mask
        property var skinLut: lutTex
        property var overlay: overlayTex
        property matrix4x4 r0: gv.zero
        property matrix4x4 r1: gv.zero
        property matrix4x4 r2: gv.zero
        property matrix4x4 r3: gv.zero
        property matrix4x4 k0a
        property matrix4x4 k0b
        property matrix4x4 k1a
        property matrix4x4 k1b
        property matrix4x4 k2a
        property matrix4x4 k2b
        property matrix4x4 k3a
        property matrix4x4 k3b
        property matrix4x4 k4a
        property matrix4x4 k4b
        property matrix4x4 k5a
        property matrix4x4 k5b
        property matrix4x4 k6a
        property matrix4x4 k6b
        property matrix4x4 k7a
        property matrix4x4 k7b
        property matrix4x4 k8a
        property matrix4x4 k8b
        property matrix4x4 k9a
        property matrix4x4 k9b
        property matrix4x4 k10a
        property matrix4x4 k10b
        property matrix4x4 k11a
        property matrix4x4 k11b
        property matrix4x4 k12a
        property matrix4x4 k12b
        property matrix4x4 k13a
        property matrix4x4 k13b
        property matrix4x4 k14a
        property matrix4x4 k14b
        property matrix4x4 k15a
        property matrix4x4 k15b
        property matrix4x4 k16a
        property matrix4x4 k16b
        property matrix4x4 k17a
        property matrix4x4 k17b
        property matrix4x4 k18a
        property matrix4x4 k18b
        property matrix4x4 k19a
        property matrix4x4 k19b
        property matrix4x4 k20a
        property matrix4x4 k20b
        property matrix4x4 k21a
        property matrix4x4 k21b
        property matrix4x4 k22a
        property matrix4x4 k22b
        property matrix4x4 k23a
        property matrix4x4 k23b
        fragmentShader: "koi-pond.frag.qsb"
    }

    Canvas {
        id: extras
        x: gv.exBox.x
        y: gv.exBox.y
        width: gv.exBox.width
        height: gv.exBox.height
        visible: gv.extrasOn
        renderStrategy: Canvas.Threaded
        property string marks: ""
        function loadMarks() {
            const u = gv.pond.pawUrl;
            if (!u || u === extras.marks)
                return;
            if (extras.marks)
                extras.unloadImage(extras.marks);
            extras.marks = u;
            extras.loadImage(u);
        }
        Component.onCompleted: extras.loadMarks()
        Connections {
            target: gv.pond
            function onPawUrlChanged() { extras.loadMarks() }
        }
        onPaint: {
            if (!gv.pond.view)
                return;
            const a = Date.now(), ctx = extras.getContext("2d");
            ctx.save();
            ctx.translate(-extras.x, -extras.y);
            const marks = gv.pond.pawUrl && extras.isImageLoaded(gv.pond.pawUrl) ? gv.pond.pawUrl : null;
            KP.extras(ctx, gv.pond.view, gv.pond.frame, gv.pond.family, marks);
            ctx.restore();
            gv.canvasMs += Date.now() - a;
        }
    }
}

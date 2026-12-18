pragma ComponentBehavior: Bound
import QtQuick
import "KoiPaint.mjs" as KP

// KoiCanvasView — the Koi pond on two Context2D canvases, for the software renderer (no ShaderEffect; KoiGpuView is
// the usual path). The worker (KoiWorker.mjs) works out every cell; this replays the frame: `water` (pond colour +
// caustic net, redrawn a few times a second) under `life` (shadows, koi tiles and glyphs, wake, rings, food, the cat
// paw). Glyphs are stamps from the glyph atlas KoiPond saves (fillText costs ~15x a drawImage).
Item {
    id: cv

    required property Item pond
    property var waterList: null
    anchors.fill: parent

    // a worker frame: { frame, water (or null), ... }
    function apply(m) {
        if (m.water) {
            cv.waterList = m.water;
            water.requestPaint();
        }
        life.requestPaint();
    }
    function atlasLoaded() {
        const u = cv.pond.atlasUrl;
        if (u && water.isImageLoaded(u) && life.isImageLoaded(u))
            cv.pond.markReady();
    }
    // a new atlas file: drop the old one, load the new one into both canvases
    property string loaded: ""
    function loadAtlas() {
        const u = cv.pond.atlasUrl;
        if (!u || u === cv.loaded)
            return;
        if (cv.loaded) {
            water.unloadImage(cv.loaded);
            life.unloadImage(cv.loaded);
        }
        cv.loaded = u;
        water.loadImage(u);
        life.loadImage(u);
        cv.atlasLoaded();
    }
    property string marks: ""
    function loadMarks() {
        const u = cv.pond.pawUrl;
        if (!u || u === cv.marks)
            return;
        if (cv.marks)
            life.unloadImage(cv.marks);
        cv.marks = u;
        life.loadImage(u);
    }
    Connections {
        target: cv.pond
        function onAtlasUrlChanged() { cv.loadAtlas() }
        function onPawUrlChanged() { cv.loadMarks() }
    }
    Component.onCompleted: {
        cv.loadAtlas();
        cv.loadMarks();
    }

    Canvas {
        id: water
        anchors.fill: parent
        renderStrategy: Canvas.Threaded
        onImageLoaded: cv.atlasLoaded()
        onPaint: {
            if (!cv.pond.view)
                return;
            KP.water(water.getContext("2d"), cv.pond.view, cv.waterList, cv.pond.ready ? cv.pond.atlasUrl : null);
        }
    }
    Canvas {
        id: life
        anchors.fill: parent
        renderStrategy: Canvas.Threaded
        onImageLoaded: cv.atlasLoaded()
        onPaint: {
            if (!cv.pond.view)
                return;
            const a = Date.now();
            const marks = cv.marks && life.isImageLoaded(cv.marks) ? cv.marks : null;
            KP.life(life.getContext("2d"), cv.pond.view, cv.pond.frame, cv.pond.ready ? cv.pond.atlasUrl : null, cv.pond.family, marks);
            cv.pond.painted(Date.now() - a);
        }
    }
}

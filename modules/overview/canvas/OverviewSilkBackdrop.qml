pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.wallpaper
import "../../wallpaper/ProceduralCatalog.js" as SilkCatalog

// OverviewSilkBackdrop — the workspace overview's background: the Silk field from the wallpaper switcher, using the global look
// unless the Silk wallpaper supplies its own and tinted by the wallpaper's swatch. It drifts on
// its own frame clock, parts around the pointer, glides sideways when the active workspace changes and moves
// with music while a player is playing (SilkAudio holds a cava ref only then).
Item {
    id: root

    required property var host           // CanvasOverview
    required property var inkLayer       // OverviewInkLayer: inkTime, mouseStrength, mousePos
    readonly property string chosenLook: ((ShellState.layout || {}).wallProcedural === "silk")
        ? SilkCatalog.silk((ShellState.layout || {}).wallProceduralParams || {}).look
        : ((ShellState.layout || {}).inkBackdrop || "ribbons")
    property int _lastWs: 0
    property real _time: 0          // own clock (the ink clock stops when overview ink is off)
    property real _idleAcc: 0
    property real _clock: 0
    property real _gap: 0           // since the last picture
    property real _lastInput: -9
    property vector2d _lastPos: Qt.vector2d(-999, -999)
    readonly property bool _live: root.visible && root.host.shown && !Theme.reducedMotion && root.chosenLook !== "off"
    property bool _busy: true
    property bool _rest: false      // nothing has moved for a while: the field holds its last frame until something does
    property real _pace: 1
    function _wake() { if (!_rest) return; _rest = false; _lastInput = _clock; _busy = true }
    Connections { target: root.inkLayer; function onMousePosChanged() { root._wake() } }
    Connections { target: music; function onListeningChanged() { root._wake() } }
    // full rate while the pointer moved in the last 1.5 s, a glide/kick plays or music moves it; 15 fps while it slows down
    function _tick(dt) {
        root._clock += dt
        root._gap += dt
        if (silk.settling) root._lastInput = root._clock
        const quiet = !music.listening && !music.moving && !silk.settling
        const left = quiet ? (root._lastInput + 3.4 - root._clock) / 1.2 : 1
        root._pace += (Math.max(0, Math.min(1, left)) - root._pace) * Math.min(1, dt * 6)
        root._idleAcc += dt * root._pace * (1 + 0.8 * Math.min(1.5, music.mids))
        music.step(dt)
        const p = root.inkLayer.mousePos
        if (Math.abs(p.x - root._lastPos.x) + Math.abs(p.y - root._lastPos.y) > 0.5) { root._lastPos = p; root._lastInput = root._clock }
        const busy = silk.settling || music.moving || root._clock - root._lastInput < 1.5
        if (busy || root._gap >= 1 / 15) { root._time += root._idleAcc; root._idleAcc = 0; root._gap = 0 }
        root._busy = busy
        root._rest = left <= 0 && root._pace < 0.02
    }

    Accessible.ignored: true

    SilkField {
        id: silk
        anchors.fill: parent
        look: root.chosenLook
        visible: root.chosenLook !== "off"
        time: root._time
        swatch: WallpaperService.swatch || []
        mouseStrength: root.inkLayer.mouseStrength
        mousePos: root.inkLayer.mousePos
        audio: Qt.vector4d(music.bass, music.mids, music.highs, 0)
        pulse: music.flare * 0.6
        // the wallpaper's own swatch, kept calmer than the launcher but actually coloured: the signal-hue guard
        // faded it to grey whenever the palette's hues sat next to the accent (the common single-hue wallpaper)
        avoidHue: -1
        chroma: 0.7
    }
    // a darker band behind the card rows so the field reads as backdrop, not texture under the cards
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.12; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
            GradientStop { position: 0.3; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.5) }
            GradientStop { position: 0.78; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.5) }
            GradientStop { position: 0.95; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0) }
        }
    }

    SilkAudio { id: music; active: silk.visible && root.host.shown && !Theme.reducedMotion }
    // the vsync clock runs only while busy; idle, a 15 fps timer steps the field (it still notices the pointer and music)
    FrameAnimation {
        running: root._live && root._busy && !root._rest
        onTriggered: root._tick(Math.min(0.05, frameTime))
    }
    Timer {
        interval: 67; repeat: true
        running: root._live && !root._busy && !root._rest
        onTriggered: root._tick(0.067)
    }
    on_LiveChanged: if (_live) { _busy = true; _rest = false; _lastInput = _clock }

    Connections {
        target: root.host
        function onActiveIdChanged() {
            const id = root.host.activeId
            if (root._lastWs > 0 && id > 0 && id !== root._lastWs && root.host.shown && silk.visible) { silk.glide(id > root._lastWs ? 1 : -1); root._wake(); root._busy = true }
            root._lastWs = id
        }
    }
    Component.onCompleted: root._lastWs = root.host.activeId
}

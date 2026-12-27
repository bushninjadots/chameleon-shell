pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "content"
import "../../services/widgets/WidgetLayoutMath.js" as WM

// VisualizerWidget — Host & Matugen-adaptive router for the 12 desktop audio visualiser styles.
Item {
    id: root
    property QtObject widgetInk: Theme
    property QtObject widgetVisual: null      // WidgetVisualContext (null: Original)
    property bool active: true
    property var widgetData: ({})
    property color accentPrimary: Theme.prismPrimary
    property color accentSecondary: Theme.prismSecondary
    property bool isFrameless: false
    property var wallTex: null
    // the edge of the screen frame it hangs from ("" on the desktop): it grows from that edge, upright at the left and right
    property string edge: ""
    readonly property bool turns: edge !== "" && edge !== "bottom" && style !== "radial"
    readonly property bool upright: turns && edge !== "top"
    readonly property bool bare: turns            // the faces leave their line of words to this file, so it is never turned

    readonly property var validStyles: [
        "radial", "horizon", "strands", "waves", "bars",
        "mirror", "led", "spikes", "dots", "scope", "liquid", "helix"
    ]
    readonly property string style: {
        const s = String((widgetData && widgetData.style) || "horizon")
        return validStyles.indexOf(s) >= 0 ? s : "horizon"
    }
    readonly property string tone: WM.TONES.includes(widgetData?.tone) ? widgetData.tone : "prism"
    readonly property color accentTertiary: root.widgetInk.adapt ? root.widgetInk.adapt(Theme.prismTertiary) : Theme.prismTertiary
    readonly property var customInks: tone === "mono"
        ? [String(root.widgetInk.text), String(root.widgetInk.textSecondary), String(root.widgetInk.text)]
        : tone === "signal"
            ? [String(root.widgetInk.signal), String(root.widgetInk.nominal), String(root.widgetInk.text)]
            : [String(root.accentPrimary), String(root.accentTertiary), String(root.accentSecondary), String(root.widgetInk.text)]

    UsersDemand { service: MprisService; active: root.visible && root.active }

    // Own a single AudioService.spectrumUsers refcount for whichever face is active.
    property bool holdingAudio: false
    // Only while something plays (a PipeWire stream, so games and browser tabs count too): cava costs CPU even in silence.
    readonly property bool canListen: root.visible && root.active && root.width > 0
    readonly property bool shouldHoldAudio: canListen && (AudioService.playbackStreamRunning || MprisService.playing)
    property bool watchingPlayback: false
    function syncWatch() {
        if (canListen === watchingPlayback) return
        watchingPlayback = canListen
        AudioService.playbackStateUsers += canListen ? 1 : -1
    }
    onCanListenChanged: syncWatch()
    function syncAudio() {
        if (shouldHoldAudio && !holdingAudio) {
            AudioService.spectrumUsers++
            holdingAudio = true
        } else if (!shouldHoldAudio && holdingAudio) {
            AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1)
            holdingAudio = false
        }
    }
    onShouldHoldAudioChanged: syncAudio()
    Component.onCompleted: { syncWatch(); syncAudio() }
    Component.onDestruction: {
        // clear the flags too: `visible` can still change during teardown and would release a second time
        if (holdingAudio) { AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1); holdingAudio = false }
        if (watchingPlayback) { AudioService.playbackStateUsers--; watchingPlayback = false }
    }

    readonly property var spectrum: AudioService.spectrum || []
    readonly property real bass: _avgRange(0, 6)
    readonly property real mid: _avgRange(6, 18)
    readonly property real high: _avgRange(18, 32)
    readonly property real energy: _avgRange(0, 32)
    readonly property bool isLive: energy > 0.015
    // nothing playing → dormant: WidgetFrame fades the whole widget away (no label, no line, no frame). It wakes the
    // moment a player plays or sound comes through (games, browser tabs without MPRIS), and sleeps 2.5 s after both stop
    // so a gap between tracks doesn't blink it.
    readonly property bool sounding: isLive || MprisService.playing
    property bool awake: sounding
    readonly property bool dormant: !awake
    onSoundingChanged: if (sounding) { awake = true; sleepTimer.stop() } else sleepTimer.restart()
    Timer { id: sleepTimer; interval: 2500; onTriggered: root.awake = root.sounding }
    readonly property string trackLabel: MprisService.hasPlayer && MprisService.title
        ? MprisService.title + (MprisService.artist ? " · " + MprisService.artist : "")
        : "AUDIO // " + style.toUpperCase()

    function _avgRange(a, b) {
        const arr = root.spectrum
        if (!arr || !arr.length) return 0
        const hi = Math.min(arr.length, b)
        let sum = 0
        for (let i = a; i < hi; i++) sum += Number(arr[i]) || 0
        return hi > a ? sum / (hi - a) : 0
    }

    readonly property bool isHeroFace: style === "radial" || style === "horizon" || style === "liquid" || style === "helix"
    // SYS.CFG › DESKTOP › WIDGETS and the editor's SHAPE panel (components/vis/visShape.mjs); the hero faces draw their own
    // (while the editor's Shape panel drags a slider it previews through the frame's visual draft)
    readonly property var shapeSrc: widgetVisual && widgetVisual.draft ? widgetVisual.effective : widgetData
    readonly property var shape: ({ count: shapeSrc?.visCount, caps: shapeSrc?.visCaps, weight: shapeSrc?.visWeight,
                                    lean: shapeSrc?.visLean, bend: shapeSrc?.visBend })

    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            visible: !root.isHeroFace || root.turns && root.style !== "helix"
            Layout.fillWidth: true
            spacing: 6
            VisualMark {
                visualCtx: root.widgetVisual
                width: 9; height: 9
                color: root.isLive ? root.accentPrimary : root.widgetInk.muted
                Behavior on color { enabled: (root.widgetVisual?.motionOn ?? true) && Theme.animMs(120) > 0; ColorAnimation { duration: Theme.animMs(120) } }
            }
            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.trackLabel.toUpperCase()
                color: root.widgetInk.textSecondary; elide: Text.ElideRight
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (root.widgetVisual?.typeScale || 1)); font.weight: Font.Medium
            }
            Text {
                visible: !root.upright
                text: root.style.toUpperCase()
                color: root.accentPrimary
                font.family: Theme.fontMono; font.pixelSize: Math.round(Theme.sizeXs * (root.widgetVisual?.typeScale || 1)); font.weight: Font.Bold
            }
        }

        Item {
            id: stage
            Layout.fillWidth: true
            Layout.fillHeight: true

            // drawn as for the bottom edge, then turned and mirrored to the one it hangs from; low notes stay left or on top
            transform: Scale { origin.x: stage.width / 2; origin.y: stage.height / 2; xScale: root.turns && root.edge === "right" ? -1 : 1; yScale: root.turns && root.edge === "top" ? -1 : 1 }
            Item {
                id: turned
                anchors.centerIn: parent
                width: root.upright ? stage.height : stage.width
                height: root.upright ? stage.width : stage.height
                rotation: root.upright ? 90 : 0

                Loader {
                    id: heroLoader
                    anchors.fill: parent
                    active: root.visible && root.isHeroFace
                    source: root.style === "radial" ? Qt.resolvedUrl("vis/VisRadialFace.qml")
                          : root.style === "helix" ? Qt.resolvedUrl("vis/VisHelixFace.qml")
                          : root.style === "liquid" ? Qt.resolvedUrl("vis/VisLiquidFace.qml") : Qt.resolvedUrl("vis/VisHorizonFace.qml")
                    onLoaded: if (item) item.host = root
                }
                SpectrumVis {
                    id: linearVis
                    anchors.fill: parent
                    wanted: false
                    style: root.isHeroFace ? "strands" : root.style
                    colourMode: root.tone === "mono" ? "mono" : "prism"
                    customInks: root.customInks
                    shape: root.shape
                    visual: root.widgetVisual ? root.widgetVisual.visual : "original"
                    visible: !root.isHeroFace
                }
            }
        }
    }
}

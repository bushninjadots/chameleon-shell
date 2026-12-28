pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.news
import "../../../components/FileUrl.js" as FileUrl
import "../../../services/news/PageRules.js" as Rules

// PressPicture — the picture of the Front page widget: the story's own, or Cham when it has none, printed in dots
// (shaders/news-press.frag). The next one is printed over it from top to bottom, and the dots swell with the voice.
// Without a graphics card the picture stands there as it is.
Item {
    id: root
    clip: !gpu
    property var story: null
    property bool gpu: true
    property bool motionOn: true
    property bool here: true
    property bool saying: false            // the voice tells this story now
    property color ink: Theme.text
    property color accent: Theme.prismPrimary
    readonly property bool light: ink.hslLightness < 0.5         // dark ink on light paper
    readonly property var file: NewsPage.picture(story)          // undefined: still on its way
    readonly property string want: (story ? story.id : "") + "\n" + (file === undefined ? "?" : file)
    onWantChanged: Qt.callLater(turn)
    Component.onCompleted: turn()

    property bool second: false            // which plate is seen
    property var pages: [{ key: "" }, { key: "" }]
    property int _next: -1                 // the plate that waits for its picture
    function turn() {
        if (file === undefined && !late.over) { if (!late.running) late.restart(); if (pages[second ? 1 : 0].key) return }
        const key = (story ? story.id : "none") + "\n" + (file || "")
        if (pages[second ? 1 : 0].key === key && _next < 0) return
        const k = second ? 0 : 1, p = pages.slice()
        p[k] = { key: key, file: file || "", scene: Rules.scene(story), mood: Rules.mood(story) }
        _next = k; pages = p
        Qt.callLater(ready)
    }
    function ready() {
        if (_next < 0 || !(_next ? plateB : plateA).ready) return
        second = _next === 1; _next = -1
        if (motionOn && here) sweep.restart(); else press = 1
    }
    onStoryChanged: late.over = false
    Timer { id: late; property bool over: false; interval: 1200; onTriggered: { over = true; root.turn() } }
    property real press: 1
    NumberAnimation { id: sweep; target: root; property: "press"; from: 0; to: 1; duration: Theme.animMs(900); easing.type: Easing.InOutSine; onStopped: root.press = 1 }

    component Plate: Item {
        id: plate
        property var page: ({})
        property bool seen: false
        readonly property bool ready: picture.status !== Image.Loading
        onReadyChanged: if (ready) root.ready()
        width: root.width; height: root.height
        Image {
            id: picture
            anchors.fill: parent
            source: plate.page.file ? FileUrl.of(plate.page.file) : ""
            sourceSize.width: 800
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            Accessible.ignored: true
        }
        Loader {
            anchors.fill: parent
            active: Boolean(plate.page.scene) && (!plate.page.file || picture.status === Image.Error)
            sourceComponent: PaperCham {
                scene: plate.page.scene; mood: plate.page.mood
                alive: plate.seen && root.here && root.motionOn
                saying: root.saying && plate.seen
                loud: saying && root.motionOn ? NewsVoice.loud : 0
                fg: root.ink; bg: root.light === Theme.isLight ? Theme.base : Theme.text
                skin: root.skin
            }
        }
    }
    // his skin is told from the ink by its colour, so it has one even where the accent was lifted to white for the wallpaper
    readonly property color own: accent.hsvSaturation > 0.25 ? accent : Theme.prismPrimary
    readonly property color skin: own.hsvSaturation < 0.12 ? own : Qt.hsva(own.hsvHue, Math.max(0.78, own.hsvSaturation), Math.max(0.62, own.hsvValue), 1)

    Plate { id: plateA; page: root.pages[0]; seen: !root.second || root.press < 1; visible: root.gpu || !root.second }
    Plate { id: plateB; page: root.pages[1]; seen: root.second || root.press < 1; visible: root.gpu || root.second }
    ShaderEffectSource { id: texA; sourceItem: root.gpu ? plateA : null; hideSource: root.gpu; live: root.here && plateA.seen; visible: false; smooth: true }
    ShaderEffectSource { id: texB; sourceItem: root.gpu ? plateB : null; hideSource: root.gpu; live: root.here && plateB.seen; visible: false; smooth: true }
    NewsGlow {
        anchors.fill: parent
        visible: root.gpu && root.width > 0 && root.height > 0
        property var was: root.second ? texA : texB
        property var next: root.second ? texB : texA
        property real swell: root.saying && root.motionOn ? 1 : 0
        mood: Qt.vector4d(swell ? NewsVoice.loud : 0, 0, root.press, root.light ? 1 : 0)
        more: Qt.vector4d(Math.max(3, Math.min(4.6, root.width / 88)), 0, 0, 0)
        bandsA: swell ? Qt.vector4d(NewsVoice.level(0), NewsVoice.level(1), NewsVoice.level(2), NewsVoice.level(3)) : Qt.vector4d(0, 0, 0, 0)
        bandsB: swell ? Qt.vector4d(NewsVoice.level(4), NewsVoice.level(5), NewsVoice.level(6), NewsVoice.level(7)) : Qt.vector4d(0, 0, 0, 0)
        inkA: rgba(root.ink); inkB: rgba(root.accent)
        fragmentShader: Qt.resolvedUrl("../../../components/shaders/news-press.frag.qsb")
    }
}

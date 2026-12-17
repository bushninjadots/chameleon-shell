pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../services/wallpaper/WallTransition.js" as WT

// WallpaperTransition — plays a shader wallpaper switch (PIXELS / DISSOLVE / INK / GLITCH)
// on one screen for both final switches and live previews. Pointer-transparent bottom layer.
PanelWindow {
    id: win
    required property var modelData
    readonly property var job: WallpaperService.shaderJob ? {
        id: WallpaperService.shaderJob.id, from: WallpaperService.shaderJob.from, to: WallpaperService.shaderJob.to,
        kind: WallpaperService.shaderJob.kind, dir: WallpaperService.shaderJob.dir || 0,
        durationMs: WallpaperService.shaderJob.durationMs || WallpaperService.transitionMs,
        preview: Boolean(WallpaperService.shaderJob.preview), fit: WallpaperService.shaderJob.fit || "Fill"
    } : null
    readonly property int jobId: win.job ? win.job.id : 0
    readonly property string fromUrl: win.job ? win._toUrl(win.job.from) : ""
    readonly property string toUrl: win.job ? win._toUrl(win.job.to) : ""
    readonly property size targetSize: Qt.size(
        Math.max(1, Math.round(win.width > 0 ? win.width : (win.screen ? win.screen.width : 1920))),
        Math.max(1, Math.round(win.height > 0 ? win.height : (win.screen ? win.screen.height : 1080)))
    )
    readonly property bool ready: win.job !== null
        && fromImg.status === Image.Ready && String(fromImg.source) === win.fromUrl
        && toImg.status === Image.Ready && String(toImg.source) === win.toUrl
    readonly property bool failed: fromImg.status === Image.Error || toImg.status === Image.Error
    property real progress: 0
    property bool started: false

    function _toUrl(p) {
        if (!p) return ""
        const s = String(p)
        if (s.indexOf("file://") === 0) return s
        const h = new RegExp(String.fromCharCode(35), "g")
        return "file://" + s.replace(/%/g, "%25").replace(h, "%23").replace(/\?/g, "%3F")
    }

    screen: win.modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "chameleon-wallswap"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function start() {
        if (win.started || !win.job || !win.ready) return
        fromSrc.scheduleUpdate(); toSrc.scheduleUpdate()
        win.started = true
        WallpaperService.commitShader(win.job.id)
        anim.start()
    }
    onJobIdChanged: {
        anim.stop(); hold.stop()
        win.started = false; win.progress = 0
        const jid = win.jobId
        if (!jid) return
        Qt.callLater(() => { if (win && win.job && win.job.id === jid && win.ready && !win.started) win.start() })
    }
    onReadyChanged: if (win.ready) win.start()
    Component.onCompleted: if (win.ready) win.start()
    onFailedChanged: if (win.failed && win.job && !win.started) {
        win.started = true
        WallpaperService.commitShader(win.job.id, win.job.preview ? "none" : "fade")
        WallpaperService.finishShader(String(win.modelData.name), win.job.id)
    }

    Image {
        id: fromImg
        anchors.fill: parent
        source: win.fromUrl
        fillMode: win.job && win.job.fit === "Fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        sourceSize: win.targetSize
        asynchronous: true; cache: false
        visible: !shader.visible
    }
    Image {
        id: toImg
        anchors.fill: parent
        source: win.toUrl
        fillMode: win.job && win.job.fit === "Fit" ? Image.PreserveAspectFit : Image.PreserveAspectCrop
        sourceSize: win.targetSize
        asynchronous: true; cache: false
        visible: false
    }
    ShaderEffectSource { id: fromSrc; sourceItem: fromImg; hideSource: shader.visible; live: false; visible: false }
    ShaderEffectSource { id: toSrc; sourceItem: toImg; live: false; visible: false }
    ShaderEffect {
        id: shader
        anchors.fill: parent
        visible: win.started && win.ready
        property var fromTex: fromSrc
        property var toTex: toSrc
        property real progress: win.progress
        property real kind: win.job ? (WT.SHADER_KIND[win.job.kind] ?? 1) : 1
        property real aspect: win.height > 0 ? win.width / win.height : 1.78
        property real dir: win.job ? (win.job.dir || 0) : 0
        fragmentShader: Qt.resolvedUrl("../components/shaders/wall-swap.frag.qsb")
    }
    NumberAnimation {
        id: anim
        target: win
        property: "progress"
        from: 0; to: 1
        duration: Math.max(220, (win.job && win.job.durationMs) ? win.job.durationMs : WallpaperService.transitionMs)
        easing.type: Easing.InOutCubic
        onFinished: hold.start()
    }
    Timer { id: hold; interval: (win.job && win.job.preview) ? 120 : 250; onTriggered: WallpaperService.finishShader(String(win.modelData.name), win.job ? win.job.id : undefined) }
}

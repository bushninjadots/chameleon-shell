pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// WallpaperTransition — plays a shader wallpaper switch (PIXELS / DISSOLVE / GLITCH, components/shaders/wall-swap.frag)
// on one screen. Created by shell.qml only while WallpaperService.shaderJob is set: it covers the wallpaper with the
// old picture, tells the service to let awww swap at once underneath, runs the effect, then goes away. Sits on the
// bottom layer: above awww's wallpaper, below windows and bars. Pointer-transparent.
PanelWindow {
    id: win
    required property var modelData
    // the job as it was when this layer opened (commitShader replaces the object; the pictures stay the same)
    readonly property var job: WallpaperService.shaderJob ? { id: WallpaperService.shaderJob.id, from: WallpaperService.shaderJob.from, to: WallpaperService.shaderJob.to, kind: WallpaperService.shaderJob.kind } : null
    readonly property bool ready: fromImg.status === Image.Ready && toImg.status === Image.Ready
    readonly property bool failed: fromImg.status === Image.Error || toImg.status === Image.Error
    property real progress: 0
    property bool started: false

    screen: win.modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "chameleon-wallswap"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function start() {
        if (win.started || !win.job) return
        win.started = true
        WallpaperService.commitShader()   // awww swaps (once, for all screens) under the old picture we now show
        anim.start()
    }
    onReadyChanged: if (win.ready) win.start()
    onFailedChanged: if (win.failed && win.job && !win.started) { win.started = true; WallpaperService.commit(win.job.to, "fade", "center"); WallpaperService.finishShader(String(win.modelData.name), win.job.id) }

    Image {
        id: fromImg
        anchors.fill: parent
        source: win.job ? "file://" + win.job.from : ""
        fillMode: Image.PreserveAspectCrop          // = awww --resize crop
        sourceSize: Qt.size(win.width, win.height)
        asynchronous: true
        cache: false
        visible: !shader.visible
    }
    Image {
        id: toImg
        anchors.fill: parent
        source: win.job ? "file://" + win.job.to : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(win.width, win.height)
        asynchronous: true
        cache: false
        visible: false
    }
    ShaderEffectSource { id: fromSrc; sourceItem: fromImg; hideSource: shader.visible; live: false; visible: false }
    ShaderEffectSource { id: toSrc; sourceItem: toImg; live: false; visible: false }
    ShaderEffect {
        id: shader
        anchors.fill: parent
        visible: win.started
        property var fromTex: fromSrc
        property var toTex: toSrc
        property real progress: win.progress
        property real kind: win.job ? ({ pixels: 0, dissolve: 1, glitch: 2 })[win.job.kind] ?? 1 : 1
        property real aspect: win.height > 0 ? win.width / win.height : 1.78
        fragmentShader: Qt.resolvedUrl("../components/shaders/wall-swap.frag.qsb")
    }
    NumberAnimation {
        id: anim
        target: win
        property: "progress"
        from: 0; to: 1
        duration: Math.max(300, WallpaperService.transitionMs)
        easing.type: Easing.InOutCubic
        onFinished: hold.start()
    }
    // a beat at the end so awww has surely painted the new picture before this layer disappears
    Timer { id: hold; interval: 250; onTriggered: WallpaperService.finishShader(String(win.modelData.name), win.job ? win.job.id : undefined) }
}

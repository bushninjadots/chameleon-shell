pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components
import qs.modules.visuals
import "../../../components/FileUrl.js" as FileUrl

// RoomBackdrop — the room itself: your wallpaper with the lights turned down (components/shaders/overview-room) and, while
// music plays, a little of the visualiser as smoke, drawn small and 30 times a second (InkClock).
Item {
    id: root
    required property var ov                    // RoomOverview
    property bool _thumb: false                 // the file itself can't be shown (a video): its thumbnail can
    readonly property string path: ov.wallpaper
    onPathChanged: _thumb = false
    readonly property bool smoking: ov.running && ov.open && ov.ink && !BatteryWatch.discharging && !InkLevel.light && MprisService.playing
    Accessible.ignored: true

    Rectangle { id: plain; width: 4; height: 4; color: Theme.elevated }                 // no wallpaper to show (yet)
    Image {
        id: wall
        width: root.width; height: root.height
        source: root.path === "" ? "" : root._thumb ? WallpaperService.thumbFor(root.path) : FileUrl.of(root.path)
        sourceSize: Qt.size(1920, 1080)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true; smooth: true
        visible: false
        onStatusChanged: if (status === Image.Error && !root._thumb && root.path !== "") root._thumb = true
    }
    ShaderEffectSource {
        id: wallTex
        width: 1; height: 1
        visible: false
        sourceItem: wall.status === Image.Ready ? wall : plain
        hideSource: true
        smooth: true; mipmap: true
        textureSize: Qt.size(Math.min(1920, Math.max(1, root.width)), Math.min(1920, Math.max(1, root.width)) * Math.max(1, root.height) / Math.max(1, root.width))
    }
    Loader {
        id: smoke
        active: root.smoking
        width: 640; height: 360
        sourceComponent: VisualsStage {
            id: vis
            look: "silk"; paced: true; live: true; output: root.ov.outputName; pixels: 130000
            InkClock { live: true; fast: false; onTick: dt => vis.tick(dt) }
        }
    }
    Item { id: nothing; width: 4; height: 4 }                 // stands in for the smoke when there is none
    ShaderEffectSource {
        id: smokeTex
        width: 1; height: 1
        visible: false
        sourceItem: smoke.item || nothing
        hideSource: true
        smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        readonly property var wall: wallTex
        readonly property var music: smokeTex
        readonly property real dark: root.ov.motion.still ? 1 : Math.pow(1 - Math.max(0, Math.min(1, root.ov.motion.n)), 0.7)
        property real quiet: root.ov.searching ? 1 : 0       // while you search the picture steps back behind the words
        Behavior on quiet { NumberAnimation { duration: Theme.animMs(220) } }
        property real smoke: root.smoking ? 0.16 * (root.ov.searching ? 0.4 : 1) : 0
        Behavior on smoke { NumberAnimation { duration: Theme.animMs(600) } }
        readonly property var opening: root.ov.opening
        readonly property vector2d box: Qt.vector2d(width, height)
        readonly property vector2d light: Qt.vector2d(root.ov.lamp.x / Math.max(1, width), root.ov.lamp.y / Math.max(1, height))
        readonly property vector2d shift: { root.ov.motion.rev; const s = root.ov.motion._sway, k = 1 - root.ov.motion.n; return Qt.vector2d(s[0] * 0.00006 * k, s[2] * 0.00006 * k) }
        fragmentShader: Qt.resolvedUrl("../../../components/shaders/overview-room.frag.qsb")
    }
}

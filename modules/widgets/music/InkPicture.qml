pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// InkPicture — a cover or a photo that turns into the next one in ink grains (`inked`; shaders/games-ink.vert). At rest it
// is the picture itself, sharp. Without a picture it shows the first letter of the name.
Item {
    id: pic
    property string source: ""
    property string name: ""
    property real radius: Theme.corner(6)
    property bool inked: false
    property bool busy: false
    property bool flip: false                    // which of the two faces is the picture now
    property real q: 0
    property real time: 0
    property real waited: 0
    readonly property InkPictureFace old: flip ? one : two
    readonly property InkPictureFace fresh: flip ? two : one
    readonly property string wanted: source + "\n" + name
    readonly property bool shown: visible

    onWantedChanged: Qt.callLater(turn)
    Component.onCompleted: turn()
    onShownChanged: if (!shown) busy = false
    onInkedChanged: if (!inked) busy = false
    function turn() {
        if (fresh.source === source && fresh.name === name) return
        const move = inked && visible && width > 0 && fresh.name !== ""
        if (move) flip = !flip
        fresh.source = source; fresh.name = name
        q = 0; waited = 0; time = Math.random() * 40
        busy = move
    }
    FrameAnimation {
        running: pic.busy
        onTriggered: {
            const dt = Math.min(0.05, frameTime)
            pic.time += dt
            if (pic.fresh.loading && pic.waited < 0.8) { pic.waited += dt; return }      // the next one is still being read
            pic.q = Math.min(1, pic.q + dt / (0.9 * Math.max(0.5, Math.min(1.2, Theme.motionSpeed || 1))))
            if (pic.q >= 1) pic.busy = false
        }
    }
    InkPictureFace { id: one; anchors.fill: parent; radius: pic.radius; visible: pic.busy || pic.fresh === one }
    InkPictureFace { id: two; anchors.fill: parent; radius: pic.radius; visible: pic.busy || pic.fresh === two }

    readonly property real dpr: Math.min(2, Math.max(1, Screen.devicePixelRatio))
    readonly property size texture: Qt.size(Math.max(1, Math.ceil(width * dpr)), Math.max(1, Math.ceil(height * dpr)))
    ShaderEffectSource { id: wasTex; width: 1; height: 1; visible: false; sourceItem: pic.busy ? pic.old : null; hideSource: pic.busy; textureSize: pic.texture }
    ShaderEffectSource { id: nextTex; width: 1; height: 1; visible: false; sourceItem: pic.busy ? pic.fresh : null; hideSource: pic.busy; textureSize: pic.texture }
    readonly property int part: 8000             // grains of one mesh; two meshes are a block (shaders/grain.glsl)
    readonly property real cell: Math.max(1.5, Math.sqrt(width * height / (part * 2 * InkLevel.share)))
    readonly property size grid: Qt.size(Math.max(1, Math.floor(width / cell)), Math.max(1, Math.floor(height / cell)))
    Repeater {
        model: pic.busy ? Math.ceil(pic.grid.width * pic.grid.height / pic.part) : 0
        ShaderEffect {
            required property int index
            anchors.fill: parent
            blending: true
            Accessible.ignored: true
            readonly property var was: wasTex
            readonly property var next: nextTex
            readonly property vector4d from: Qt.vector4d(0, 0, pic.width, pic.height)
            readonly property vector4d into: from
            readonly property vector2d grid: Qt.vector2d(pic.grid.width, pic.grid.height)
            readonly property real block: Math.floor(index / 2)
            readonly property real first: index % 2 * pic.part
            readonly property real q: pic.q
            readonly property real time: pic.time
            readonly property real amp: 30
            readonly property real fade: 0
            mesh: GridMesh { resolution: Qt.size(3 * pic.part - 1, 1) }
            vertexShader: Qt.resolvedUrl("../../../components/shaders/games-ink.vert.qsb")
            fragmentShader: Qt.resolvedUrl("../../../components/shaders/inkwell-dot.frag.qsb")
        }
    }
}

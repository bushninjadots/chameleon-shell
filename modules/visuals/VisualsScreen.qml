import QtQuick
import qs.services
import qs.modules.inkwell
import "Visuals.js" as V

// VisualsScreen — the whole visualiser screen as a plain Item, so VisualsWindow hosts it and tools/visuals-check.mjs mounts
// it offscreen. It opens as a circle out of the music player's cover and goes back into it. The controls and the pointer
// go away three seconds after the last touch. Frames run only while it is open.
FocusScope {
    id: root
    property bool open: false
    property string output: ""
    property var from: null                      // { x, y, r }: where it comes from; null: the middle
    property real ratio: 1                       // the screen's pixels per point
    property bool outside: false                 // a MilkDrop preset is on, drawn in a layer under this one (VisualsWindow)
    property bool blank: false                   // black, until that layer is there
    signal revealed(bool opening)                // the circle begins
    signal closeAsked()
    signal gone()                                // closed, and nothing of it is left on the screen

    property bool choosing: false                // the looks are out, at the side (VisualsLooks)
    readonly property bool canDraw: GraphicsInfo.api !== GraphicsInfo.Software
    property bool anyway: false                  // play although less motion is on
    readonly property bool still: Theme.reducedMotion && !root.anyway
    readonly property bool playing: root.canDraw && !root.still && root.grown > 0
    readonly property bool shown: root.open && root.grown > 0.5 && (awake.running || root.choosing || !root.playing || overControls.hovered)
    readonly property alias stage: stage
    readonly property alias pointer: hand.at     // { x, y, down }, or null
    readonly property bool drawing: root.playing && !root.blank && view.opacity > 0

    // ── opening and closing ──
    readonly property real cx: root.from ? root.from.x : root.width / 2
    readonly property real cy: root.from ? root.from.y : root.height / 2
    property real grown: 0                       // 0 the cover .. 1 the whole screen
    function reveal() {
        grow.stop()
        if (root.open) { root.wake(); root.forceActiveFocus() }
        grow.to = root.open ? 1 : 0
        grow.duration = Theme.animMs(root.open ? 750 : 450)
        grow.easing.type = root.open ? Easing.InOutCubic : Easing.InCubic
        grow.start()
        root.revealed(root.open)
    }
    NumberAnimation { id: grow; target: root; property: "grown"; onFinished: if (!root.open) out.start() }
    Timer { id: out; interval: root.outside ? 120 : 1; onTriggered: if (!root.open) root.gone() }      // the other layer has its own clock
    onOpenChanged: root.reveal()
    Component.onCompleted: if (root.open) root.reveal()

    // ── what the controls do ──
    function wake() { awake.restart() }
    Timer { id: awake; interval: 3200 }
    function pick(id) { VisualsState.put("look", id); turn.restart(); root.wake() }
    function move(by) { if (VisualsState.real) { Milkdrop.move(by); turn.restart(); root.wake() } else root.pick(V.step(VisualsState.look, by, InkLevel.off)) }
    function volume(by) { AudioService.unmute(); AudioService.setVolume(V.clamp(AudioService.volume + by, 0, 1)) }
    // a new look every so often, and with a new song
    readonly property bool turning: root.open && root.playing && VisualsState.auto && MprisService.playing && !root.choosing
    function onward() { if (VisualsState.real) Milkdrop.next(); else VisualsState.put("look", V.step(VisualsState.look, 1, InkLevel.off)) }
    Timer { id: turn; interval: VisualsState.every * 1000; repeat: true; running: root.turning; onTriggered: root.onward() }
    Connections {
        target: MprisService
        function onTitleChanged() { if (root.turning && MprisService.title !== "") { root.onward(); turn.restart() } }
    }

    // ── drawn ──
    Rectangle { anchors.fill: parent; color: "black"; opacity: root.grown; visible: !root.playing || root.blank }
    Item {
        id: view
        readonly property var size: V.drawn(root.width, root.height, root.ratio, InkLevel.light)
        anchors.fill: parent
        opacity: root.outside ? 0 : 1
        Behavior on opacity { enabled: root.grown >= 1; NumberAnimation { duration: Theme.animMs(700); easing.type: Easing.InOutQuad } }
        visible: root.drawing
        layer.enabled: root.drawing
        layer.smooth: true
        layer.textureSize: Qt.size(view.size.w, view.size.h)
        layer.effect: ShaderEffect {
            property var source                  // the layer
            readonly property real from: root.from ? root.from.r : 0
            property real reach: root.grown >= 1 ? -1 : from + (V.reach(root.cx, root.cy, root.width, root.height) - from) * root.grown
            property vector2d box: Qt.vector2d(width, height)
            property vector2d middle: Qt.vector2d(root.cx, root.cy)
            property color rim: Theme.prismPrimary
            fragmentShader: Qt.resolvedUrl("../../components/shaders/visuals-open.frag.qsb")
        }
        VisualsStage {
            id: stage
            anchors.fill: parent
            live: root.drawing
            anyway: root.anyway
            output: root.output
            look: VisualsState.look
            all: VisualsState.all
            calm: VisualsState.calm
            pointer: root.outside ? null : hand.at
        }
    }
    Column {
        z: 1                                     // its button lies over the pointer's area below
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 48)
        spacing: 16
        visible: root.open && !root.playing && root.grown > 0.6
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: root.canDraw ? qsTr("Less motion is on, so the visuals stand still. They move fast and flicker.") : qsTr("The visuals need a graphics card, and the shell is drawing without one.")
            color: "white"
            font.family: Theme.font
            font.pixelSize: InkwellState.textTitle
        }
        VisualsKey { anchors.horizontalCenter: parent.horizontalCenter; visible: root.canDraw; floor: true; text: qsTr("Play them anyway"); onPicked: root.anyway = true }
    }

    MouseArea {
        id: hand
        property var at: null                    // the pointer, for a look that takes it and for MilkDrop
        readonly property bool plays: root.outside || V.look(VisualsState.look).item === true
        function feel(down) { hand.at = hand.plays ? { x: hand.mouseX, y: hand.mouseY, down: down } : null }
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.shown || !root.open ? Qt.ArrowCursor : Qt.BlankCursor
        Accessible.ignored: true                 // the buttons and keys do the same
        onPositionChanged: { root.wake(); hand.feel(hand.pressedButtons & Qt.LeftButton) }
        onPressed: hand.feel(hand.pressedButtons & Qt.LeftButton)
        onReleased: hand.feel(false)
        onCanceled: hand.at = null
        onExited: hand.at = null
        onPlaysChanged: hand.at = null
        onClicked: { if (root.shown && awake.running && root.choosing) root.choosing = false; root.wake() }
        onDoubleClicked: if (!hand.plays) root.move(1)
        onWheel: w => root.volume((w.angleDelta.y || w.angleDelta.x) / 120 * 0.05)
    }
    Item {
        id: panel
        anchors.fill: parent
        opacity: root.shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(220) } }
        VisualsKey {
            id: shut
            anchors { top: parent.top; right: parent.right; margins: 16 }
            floor: true
            icon: "close"
            text: qsTr("Close")
            onPicked: root.closeAsked()
        }
        VisualsBar {
            id: controls
            host: root
            anchors { bottom: parent.bottom; bottomMargin: 24; horizontalCenter: parent.horizontalCenter }
            width: Math.min(1080, parent.width - 32)
            HoverHandler { id: overControls }
        }
        Loader {
            active: root.choosing
            anchors { top: shut.bottom; topMargin: 12; right: parent.right; rightMargin: 16 }
            width: Math.min(400, parent.width - 32)
            sourceComponent: VisualsLooks { host: root; room: controls.y - shut.y - shut.height - 24 }
        }
    }

    // ── keys ──
    Keys.onPressed: e => {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        const shift = e.modifiers & Qt.ShiftModifier
        root.wake()
        switch (e.key) {
        case Qt.Key_Escape: if (root.choosing) root.choosing = false; else root.closeAsked(); break
        case Qt.Key_Right: if (shift) MprisService.next(); else root.move(1); break
        case Qt.Key_Left: if (shift) MprisService.previous(); else root.move(-1); break
        case Qt.Key_Up: root.volume(0.05); break
        case Qt.Key_Down: root.volume(-0.05); break
        case Qt.Key_Space: MprisService.togglePlay(); break
        case Qt.Key_L: root.choosing = !root.choosing; break
        case Qt.Key_F: if (VisualsState.real) Milkdrop.like(Milkdrop.current); break
        case Qt.Key_A: VisualsState.put("auto", !VisualsState.auto); break
        case Qt.Key_C: VisualsState.put("calm", !VisualsState.calm); break
        default: return
        }
        e.accepted = true
    }
}

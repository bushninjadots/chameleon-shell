import QtQuick
import QtQuick.Layouts
import qs.services

// CyberMod — one module slot of the Neon Noir rail (sandbox .cb-mod): content row, a skewed hairline divider before it,
// targeting brackets on hover / keyboard focus, a one-shot glitch and the boot flicker. Interactive slots are buttons:
// Tab focus, Return / Space activate, wheel forwards whole steps.
Item {
    id: mod
    property bool interactive: false
    property bool divider: true
    property string label: ""
    property int bootIndex: 0
    property bool motion: true                 // host: visible && active && !Theme.reducedMotion
    property bool hot: false                   // brackets stay lit (e.g. the open deck)
    property int cursor: Qt.PointingHandCursor
    default property alias content: row.data
    property alias spacing: row.spacing
    readonly property bool hovered: hover.hovered
    signal activated()
    signal stepped(int steps)

    implicitWidth: row.implicitWidth + 18
    implicitHeight: 26
    activeFocusOnTab: interactive
    Accessible.role: interactive ? Accessible.Button : Accessible.StaticText
    Accessible.name: label
    Accessible.focusable: interactive
    Accessible.onPressAction: if (mod.interactive) mod.activated()
    Keys.onPressed: event => {
        if (!mod.interactive) return
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { mod.activated(); event.accepted = true }
    }

    function glitch() { if (mod.motion) glitchAnim.restart() }
    function boot() {
        if (!mod.motion) { mod.opacity = 1; return }
        mod.opacity = 0
        bootAnim.restart()
    }

    HoverHandler { id: hover; cursorShape: mod.interactive ? mod.cursor : Qt.ArrowCursor }
    MouseArea {
        anchors.fill: parent
        enabled: mod.interactive
        acceptedButtons: Qt.LeftButton
        onClicked: { mod.forceActiveFocus(); mod.activated() }
        onWheel: wheel => {
            const d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (d !== 0) mod.stepped(d > 0 ? -1 : 1)
        }
    }

    Rectangle {   // skewed divider (sandbox .cb-mod + .cb-mod::before)
        visible: mod.divider
        x: -3; y: 6; width: 1; height: mod.height - 12
        rotation: 20
        antialiasing: true
        color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.3)
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 7
        transform: Translate { id: jit }
    }

    Item {   // targeting brackets (top-left + bottom-right), scale in from 1.15
        id: brackets
        x: -1; y: -2; width: mod.width + 2; height: mod.height + 4
        readonly property bool on: mod.hovered || mod.activeFocus || mod.hot
        opacity: on ? 1 : 0
        scale: on ? 1 : 1.15
        Behavior on opacity { NumberAnimation { duration: Theme.animMs(120) } }
        Behavior on scale { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
        Rectangle { width: 6; height: 1.5; color: Theme.signal }
        Rectangle { width: 1.5; height: 6; color: Theme.signal }
        Rectangle { x: parent.width - 6; y: parent.height - 1.5; width: 6; height: 1.5; color: Theme.signal }
        Rectangle { x: parent.width - 1.5; y: parent.height - 6; width: 1.5; height: 6; color: Theme.signal }
    }

    SequentialAnimation {   // sandbox @keyframes glitch: .38s steps
        id: glitchAnim
        PropertyAction { target: jit; property: "x"; value: -2 }
        PropertyAction { target: row; property: "opacity"; value: 0.55 }
        PauseAnimation { duration: Theme.animMs(95) }
        PropertyAction { target: jit; property: "x"; value: 2 }
        PropertyAction { target: row; property: "opacity"; value: 1 }
        PauseAnimation { duration: Theme.animMs(95) }
        PropertyAction { target: jit; property: "x"; value: -1 }
        PropertyAction { target: row; property: "opacity"; value: 0.7 }
        PauseAnimation { duration: Theme.animMs(95) }
        PropertyAction { target: jit; property: "x"; value: 0 }
        PropertyAction { target: row; property: "opacity"; value: 1 }
    }
    SequentialAnimation {   // boot flicker: 400 ms + 70 ms per slot, then 0 → 1 → .2 → 1 → .5 → 1 in steps
        id: bootAnim
        PauseAnimation { duration: Theme.animMs(400 + mod.bootIndex * 70) }
        PropertyAction { target: mod; property: "opacity"; value: 1 }
        PauseAnimation { duration: Theme.animMs(75) }
        PropertyAction { target: mod; property: "opacity"; value: 0.2 }
        PauseAnimation { duration: Theme.animMs(125) }
        PropertyAction { target: mod; property: "opacity"; value: 1 }
        PauseAnimation { duration: Theme.animMs(75) }
        PropertyAction { target: mod; property: "opacity"; value: 0.5 }
        PauseAnimation { duration: Theme.animMs(75) }
        PropertyAction { target: mod; property: "opacity"; value: 1 }
    }
    onMotionChanged: if (!motion) { glitchAnim.complete(); bootAnim.stop(); jit.x = 0; row.opacity = 1; mod.opacity = 1 }
}

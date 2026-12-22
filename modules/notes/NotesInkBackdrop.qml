pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// NotesInkBackdrop — smoked-glass + SilkField atmospheric backing for NotesSideFrame and NotesStage.
// Runs FrameAnimation only while visibly shown and !Theme.reducedMotion (zero idle frames when closed).
Item {
    id: root
    property bool active: false
    property bool useExternalPointer: false
    property vector2d extMousePos: Qt.vector2d(-999, -999)
    property real extMouseStrength: 0
    property real _internalStrength: 0
    onUseExternalPointerChanged: _internalStrength = 0
    readonly property bool livelyMode: ((ShellState.layout || {}).pointerInk || "subtle") === "lively"
    property real cornerRadius: Theme.corner(10)
    property real baseAlpha: 0.94
    property real silkOpacity: 0.30
    readonly property alias time: silk.time
    readonly property alias wallTex: wallTex
    property real pulseVal: 0
    Accessible.ignored: true

    function kick(dir) {
        if (!silk.visible) return
        silk.kick(dir || 1)
        pulseAnim.restart()
    }

    SequentialAnimation {
        id: pulseAnim
        NumberAnimation { target: root; property: "pulseVal"; from: 0; to: 0.85; duration: Theme.animMs(130); easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "pulseVal"; to: 0; duration: Theme.animMs(480); easing.type: Easing.OutQuad }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, root.baseAlpha) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, Math.min(0.98, root.baseAlpha + 0.02)) }
        }
    }

    WallpaperTex {
        id: wallTex
        wallpaperPath: silk.visible ? WallpaperService.current : ""
    }

    HoverHandler {
        id: hover
        enabled: silk.visible && !root.useExternalPointer
        blocking: false
    }

    SilkField {
        id: silk
        anchors.fill: parent
        visible: root.active && root.visible && !!Window.window && Window.window.visible && !Theme.reducedMotion
            && ((ShellState.layout || {}).inkBackdrop || "ribbons") !== "off"
        opacity: root.silkOpacity
        chroma: 0.85
        pulse: root.pulseVal
        avoidHue: -1
        mousePos: root.useExternalPointer ? root.extMousePos : Qt.vector2d(hover.point.position.x, hover.point.position.y)
        mouseStrength: Math.min(1, (root.useExternalPointer ? root.extMouseStrength : root._internalStrength) * (root.livelyMode ? 1.25 : 1.0))
    }

    FrameAnimation {
        running: silk.visible
        onTriggered: {
            silk.time += frameTime
            if (root.useExternalPointer) return
            const k = Math.min(3, frameTime * 60)
            root._internalStrength += ((hover.hovered ? 1 : 0) - root._internalStrength) * (1 - Math.pow(0.9, k))
        }
    }

    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: root.cornerRadius; rightMargin: root.cornerRadius }
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}

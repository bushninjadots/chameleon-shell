import QtQuick
import qs.services

Item {
    id: seek
    required property real position
    required property real duration
    required property string trackKey
    property bool seekable: false
    property real preview: 0
    property string pressedTrack: ""
    readonly property bool scrubbing: hit.pressed && pressedTrack === trackKey
    readonly property bool dragging: scrubbing
    readonly property real displayPosition: Math.max(0, Math.min(duration, scrubbing ? preview : position))
    readonly property real fraction: duration > 0 ? displayPosition / duration : 0
    signal seekRequested(real seconds)

    implicitHeight: 20
    activeFocusOnTab: seekable
    Accessible.role: Accessible.Slider
    Accessible.name: qsTr("Seek")
    Accessible.description: qsTr("%1 of %2").arg(formatTime(displayPosition)).arg(formatTime(duration))
    Accessible.onIncreaseAction: nudge(5)
    Accessible.onDecreaseAction: nudge(-5)

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(seconds))
        const minutes = Math.floor(total / 60)
        const remainder = String(total % 60).padStart(2, "0")
        return minutes < 60 ? minutes + ":" + remainder
            : Math.floor(minutes / 60) + ":" + String(minutes % 60).padStart(2, "0") + ":" + remainder
    }

    function atX(x) {
        return Math.max(0, Math.min(1, (x - rail.x) / Math.max(1, rail.width))) * duration
    }

    function nudge(seconds) {
        if (seekable) seekRequested(Math.max(0, Math.min(duration, position + seconds)))
    }

    Keys.onPressed: event => {
        if (!seek.seekable) return
        const step = event.modifiers & Qt.ShiftModifier ? 15 : 5
        switch (event.key) {
        case Qt.Key_Left: seek.nudge(-step); break
        case Qt.Key_Right: seek.nudge(step); break
        case Qt.Key_Home: seek.seekRequested(0); break
        case Qt.Key_End: seek.seekRequested(seek.duration); break
        default: return
        }
        event.accepted = true
    }

    Rectangle {
        id: rail
        x: 5
        width: parent.width - 10
        height: 4
        anchors.verticalCenter: parent.verticalCenter
        radius: Theme.radiusXs
        color: Theme.elevated
        Rectangle {
            width: parent.width * seek.fraction
            height: parent.height
            radius: parent.radius
            color: seek.seekable ? Theme.signal : Theme.textSecondary
        }
    }

    Rectangle {
        visible: seek.seekable
        x: Math.round(rail.x + rail.width * seek.fraction - width / 2)
        anchors.verticalCenter: parent.verticalCenter
        width: 10
        height: 10
        radius: 5
        color: Theme.text
    }

    Rectangle {
        anchors.fill: parent
        visible: seek.activeFocus
        radius: Theme.radiusSm
        color: "transparent"
        border.width: 1
        border.color: Theme.signal
    }

    MouseArea {
        id: hit
        anchors.fill: parent
        enabled: seek.seekable
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: event => {
            seek.forceActiveFocus(Qt.MouseFocusReason)
            seek.pressedTrack = seek.trackKey
            seek.preview = seek.atX(event.x)
        }
        onPositionChanged: event => { if (seek.scrubbing) seek.preview = seek.atX(event.x) }
        onReleased: event => {
            if (seek.pressedTrack === seek.trackKey) seek.seekRequested(seek.atX(event.x))
            seek.pressedTrack = ""
        }
        onCanceled: seek.pressedTrack = ""
    }
}

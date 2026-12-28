import QtQuick
import qs.services
import "FrameMusicMath.js" as FM

// MusicBands — twelve levels of what is playing, and `amount`: 1 while something plays, easing to 0 in silence. Takes the moving screen frame's own bands when it runs,
// so everything that listens moves together; otherwise it holds the spectrum itself, only while something plays.
QtObject {
    id: root
    property bool wanted: false
    property bool anyway: false            // also with less motion on: the visualiser screen, when you say so there
    property string output: ""
    readonly property bool on: wanted && (anyway || !Theme.reducedMotion)
    readonly property var swell: Ui.frameSwells[output] || null
    readonly property bool own: on && !(swell && swell.active)
    readonly property bool listening: own && (AudioService.playbackStreamRunning || MprisService.playing)
    readonly property var bands: !on ? null : own ? FM.bands(AudioService.spectrum) : swell.bands
    property real amount: on && (own ? listening : swell?.playing === true) ? 1 : 0
    Behavior on amount { NumberAnimation { duration: Theme.animMs(400); easing.type: Easing.OutCubic } }

    property bool _watching: false
    property bool _counted: false
    function _sync() {
        if (own !== _watching) { _watching = own; AudioService.playbackStateUsers += own ? 1 : -1 }
        if (listening !== _counted) { _counted = listening; AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (listening ? 1 : -1)) }
    }
    onOwnChanged: _sync()
    onListeningChanged: _sync()
    Component.onCompleted: _sync()
    Component.onDestruction: {
        if (_watching) AudioService.playbackStateUsers--
        if (_counted) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1)
    }
}

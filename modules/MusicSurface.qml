pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.services
import qs.components
import qs.modules.music

// MusicSurface — Inkform Music as an ordinary app window (IPC `music` / Super+M toggle Ui.musicOpen): Hyprland
// tiles or floats it, it can be moved, resized and closed like any app. Visuals live in modules/music/ (MusicStage is
// a plain Item); this file holds the window and the service demand while it is shown.
Scope {
    id: root

    // services only work while the window is open
    UsersDemand { service: MprisService; active: Ui.musicOpen }
    UsersDemand { service: LyricsService; active: Ui.musicOpen }
    UsersDemand { service: MpdService; active: Ui.musicOpen }
    // built only while open, so a closed player costs nothing and reopening gives a fresh window
    LazyLoader {
        active: Ui.musicOpen
        FloatingWindow {
            id: win
            title: qsTr("Inkform Music")
            implicitWidth: 1440
            implicitHeight: 900
            minimumSize: Qt.size(960, 640)
            color: stage.ground
            visible: true
            // closed by the compositor (Super+Q, the close button): keep the toggle in step
            onClosed: Ui.musicOpen = false
            onVisibleChanged: if (!visible) Ui.musicOpen = false

            // the music's levels, only while the picture moves with them
            readonly property bool listening: stage.listening
            property bool _held: false
            onListeningChanged: _hold(listening)
            function _hold(on) {
                if (on === _held) return
                _held = on
                AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (on ? 1 : -1))
            }
            Component.onCompleted: _hold(listening)
            Component.onDestruction: _hold(false)

            MusicStage {
                id: stage
                anchors.fill: parent
                live: win.visible && !win.minimized
                ratio: win.devicePixelRatio
                onFullscreenAsked: win.fullscreen = !win.fullscreen
                onEscaped: win.fullscreen = false
                Component.onCompleted: forceActiveFocus()
            }
        }
    }
}

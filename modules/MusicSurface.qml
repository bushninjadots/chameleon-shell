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
    property bool _specHeld: false
    readonly property bool _wantSpec: Ui.musicOpen && MprisService.playing
    on_WantSpecChanged: _syncSpec()
    function _syncSpec() {
        if (_wantSpec === _specHeld) return
        _specHeld = _wantSpec
        AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers + (_wantSpec ? 1 : -1))
    }
    Component.onCompleted: _syncSpec()
    Component.onDestruction: { if (_specHeld) AudioService.spectrumUsers = Math.max(0, AudioService.spectrumUsers - 1) }

    // built only while open, so a closed player costs nothing and reopening gives a fresh window
    LazyLoader {
        active: Ui.musicOpen
        FloatingWindow {
            id: win
            title: qsTr("Inkform Music")
            implicitWidth: 1440
            implicitHeight: 900
            minimumSize: Qt.size(960, 640)
            color: Theme.base
            visible: true
            // closed by the compositor (Super+Q, the close button): keep the toggle in step
            onClosed: Ui.musicOpen = false
            onVisibleChanged: if (!visible) Ui.musicOpen = false

            MusicStage {
                id: stage
                anchors.fill: parent
                live: win.visible && !win.minimized
                Component.onCompleted: forceActiveFocus()
            }
        }
    }
}

import QtQuick
import QtQuick.Effects
import qs.services

// MusicSlot — one of the player's five pages (words, queue, playlists, album, artist): it fades and slides in when its tab
// is picked, and ends in a fade. `seen`: it was opened once, so what is in it stays.
Item {
    id: slot
    required property var host
    property int index: 0
    readonly property bool on: slot.host.tab === index
    property bool seen: on
    onOnChanged: if (on) seen = true
    anchors.fill: parent
    visible: opacity > 0.01
    opacity: on ? 1 : 0
    Accessible.role: Accessible.Pane
    transform: Translate {
        x: slot.on ? 0 : (slot.index < slot.host.tab ? -14 : 14)
        Behavior on x { NumberAnimation { duration: Theme.animMs(400); easing.type: Easing.OutCubic } }
    }
    Behavior on opacity { NumberAnimation { duration: Theme.animMs(300); easing.type: Easing.OutCubic } }
    layer.enabled: index > 0 && visible && !host.plain      // the words have their own fade
    layer.effect: MultiEffect { maskEnabled: true; maskSource: mask; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
    FadeMask { id: mask; anchors.fill: parent; fadeBottom: 0.12 }
}

import QtQuick
import qs.services

// NewsHold — the pointer is on the news pop-up: an opened story does not close under it.
QtObject {
    property bool want: false
    property bool _held: false
    function sync() { if (want !== _held) { _held = want; NewsVoice.held += want ? 1 : -1 } }
    onWantChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: if (_held) NewsVoice.held--
}

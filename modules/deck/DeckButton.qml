import QtQuick
import qs.services
import qs.components

// DeckButton — the deck's button: 28px, one filled (primary) button at most in a row.
Rectangle {
    id: chip
    property alias text: caption.text
    property string label: text
    property bool primary: false
    property bool on: false        // the chosen one of a few
    property real maxWidth: 400
    signal activated()
    signal escaped()               // Esc while it has the keyboard
    width: Math.min(maxWidth, caption.implicitWidth + 18)
    height: 28
    radius: Theme.corner(5)
    color: primary ? Theme.signal : on ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16) : action.containsMouse ? Theme.elevated : Theme.surface
    border.width: 1
    border.color: primary || on || action.activeFocus ? Theme.signal : Theme.outline
    ChamLabel {
        id: caption
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 12)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        font.pixelSize: Theme.sizeRead; font.letterSpacing: 0.4
        color: chip.primary ? Theme.base : Theme.text
    }
    PanelAction {
        id: action
        anchors.fill: parent
        label: chip.label
        hoverEnabled: true
        onActivated: chip.activated()
        Keys.onEscapePressed: chip.escaped()
    }
}

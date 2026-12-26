import QtQuick
import qs.services
import "../content"

// LyricsNudgeButton — one word of LyricsNudge.
Item {
    id: button
    required property var host
    property string text: ""
    property string label: ""
    property bool lit: false
    readonly property bool held: action.activeFocus
    signal invoked()
    width: word.implicitWidth + 12; height: 24
    LyricsLabel {
        id: word
        host: button.host
        anchors.centerIn: parent
        text: button.text
        color: action.containsMouse || button.lit ? button.host.widgetInk.signal : button.host.widgetInk.textSecondary
        font.weight: Font.Bold
    }
    WidgetAction {
        id: action
        anchors.fill: parent
        focusInk: button.host.widgetInk.signal
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.name: button.label
        onInvoked: button.invoked()
    }
}

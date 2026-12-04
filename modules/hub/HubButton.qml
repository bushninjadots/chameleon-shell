pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.components

// HubButton — the hub's borderless button (sandbox .control-hub button): optional glyph + label, secondary ink that
// lifts to primary on hover / focus, `lit` paints the glyph nominal (an ON state such as "playing"). Enter / Space
// activate through PanelAction, which also draws the focus ring.
Item {
    id: btn
    property string icon: ""
    property string text: ""
    property string label: text
    property bool lit: false
    property bool mono: false
    property int iconSize: 16
    property int pixelSize: Theme.sizeLg
    readonly property bool hot: hit.containsMouse || hit.activeFocus
    readonly property color ink: !btn.enabled ? Theme.muted : btn.hot ? Theme.text : Theme.textSecondary
    signal clicked()

    implicitWidth: row.implicitWidth + 8
    implicitHeight: Math.max(30, row.implicitHeight)
    opacity: enabled ? 1 : 0.43

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 7
        HubIcon {
            visible: btn.icon !== ""
            name: btn.icon
            width: btn.iconSize; height: btn.iconSize
            color: btn.lit && btn.enabled ? Theme.nominal : btn.ink
            anchors.verticalCenter: parent.verticalCenter
        }
        HubText {
            visible: btn.text !== ""
            text: btn.text
            color: btn.ink
            font.pixelSize: btn.pixelSize
            font.family: btn.mono ? Theme.fontMono : Theme.font
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    PanelAction {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        enabled: btn.enabled
        label: btn.label
        cursorShape: Qt.PointingHandCursor
        onActivated: btn.clicked()
    }
}

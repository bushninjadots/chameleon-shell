import QtQuick
import qs.services

// HubLevel — one slider row of the quick settings (sandbox .hub-sliders label): glyph, label, track, % readout.
// `floor` keeps the sandbox's brightness minimum (20 %) so a slip never blacks the panel out.
Item {
    id: lvl
    property string icon: ""
    property string title: ""
    property real value: 0
    property real floor: 0
    signal moved(real value)

    implicitHeight: 26
    opacity: enabled ? 1 : 0.43

    HubIcon {
        anchors.verticalCenter: parent.verticalCenter
        width: 17; height: 17
        name: lvl.icon
        color: Theme.text
    }
    HubText {
        id: name
        x: 27
        anchors.verticalCenter: parent.verticalCenter
        width: 80
        text: lvl.title
        font.pixelSize: Theme.sizeLg
    }
    HubSlider {
        x: name.x + name.width + 8
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(44, lvl.width - x - readout.width - 8)
        enabled: lvl.enabled
        label: lvl.title
        value: lvl.value
        valueText: readout.text
        onMoved: v => lvl.moved(Math.max(lvl.floor, v))
    }
    HubText {
        id: readout
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        horizontalAlignment: Text.AlignRight
        text: Math.round(lvl.value * 100) + "%"
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeMd
    }
}

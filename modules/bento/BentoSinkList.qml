pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.mixer

// BentoSinkList — output devices; picking one makes it the default sink (moved from MixerDrawer).
ColumnLayout {
    id: sinks
    property bool input: false
    readonly property var devices: input ? AudioService.sources : AudioService.sinks
    readonly property var defaultNode: input ? AudioService.source : AudioService.sink
    spacing: 4
    MixerSectionHeader { title: sinks.input ? qsTr("Inputs") : qsTr("Outputs"); meta: String(sinks.devices.length) }
    BentoLabel {
        visible: sinks.devices.length === 0
        text: sinks.input ? qsTr("No microphones") : qsTr("No output devices")
        color: Theme.muted
        font.pixelSize: Theme.sizeRead
    }
    Repeater {
        model: sinks.devices
        Rectangle {
            id: sinkRow
            required property var modelData
            readonly property bool isDefault: sinks.defaultNode?.id === modelData?.id
            Layout.fillWidth: true
            implicitHeight: 28
            radius: Theme.corner(6)
            clip: true
            color: isDefault ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12) : (sinkMouse.containsMouse ? Theme.elevated : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72))
            border.width: 1
            border.color: isDefault ? Theme.nominal : Theme.outline
            InkPointerReaction { z: 0; radius: Theme.corner(6); selected: sinkRow.isDefault; accent: Theme.nominal; showRail: sinkRow.isDefault }
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 8
                spacing: 6
                BentoLabel {
                    Layout.fillWidth: true
                    text: AudioService.sinkLabel(sinkRow.modelData)
                    color: sinkRow.isDefault ? Theme.nominal : Theme.text
                    font.weight: sinkRow.isDefault ? Font.Bold : Font.Medium
                }
                BentoLabel { text: sinkRow.isDefault ? "Default" : "Use"; color: sinkRow.isDefault ? Theme.nominal : sinkMouse.containsMouse ? Theme.signal : Theme.text; font.pixelSize: Theme.sizeRead }
            }
            PanelAction {
                id: sinkMouse
                label: (sinks.input ? qsTr("Use %1 as microphone") : qsTr("Use %1 for output")).arg(AudioService.sinkLabel(sinkRow.modelData))
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onActivated: {
                    if (sinks.input) AudioService.setDefaultSource(sinkRow.modelData)
                    else AudioService.setDefaultSink(sinkRow.modelData)
                }
            }
        }
    }
}

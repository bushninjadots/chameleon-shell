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
    spacing: Theme.spaceXs
    MixerSectionHeader { title: sinks.input ? qsTr("INPUTS") : qsTr("OUTPUTS"); meta: String(sinks.devices.length) }
    BentoLabel {
        visible: sinks.devices.length === 0
        text: sinks.input ? qsTr("NO MICROPHONES") : qsTr("NO OUTPUT DEVICES")
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
    }
    Repeater {
        model: sinks.devices
        Rectangle {
            id: sinkRow
            required property var modelData
            readonly property bool isDefault: sinks.defaultNode?.id === modelData?.id
            Layout.fillWidth: true
            implicitHeight: 24
            color: isDefault ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08) : (sinkMouse.containsMouse ? Theme.surface : "transparent")
            border.width: 1
            border.color: isDefault ? Theme.nominal : Theme.hairline
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Theme.spaceSm; anchors.rightMargin: Theme.spaceSm
                spacing: Theme.spaceSm
                BentoLabel {
                    Layout.fillWidth: true
                    text: AudioService.sinkLabel(sinkRow.modelData)
                    color: sinkRow.isDefault ? Theme.nominalInk : Theme.text
                    font.weight: sinkRow.isDefault ? Font.Bold : Font.Medium
                }
                BentoLabel { text: sinkRow.isDefault ? "DEFAULT" : "USE"; color: sinkRow.isDefault ? Theme.nominalInk : sinkMouse.containsMouse ? Theme.signalInk : Theme.text; font.pixelSize: Theme.sizeXs }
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

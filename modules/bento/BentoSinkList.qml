pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.mixer

// BentoSinkList — output devices; picking one makes it the default sink (moved from MixerDrawer).
ColumnLayout {
    id: sinks
    spacing: 4
    MixerSectionHeader { title: "OUTPUTS"; meta: AudioService.sinks.length + " SINKS" }
    BentoLabel {
        visible: AudioService.sinks.length === 0
        text: "NO OUTPUT DEVICES"
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
    }
    Repeater {
        model: AudioService.sinks
        Rectangle {
            id: sinkRow
            required property var modelData
            readonly property bool isDefault: !!AudioService.sink && !!modelData && AudioService.sink.id === modelData.id
            Layout.fillWidth: true
            implicitHeight: 24
            color: isDefault ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.08) : (sinkMouse.containsMouse ? Theme.surface : "transparent")
            border.width: 1
            border.color: isDefault ? Theme.nominal : Theme.hairline
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 6; anchors.rightMargin: 6
                spacing: 6
                BentoLabel {
                    Layout.fillWidth: true
                    text: AudioService.sinkLabel(sinkRow.modelData)
                    color: sinkRow.isDefault ? Theme.nominal : Theme.text
                    font.weight: sinkRow.isDefault ? Font.Bold : Font.Medium
                }
                BentoLabel { text: sinkRow.isDefault ? "DEFAULT" : "USE"; color: sinkRow.isDefault ? Theme.nominal : Theme.textSecondary; font.pixelSize: Theme.sizeXs }
            }
            PanelAction {
                id: sinkMouse
                label: qsTr("Use %1 for output").arg(AudioService.sinkLabel(sinkRow.modelData))
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onActivated: AudioService.setDefaultSink(sinkRow.modelData)
            }
        }
    }
}

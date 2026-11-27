import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AudioSpecWidget — compact HUD.03 // SPECTRUM_ANALYZER (216px inner width → ~232x128 card).
// Uses AudioService.spectrumUsers refcount strictly while active === true.
Item {
    id: root

    property bool active: true
    property string accentName: ""
    property color accentColor: Theme.signal
    readonly property bool isAlert: !AudioService.sink

    width: 216
    height: col.implicitHeight

    property bool _specHeld: false
    function _syncSpec() {
        if (active && !_specHeld) { AudioService.spectrumUsers++; _specHeld = true }
        else if (!active && _specHeld) { AudioService.spectrumUsers--; _specHeld = false }
    }
    onActiveChanged: _syncSpec()
    Component.onCompleted: _syncSpec()
    Component.onDestruction: if (_specHeld) { AudioService.spectrumUsers--; _specHeld = false }

    component Mono: Text {
        color: Theme.text
        font.family: Theme.font
        font.features: Theme.fontFeatures
        font.pixelSize: Theme.sizeSm
        font.weight: Font.Bold
        font.letterSpacing: 0.4
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 4

        // 16-bin live spectrum bay
        Item {
            Layout.fillWidth: true
            implicitHeight: 48

            Rectangle {
                anchors.fill: parent
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
            }

            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    x: 1; width: parent.width - 2; height: 1
                    y: Math.round(parent.height * (index + 1) / 4)
                    color: Theme.hairline
                    opacity: 0.3
                }
            }

            Row {
                id: barsRow
                anchors.fill: parent
                anchors.margins: 4
                spacing: 2

                Repeater {
                    model: 16
                    Item {
                        required property int index
                        readonly property real v: (AudioService.spectrum && AudioService.spectrum[index]) || 0
                        width: Math.max(1, Math.floor((barsRow.width - 15 * barsRow.spacing) / 16))
                        height: barsRow.height

                        Rectangle {
                            width: parent.width
                            height: Math.max(2, Math.round(parent.v * parent.height))
                            y: parent.height - height
                            color: parent.v > 0.72 ? root.accentColor
                                 : (parent.v > 0.05 ? (root.accentName ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.65) : Theme.nominal) : Theme.elevated)

                            Behavior on height { NumberAnimation { duration: 60 } }
                        }
                    }
                }
            }
        }

        // Volume meter row
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Mono { text: "AUD"; color: Theme.muted; font.pixelSize: Theme.sizeXs; Layout.preferredWidth: 24 }

            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 9
                padding: 2
                gap: 1
                segments: 16
                variant: "nominal"
                activeColor: root.accentName ? root.accentColor : Theme.nominal
                value: AudioService.muted ? 0 : AudioService.volume
                opacity: AudioService.muted ? 0.45 : 1.0
            }

            Mono {
                text: AudioService.muted ? "MUT" : (String(Math.round(AudioService.volume * 100)).padStart(3, " ") + "%")
                color: AudioService.muted ? Theme.muted : Theme.text
                Layout.preferredWidth: 28
                horizontalAlignment: Text.AlignRight
            }
        }

        // Active PipeWire sink
        Mono {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: AudioService.sink ? AudioService.sinkLabel(AudioService.sink).toUpperCase() : "[!] NO PIPEWIRE SINK"
            color: AudioService.sink ? Theme.muted : Theme.warning
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Medium
        }
    }
}

import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// AudioSpecWidget — HUD.03 // SPECTRUM_ANALYZER: 16-bin live cava spectrum + master volume meter.
// Uses AudioService.spectrumUsers refcount strictly while active === true so it never conflicts with TacticalIsland.
Item {
    id: root

    property bool active: true
    readonly property bool isAlert: !AudioService.sink

    width: 276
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
        font.letterSpacing: 0.6
    }

    ColumnLayout {
        id: col
        width: root.width
        spacing: 8

        // 16-bin live spectrum bay
        Item {
            Layout.fillWidth: true
            implicitHeight: 68

            Rectangle {
                anchors.fill: parent
                color: Theme.base
                border.width: 1
                border.color: Theme.hairline
            }

            // Subtle 25 / 50 / 75% reference lines
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    x: 1; width: parent.width - 2; height: 1
                    y: Math.round(parent.height * (index + 1) / 4)
                    color: Theme.hairline
                    opacity: 0.35
                }
            }

            Row {
                id: barsRow
                anchors.fill: parent
                anchors.margins: 6
                spacing: 3

                Repeater {
                    model: 16
                    Item {
                        required property int index
                        readonly property real v: (AudioService.spectrum && AudioService.spectrum[index]) || 0
                        width: (barsRow.width - 15 * barsRow.spacing) / 16
                        height: barsRow.height

                        Rectangle {
                            width: parent.width
                            height: Math.max(2, parent.v * parent.height)
                            y: parent.height - height
                            color: parent.v > 0.72 ? Theme.signal
                                 : (parent.v > 0.05 ? Theme.nominal : Theme.elevated)

                            Behavior on height { NumberAnimation { duration: 60 } }
                        }
                    }
                }
            }
        }

        // Volume meter row
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Mono { text: "AUD"; color: Theme.muted; Layout.preferredWidth: 30 }

            SegmentedMeter {
                Layout.fillWidth: true
                implicitHeight: 14
                padding: 3
                segments: 16
                variant: "nominal"
                value: AudioService.muted ? 0 : AudioService.volume
                opacity: AudioService.muted ? 0.45 : 1.0
            }

            Mono {
                text: AudioService.muted ? "MUTE" : (String(Math.round(AudioService.volume * 100)).padStart(3, " ") + "%")
                color: AudioService.muted ? Theme.muted : Theme.text
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
            }
        }

        // Active PipeWire sink label
        Mono {
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: AudioService.sink ? ("SINK // " + AudioService.sinkLabel(AudioService.sink).toUpperCase()) : "[!] NO PIPEWIRE SINK"
            color: AudioService.sink ? Theme.muted : Theme.warning
            font.pixelSize: Theme.sizeXs
            font.weight: Font.Medium
        }
    }
}

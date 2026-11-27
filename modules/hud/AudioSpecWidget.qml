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

            // the shared visualiser (components/SpectrumVis), same style as the bar and the drawer;
            // this widget already holds the stream (spectrumUsers), so the canvas doesn't take another
            SpectrumVis {
                id: barsRow
                anchors.fill: parent
                anchors.margins: 4
                wanted: false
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

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// CanvasHudSlider — one HUD level slider (volume / brightness): label + percent, a neutral level bar, drag or click to set,
// Left/Right (via the host's controlKey) to step, Enter/Space for the optional toggle (mute). host is the CanvasOverview root.
Column {
    id: slider

    required property var host
    property string label: ""
    property string a11yName: ""
    property real level: 0
    property real minLevel: 0
    property bool dimmed: false
    property bool rightToggles: false
    signal setLevel(real v)
    signal toggled()

    function step(d) { setLevel(Math.max(minLevel, Math.min(1, level + d * 0.05))) }

    spacing: 6
    RowLayout {
        width: parent.width
        Text { text: slider.label; font.family: Theme.fontMono; font.pixelSize: Theme.sizeRead; font.letterSpacing: 1.4; color: Theme.textSecondary }
        Item { Layout.fillWidth: true }
        Text { text: Math.round(slider.level * 100) + "%"; font.family: Theme.fontMono; font.pixelSize: Theme.sizeMd; font.weight: Font.Bold; color: Theme.text }
    }
    Item {
        width: parent.width; height: 18
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; color: Theme.elevated }
        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Math.round(parent.width * slider.level); height: 4; color: slider.dimmed ? Theme.muted : Theme.textSecondary }
        MouseArea {
            id: ma
            anchors.fill: parent
            acceptedButtons: slider.rightToggles ? (Qt.LeftButton | Qt.RightButton) : Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            activeFocusOnTab: true
            function setFromX(mx) { slider.setLevel(Math.max(slider.minLevel, Math.min(1, mx / width))) }
            onPressed: m => m.button === Qt.RightButton ? slider.toggled() : setFromX(m.x)
            onPositionChanged: m => { if (pressed && (m.buttons & Qt.LeftButton)) setFromX(m.x) }
            Keys.onPressed: e => {
                if (slider.host.controlKey(ma, e, slider.rightToggles ? () => slider.toggled() : null, d => slider.step(d))) e.accepted = true
            }
            Accessible.role: Accessible.Slider
            Accessible.name: qsTr("%1 %2%").arg(slider.a11yName).arg(Math.round(slider.level * 100))
            Accessible.onIncreaseAction: slider.step(1)
            Accessible.onDecreaseAction: slider.step(-1)
            CanvasFocusRing {}
        }
    }
}

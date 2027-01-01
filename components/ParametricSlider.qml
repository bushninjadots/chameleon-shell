pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import qs.services
import "../services/settings/Touched.js" as Touched
import "./PlainWords.js" as Plain

// ParametricSlider — Figma "Control/Tactical_Slider": label + vermilion value badge, segmented track,
// filled part vermilion (solid blocks, or diagonal stripes with `striped`), white pill thumb.
// Drag, click or scroll. Emits moved(value) continuously; the caller writes it wherever it belongs.
Item {
    id: root
    property string label: ""
    property int textSize: settingsRow ? Theme.sizeRead : Theme.sizeRead           // label, value and reset
    property real value: 0
    property real from: 0
    property real to: 1
    property real step: 0.01
    property string unit: "%"                     // shown in the badge
    property real displayScale: 100               // value*scale shown (percent); 1 for px/deg
    property bool striped: false
    property int segments: 40
    property bool rainbow: false                  // hue track (concept 03)
    property bool showHeader: label.length > 0
    property bool wheelRequiresControl: false
    property bool settingsRow: false
    property bool resettable: false
    property string settingFile: ""
    property string settingPath: ""
    property string valueText: ""                 // replaces the badge's number ("AUTO", "∩45°")
    property bool customized: false               // shows ↺ for a value kept outside ShellState's settings paths
    property bool trackTouched: true              // false: moved() writes a whole list (desktop widgets), no ↺ path
    readonly property bool dragging: sliderPointer.pressed
    readonly property bool showReset: resettable && (customized || settingPath.length > 0 && !ShellState.isDefault(settingFile, settingPath))
    readonly property bool inlineHeader: settingsRow && showHeader && width >= 340   // narrower (two in a row): label and value above a full-width track
    signal moved(real value)
    signal resetRequested()

    function emitMoved(v) {
        if (!root.trackTouched) { root.moved(v); return }
        Touched.begin(root)
        root.moved(v)
        Touched.end()
        if (Touched.last) { root.settingFile = Touched.last.file; root.settingPath = Touched.last.path; Touched.last = null }
    }

    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: label
    Accessible.description: valueText || displayValue
    Accessible.onIncreaseAction: adjust(1)
    Accessible.onDecreaseAction: adjust(-1)
    Keys.onLeftPressed: adjust(-1)
    Keys.onRightPressed: adjust(1)
    Keys.onDownPressed: adjust(-1)
    Keys.onUpPressed: adjust(1)
    Keys.onPressed: e => {
        if (e.key !== Qt.Key_Home && e.key !== Qt.Key_End) return
        emitMoved(e.key === Qt.Key_Home ? from : to)
        e.accepted = true
    }
    opacity: enabled ? 1 : 0.5
    readonly property string displayValue: {
        const scaledStep = Math.abs(step * displayScale)
        const precision = scaledStep > 0 && scaledStep < 1 ? Math.min(3, Math.ceil(-Math.log10(scaledStep))) : 0
        return (value * displayScale).toFixed(precision) + unit
    }

    readonly property real frac: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    implicitWidth: 120                            // a floor, not a size: rows stretch it (Layout.fillWidth)
    implicitHeight: inlineHeader ? Math.max(22, headerLabel.implicitHeight + 4) : (showHeader ? header.height + 2 : 0) + 10

    function commit(next) {
        const rounded = step > 0 ? from + Math.round((next - from) / step) * step : next
        emitMoved(Math.max(from, Math.min(to, Number(rounded.toFixed(8)))))
    }
    function adjust(dir) { commit(value + dir * (step > 0 ? step : (to - from) / 50)) }
    function setFromX(x) {
        if (track.width <= 0) return
        commit(from + Math.max(0, Math.min(1, x / track.width)) * (to - from))
    }

    Item {
        id: header
        // above the track's drag area: its ↺ hit target is expanded by 4px into the track band
        z: 1
        visible: root.showHeader
        width: parent.width; height: root.inlineHeader ? root.height : root.settingsRow ? Math.max(13, Math.ceil(headerLabel.implicitHeight)) : 13
        Text {
            id: headerLabel
            width: root.inlineHeader ? Math.floor(header.width * 0.42) - 8
                 : Math.max(0, header.width - readout.width - 4 - (root.showReset ? resetGlyph.width + 4 : 0))
            // a settings row grows to fit its label; the compact form keeps one fixed line
            wrapMode: root.settingsRow ? Text.Wrap : Text.NoWrap
            elide: root.settingsRow ? Text.ElideNone : Text.ElideRight
            text: Plain.say(root.label)
            color: root.settingsRow ? Theme.textSecondary : Theme.text; font.family: Theme.font; font.pixelSize: root.textSize; font.weight: Font.Bold
            font.letterSpacing: 0.8; anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: resetGlyph
            visible: root.showReset
            anchors.right: readout.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            text: "↺"
            color: Theme.signal
            font.family: Theme.font
            font.features: Theme.fontFeatures
            font.pixelSize: root.textSize
            font.weight: Font.Bold
            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Button
                Accessible.name: qsTr("Reset ") + root.label
                onClicked: root.resetRequested()
            }
        }
        Rectangle {
            id: readout
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            height: Math.max(13, badge.implicitHeight); width: root.inlineHeader ? 48 : badge.implicitWidth + 8
            color: "transparent"; border.width: root.settingsRow ? 0 : 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.6)
            Text {
                id: badge; anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right
                anchors.rightMargin: root.settingsRow ? 0 : 4
                text: root.valueText || root.displayValue
                color: root.settingsRow ? Theme.textSecondary : Theme.signal; font.family: Theme.font; font.features: Theme.fontFeatures
                font.pixelSize: root.textSize; font.weight: Font.Bold
            }
        }
    }

    Item {
        id: track
        x: root.inlineHeader ? Math.floor(root.width * 0.42) : 0
        y: root.inlineHeader ? Math.round((root.height - height) / 2) : root.showHeader ? header.height + 4 : 2
        width: root.inlineHeader ? root.width - x - (root.resettable ? 72 : 56) : parent.width; height: 6
        Rectangle { anchors.fill: parent; color: Theme.base; border.width: 1; border.color: root.activeFocus ? (root.settingsRow ? Theme.signal : Theme.text) : sliderPointer.containsMouse && root.settingsRow ? Theme.textSecondary : Theme.hairline }
        // segments
        Loader {
            active: root.rainbow
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            sourceComponent: Rectangle { gradient: Gradient { orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.hueColors[0] } GradientStop { position: 0.17; color: Theme.hueColors[1] }
                GradientStop { position: 0.33; color: Theme.hueColors[2] } GradientStop { position: 0.5; color: Theme.hueColors[3] }
                GradientStop { position: 0.67; color: Theme.hueColors[4] } GradientStop { position: 0.83; color: Theme.hueColors[5] }
                GradientStop { position: 1.0; color: Theme.hueColors[6] } }
            }
        }
        // three items, not one for each tick: the unlit strip, the lit strip, and one drawing of the gaps over both
        Item {
            id: segs
            visible: !root.striped && !root.rainbow
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            readonly property real segW: root.segments > 0 ? Math.max(0, (width - (root.segments - 1)) / root.segments) : 0
            readonly property int lit: Math.max(0, Math.min(root.segments, Math.floor(root.frac * root.segments + 0.5 + 1e-6)))
            Rectangle { anchors.fill: parent; color: Theme.elevated }
            Rectangle { width: segs.lit * (segs.segW + 1) - (segs.lit === root.segments ? 1 : 0); height: parent.height; visible: segs.lit > 0; color: Theme.signal }
            Shape {
                visible: segs.segW > 0
                ShapePath {
                    strokeWidth: -1; fillColor: Theme.base
                    PathSvg {
                        path: {
                            let d = ""
                            for (let i = 1; i < root.segments; i++) d += "M" + (i * (segs.segW + 1) - 1).toFixed(2) + " 0h1v" + segs.height + "h-1z"
                            return d
                        }
                    }
                }
            }
        }
        // striped fill (Tactical Island look)
        Loader {
            active: root.striped
            x: 1; y: 1; width: parent.width - 2; height: parent.height - 2
            sourceComponent: Item {
                clip: true
                Rectangle { anchors.fill: parent; color: Theme.elevated }
                HazardBar {
                    width: parent.width * root.frac; height: parent.height
                    variant: "signal"; stripeWidth: 3; stripeGap: 3
                }
            }
        }
        // thumb
        Rectangle {
            x: Math.max(0, Math.min(track.width - width, track.width * root.frac - width / 2))
            y: -3; width: 3; height: 12; radius: 0
            color: Theme.text; border.width: 1; border.color: Theme.base
        }
    }
    MouseArea {
        id: sliderPointer
        hoverEnabled: root.settingsRow
        anchors { fill: track; topMargin: -9; bottomMargin: -9; leftMargin: -6; rightMargin: -6 }
        cursorShape: Qt.PointingHandCursor
        onPressed: e => { root.forceActiveFocus(Qt.MouseFocusReason); root.setFromX(e.x - 6) }
        onPositionChanged: e => { if (pressed) root.setFromX(e.x - 6) }
    }
    WheelHandler {
        acceptedModifiers: root.wheelRequiresControl ? Qt.ControlModifier : Qt.KeyboardModifierMask
        onWheel: e => { if (e.angleDelta.y) root.adjust(e.angleDelta.y > 0 ? 1 : -1) }
    }
}

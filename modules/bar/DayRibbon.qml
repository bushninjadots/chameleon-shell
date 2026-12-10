import QtQuick
import qs.services

// DayRibbon — Bar Lab's "day ribbon" (geometry "dayRibbon"): the bar's surface is today as a 24 h timeline laid across
// the whole bar window — the part of the day already gone is lit, a soft marker stands at now, small ticks mark each
// hour (taller every 6 h). Every island draws its own slice, so the time lines up across islands and the prism.
// Lives in AdaptiveContainer.surfaceUnder (above the fill, below the modules). bar.dayFrac ticks once a minute.
Item {
    id: rib
    required property var bar
    required property var chassis
    anchors.fill: parent
    readonly property real winW: Math.max(1, rib.bar.width)
    // this island's left edge in bar-window coordinates (dependencies listed so it follows the island around)
    readonly property real sx: { rib.chassis.x; rib.chassis.width; rib.bar.width; rib.bar.dayFrac; rib.bar.focusFrac
                                 return rib.chassis.mapToItem(null, 0, 0).x }
    readonly property real nowX: rib.bar.dayFrac * rib.winW - rib.sx
    readonly property real inset: Math.max(2, Math.min(8, Number(rib.chassis.effRadius || rib.chassis.effChamfer || 0)))
    readonly property real lo: rib.inset
    readonly property real hi: rib.width - rib.inset
    Accessible.ignored: true

    // the day so far
    Rectangle {
        x: rib.lo
        y: 1; height: rib.height - 2
        width: Math.max(0, Math.min(rib.hi, rib.nowX) - rib.lo)
        visible: width > 0
        color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.055)
    }
    // hour ticks along the bottom edge
    Repeater {
        model: 25
        Rectangle {
            required property int index
            readonly property real hx: index / 24 * rib.winW - rib.sx
            visible: hx >= rib.lo && hx <= rib.hi
            x: Math.round(hx)
            width: 1
            height: index % 6 === 0 ? 6 : 3
            y: rib.bar.isBottom ? 1 : rib.height - height - 1
            color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, index % 6 === 0 ? 0.32 : 0.18)
        }
    }
    // now: a soft glow with a bright core
    Rectangle {
        visible: rib.nowX >= rib.lo && rib.nowX <= rib.hi
        x: Math.round(rib.nowX - 6); width: 12
        y: 1; height: rib.height - 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0) }
            GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16) }
            GradientStop { position: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0) }
        }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 3; width: 1; height: parent.height - 6; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.7) }
    }
}

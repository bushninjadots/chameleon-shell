pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// SegmentedMeter — compact 16-segment telemetry bar (default 96x10, 1px hairline border).
// Variants: "signal" (vermilion), "nominal" (lime), "warning" (amber).
Rectangle {
    id: root

    property real value: 0                     // 0..1
    property int segments: 16
    property string variant: "signal"          // "signal" | "nominal" | "warning" | "decor"
    property color activeColor: variant === "nominal" ? Theme.nominal
                              : variant === "warning" ? Theme.warning
                              : variant === "decor" ? Theme.decor
                              : Theme.signal
    property color inactiveColor: Theme.elevated
    property color backgroundColor: Theme.base
    property color borderColor: Theme.hairline
    property int padding: Theme.spaceXxs
    property int gap: 1
    property real segmentRadius: 0

    readonly property real clampedValue: Math.max(0, Math.min(1, value))
    readonly property int activeCount: Math.round(clampedValue * Math.max(1, segments))

    implicitWidth: 96
    implicitHeight: 10
    color: backgroundColor
    border.width: 1
    border.color: borderColor
    radius: 0

    Row {
        id: segRow
        anchors.fill: parent
        anchors.margins: root.padding
        spacing: root.gap

        readonly property int count: Math.max(1, root.segments)
        readonly property real segW: Math.max(1, (width - (count - 1) * spacing) / count)

        Repeater {
            model: segRow.count

            Rectangle {
                required property int index
                width: segRow.segW
                height: Math.max(1, Math.round(segRow.height))
                radius: root.segmentRadius
                color: index < root.activeCount ? root.activeColor : root.inactiveColor

                Behavior on color { ColorAnimation { duration: Theme.animMs(90) } }
            }
        }
    }
}

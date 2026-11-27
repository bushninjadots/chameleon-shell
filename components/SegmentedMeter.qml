import QtQuick
import qs.services

// SegmentedMeter — 16-segment telemetry bar (Figma: Control/Segmented_Meter 118x18, 5x10 segments).
// Variants: "signal" (vermilion), "nominal" (lime), "warning" (amber).
Rectangle {
    id: root

    property real value: 0                     // 0..1
    property int segments: 16
    property string variant: "signal"          // "signal" | "nominal" | "warning"
    property color activeColor: variant === "nominal" ? Theme.nominal
                              : variant === "warning" ? Theme.warning
                              : Theme.signal
    property color inactiveColor: Theme.elevated
    property color backgroundColor: Theme.base
    property color borderColor: Theme.hairline
    property int padding: 4
    property int gap: 2
    property real segmentRadius: 1

    readonly property real clampedValue: Math.max(0, Math.min(1, value))
    readonly property int activeCount: Math.round(clampedValue * Math.max(1, segments))

    implicitWidth: 118
    implicitHeight: 18
    color: backgroundColor
    border.width: 1
    border.color: borderColor
    radius: 1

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
                height: segRow.height
                radius: root.segmentRadius
                color: index < root.activeCount ? root.activeColor : root.inactiveColor

                Behavior on color { ColorAnimation { duration: 90 } }
            }
        }
    }
}

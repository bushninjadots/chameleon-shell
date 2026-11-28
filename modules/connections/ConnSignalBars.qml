pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components

// lifted from ConnectionsDrawer.qml (was inline component SignalBars)
Row {
    id: sb
    property int strength: 0               // 0..100
    property bool active: false
    spacing: 1
    height: 9
    Repeater {
        model: 4
        Rectangle {
            required property int index
            readonly property int threshold: (index + 1) * 22
            width: 2
            height: 3 + index * 2
            y: sb.height - height
            color: sb.strength >= threshold
                 ? (sb.active ? Theme.nominal : Theme.textSecondary)
                 : Theme.elevated
        }
    }
}

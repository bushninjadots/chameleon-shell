import QtQuick
import qs.services

// LiquidSpan — 1-D spring-driven span (adapted from liquid-glass LiquidSpan.qml).
// The leading edge in the travel direction springs ahead fast while the trailing edge follows softer.
Item {
    id: root
    visible: false

    property real from: 0
    property real to: 0
    readonly property bool _forward: from + to >= a + b

    property real a: from
    property real b: to

    Behavior on a {
        enabled: !Theme.reducedMotion
        SpringAnimation { spring: root._forward ? 2.3 : 7.0; damping: root._forward ? 0.28 : 0.55; epsilon: 0.2 }
    }
    Behavior on b {
        enabled: !Theme.reducedMotion
        SpringAnimation { spring: root._forward ? 7.0 : 2.3; damping: root._forward ? 0.55 : 0.28; epsilon: 0.2 }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// ActivityTrail — an agent's recent activity drawn in the chosen Visual (no plate or track background beyond a
// hairline baseline). States keep semantic colours: needs = signal, fault = warning, working = nominal, quiet = muted.
Item {
    id: trail
    property QtObject visualCtx: null
    property var segments: []
    property color inkNeeds: Theme.signal
    property color inkFault: Theme.warning
    property color inkWorking: Theme.nominal
    property color inkQuiet: Theme.muted
    property color secondary: Theme.prismSecondary
    property color tertiary: Theme.prismTertiary
    property string fallbackState: "idle"
    property string description: qsTr("Agent activity over the last hour")

    readonly property string visual: visualCtx ? visualCtx.visual : "original"
    readonly property var list: Array.isArray(segments) ? segments : []
    readonly property bool hasSegments: list.length > 0
    readonly property color fallbackInk: inkFor(fallbackState)

    function inkFor(state) {
        return state === "needs" ? trail.inkNeeds : state === "fault" ? trail.inkFault
            : state === "working" ? trail.inkWorking : trail.inkQuiet
    }
    function segX(seg) { return Math.max(0, Math.min(1, Number(seg && seg.x0) || 0)) * trail.width }
    function segW(seg) {
        const a = Math.max(0, Math.min(1, Number(seg && seg.x0) || 0))
        const b = Math.max(0, Math.min(1, Number(seg && seg.x1) || 0))
        return Math.max(2, (b - a) * trail.width)
    }

    Accessible.role: Accessible.Chart
    Accessible.name: trail.description
    clip: true

    // Quiet baseline / fallback tick
    Rectangle {
        visible: !trail.hasSegments || trail.visual === "original"
        anchors.verticalCenter: parent.verticalCenter
        x: 0; width: trail.width; height: 1
        color: trail.inkQuiet
        opacity: 0.28
    }
    Rectangle {
        visible: !trail.hasSegments
        anchors.verticalCenter: parent.verticalCenter
        x: 0; width: Math.max(4, trail.width * 0.16)
        height: Math.max(1, Math.round(trail.height * 0.55))
        color: trail.fallbackInk
    }

    Repeater {
        model: trail.list
        delegate: Item {
            id: segItem
            required property var modelData
            required property int index
            readonly property color ink: trail.inkFor(modelData.state)
            readonly property real sx: trail.segX(modelData)
            readonly property real sw: Math.min(trail.width - sx, trail.segW(modelData))
            x: sx; width: Math.max(1, sw); height: trail.height

            // Original
            Rectangle {
                visible: trail.visual === "original"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: Math.max(2, Math.round(trail.height * 0.5))
                radius: height / 2
                color: segItem.ink
            }

            // Inkform: ink stroke with tapered tips
            Item {
                visible: trail.visual === "inkform"
                anchors.fill: parent
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 2; radius: 1
                    color: segItem.ink
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(parent.width, 4); height: 3; radius: 1.5
                    color: segItem.ink
                }
            }

            // Stencil: interrupted bar
            Item {
                visible: trail.visual === "stencil"
                anchors.fill: parent
                Rectangle {
                    x: 0; anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(1, Math.floor((parent.width - 2) / 2)); height: 3
                    color: segItem.ink
                }
                Rectangle {
                    x: parent.width - width; anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(1, Math.floor((parent.width - 2) / 2)); height: 3
                    color: segItem.ink
                }
            }

            // Technical: measured hairline with end ticks
            Rectangle {
                visible: trail.visual === "technical"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 1; color: segItem.ink
            }
            Item {
                visible: trail.visual === "technical"
                anchors.fill: parent
                Rectangle { x: 0; anchors.verticalCenter: parent.verticalCenter; width: 1; height: Math.max(2, parent.height * 0.8); color: segItem.ink }
                Rectangle { x: parent.width - width; anchors.verticalCenter: parent.verticalCenter; width: 1; height: Math.max(2, parent.height * 0.8); color: segItem.ink }
            }

            // Halftone: dots sized by segment length
            Item {
                id: dots
                visible: trail.visual === "halftone"
                anchors.fill: parent
                readonly property int count: Math.max(1, Math.floor(segItem.width / 4))
                Repeater {
                    model: dots.visible ? dots.count : 0
                    Rectangle {
                        required property int index
                        readonly property real d: Math.max(2, Math.min(trail.height, 2 + (index % 2)))
                        x: index * (segItem.width / dots.count) + (segItem.width / dots.count - d) / 2
                        anchors.verticalCenter: dots.verticalCenter
                        width: d; height: d; radius: d / 2
                        color: segItem.ink
                    }
                }
            }

            // Holographic: two-tone spectral edges with solid core
            Item {
                visible: trail.visual === "holographic"
                anchors.fill: parent
                Rectangle { y: 1; width: parent.width; height: 1; color: trail.secondary; opacity: 0.8 }
                Rectangle { y: parent.height - 2; width: parent.width; height: 1; color: trail.tertiary; opacity: 0.8 }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; color: segItem.ink }
            }

            // Editorial: emphasis on the key waiting/error series
            Rectangle {
                visible: trail.visual === "editorial"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: modelData.state === "needs" || modelData.state === "fault" ? Math.max(3, trail.height * 0.8)
                    : Math.max(1, trail.height * 0.26)
                color: segItem.ink
            }

            // Wireframe: open contour for quiet/working, solid for active
            Rectangle {
                visible: trail.visual === "wireframe"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: Math.max(3, Math.round(trail.height * 0.7))
                color: modelData.state === "working" ? segItem.ink : "transparent"
                opacity: modelData.state === "working" ? 1 : 0.75
                border.width: 1; border.color: segItem.ink
            }

            // Liquid Chrome: clipped highlight band
            Rectangle {
                visible: trail.visual === "liquid-chrome"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: Math.max(3, Math.round(trail.height * 0.75))
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: segItem.ink }
                    GradientStop { position: 0.45; color: segItem.ink }
                    GradientStop { position: 0.5; color: Qt.lighter(segItem.ink, 1.6) }
                    GradientStop { position: 0.58; color: segItem.ink }
                    GradientStop { position: 1.0; color: segItem.ink }
                }
            }

            // Brutalist: chunky step block
            Rectangle {
                visible: trail.visual === "brutalist"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; radius: 0
                color: segItem.ink
            }

            // Particle: sampled stationary points
            Item {
                id: points
                visible: trail.visual === "particle"
                anchors.fill: parent
                readonly property int count: Math.max(2, Math.floor(segItem.width / 3))
                Repeater {
                    model: points.visible ? points.count : 0
                    Rectangle {
                        required property int index
                        readonly property real a: index * 2.39996
                        width: 2; height: 2; radius: 1
                        x: (index + 0.5) * (segItem.width / points.count)
                        y: segItem.height / 2 + Math.sin(a) * segItem.height * 0.22 - 1
                        color: segItem.ink
                        opacity: 0.65 + 0.2 * (index % 2)
                    }
                }
            }
        }
    }
}

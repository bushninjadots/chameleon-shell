pragma ComponentBehavior: Bound
import QtQuick
import qs.components
import qs.services

Item {
    id: graph
    required property var host
    readonly property bool rings: host.style === "rings"
    readonly property bool helix: host.style === "helix"
    readonly property real diameter: Math.min(height, rings ? width : width / 3)
    readonly property var series: [
        { name: "CPU", value: SystemStats.cpuAvailable ? SystemStats.cpu : -1, ink: host.accentPrimary },
        { name: "MEM", value: SystemStats.memTotalGiB > 0 ? SystemStats.mem : -1, ink: host.accentSecondary },
        { name: "TEMP", value: SystemStats.cpuTemp > 0 ? SystemStats.cpuTemp / 100 : -1, ink: host.hot ? host.widgetInk.warning : host.widgetInk.text }
    ]
    Accessible.role: Accessible.Graphic
    Accessible.name: series.map(s => s.name + " " + (s.value < 0 ? qsTr("unavailable") : Math.round(s.value * 100) + (s.name === "TEMP" ? "°C" : "%"))).join(", ")
    Repeater {
        model: 3
        delegate: Item {
            id: lane
            required property int index
            readonly property var series: graph.series[index]
            readonly property int steps: Math.max(8, Math.min(graph.host.widgetVisual?.compact ? 16 : 28, Math.floor((graph.helix ? graph.width / 5 : graph.diameter * 0.55))))
            anchors.fill: parent
            Repeater {
                model: lane.series.value >= 0 ? lane.steps : 0
                delegate: WidgetLevelCell {
                    id: tick
                    required property int index
                    readonly property real u: index / (lane.steps - 1)
                    readonly property real a: graph.helix ? u * Math.PI * 4 + lane.index * 2 * Math.PI / 3 : graph.rings ? u * 2 * Math.PI * (lane.steps - 1) / lane.steps - Math.PI / 2 : Math.PI * (0.8 + u * 1.4)
                    readonly property real r: graph.diameter * (graph.rings ? 0.44 - lane.index * 0.115 : 0.44)
                    readonly property bool lit: (index + 0.5) / lane.steps <= lane.series.value
                    visualCtx: graph.host.widgetVisual
                    level: lit ? 1 + Math.round(3 * Math.min(1, lane.series.value)) : 0
                    color: lane.series.ink
                    opacity: lit ? 1 : 0.19
                    width: Math.max(2, Math.min(7, graph.helix ? graph.width / lane.steps * 0.68 : r * 4 / lane.steps))
                    height: width
                    x: (graph.helix ? width + u * (graph.width - 2 * width)
                        : graph.width * (graph.rings ? 0.5 : (lane.index + 0.5) / 3) + Math.cos(a) * r) - width / 2
                    y: graph.height / 2 + Math.sin(a) * (graph.helix ? graph.height * 0.34 : r) - height / 2
                }
            }
            Text {     // gauges: the reading sits in its own dial
                visible: !graph.rings && !graph.helix && graph.height >= 30
                x: (lane.index + 0.5) * parent.width / 3 - width / 2
                y: parent.height / 2 - height + 2
                text: lane.series.value < 0 ? "—" : Math.round(lane.series.value * 100) + (lane.index === 2 ? "°" : "%")
                color: lane.index === 2 && graph.host.hot ? graph.host.widgetInk.warning : graph.host.widgetInk.text
                font.family: Theme.fontMono; font.weight: Font.DemiBold; font.features: Theme.fontFeatures
                font.pixelSize: Math.round((graph.diameter > 72 ? Theme.sizeMd : Theme.sizeSm) * (graph.host.widgetVisual?.typeScale || 1))
            }
            Text {
                visible: !graph.rings && graph.height >= (graph.helix ? 84 : 30)
                x: graph.helix ? ((parent.width - width) * lane.index / 2) : (lane.index + 0.5) * parent.width / 3 - width / 2
                y: graph.helix ? (lane.index ? parent.height - height : 0) : parent.height / 2 + 2
                text: lane.series.name
                color: lane.series.ink
                font.family: Theme.fontMono
                font.pixelSize: Math.round(Theme.sizeXs * (graph.host.widgetVisual?.typeScale || 1))
            }
        }
    }
}

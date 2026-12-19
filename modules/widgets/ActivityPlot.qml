pragma ComponentBehavior: Bound
import QtQuick
import qs.components
import "ActivityPlot.js" as Plot

Item {
    id: plot
    required property var host
    readonly property string mode: host.style
    readonly property bool wave: mode === "landscape"
    readonly property bool lines: mode === "contours" || mode === "constellation"
    readonly property var days: visible ? host.cellDays : []
    readonly property var points: days.map((d, i) => Plot.point(mode, i, days.length, d?.level, width, height))
    clip: true
    Accessible.role: Accessible.Graphic
    Accessible.name: qsTr("%1 activity, %2 days, oldest first").arg(mode).arg(days.length)
    Repeater {
        model: plot.points
        delegate: Item {
            id: dot
            required property int index
            required property var modelData
            readonly property var nextPoint: plot.lines ? plot.points[index + (plot.mode === "contours" ? 7 : 1)] : null
            readonly property int level: Number(plot.days[index]?.level || 0)
            readonly property color ink: plot.host.levelColor(level)
            width: Math.max(1, modelData.size)
            height: plot.wave ? plot.height : width
            x: modelData.x - width / 2
            y: modelData.y - height / 2
            Rectangle {
                visible: !!dot.nextPoint && (plot.mode === "contours" || dot.index % 7 !== 6)
                x: dot.width / 2; y: dot.height / 2
                width: dot.nextPoint ? Math.hypot(dot.nextPoint.x - dot.modelData.x, dot.nextPoint.y - dot.modelData.y) : 0
                height: 1
                transformOrigin: Item.Left
                rotation: dot.nextPoint ? Math.atan2(dot.nextPoint.y - dot.modelData.y, dot.nextPoint.x - dot.modelData.x) * 180 / Math.PI : 0
                color: plot.host.accentPrimary
                opacity: plot.mode === "contours" ? 0.52 : 0.28
            }
            WidgetLevelCell {
                anchors.centerIn: parent
                width: plot.wave ? Math.max(1, dot.width * 0.82) : dot.width * (0.54 + 0.46 * dot.modelData.strength)
                height: plot.wave ? Math.max(1, plot.height * (0.04 + 0.92 * dot.modelData.strength)) : width
                level: dot.level
                visualCtx: plot.host.widgetVisual
                color: dot.ink
                hovered: hover.hovered
                ringColor: plot.host.widgetInk.text
            }
            HoverHandler {
                id: hover
                onHoveredChanged: {
                    if (hovered) plot.host.hoveredIdx = dot.index
                    else if (plot.host.hoveredIdx === dot.index) plot.host.hoveredIdx = -1
                }
            }
        }
    }
}

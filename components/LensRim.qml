import QtQuick

// LensRim — AdaptiveContainer's DropletBevel. Where the outline is cut open for a popout (host.lineRegions) the rim opens
// with it, so no lit lower edge runs across the popout's mouth.
Repeater {
    id: rim
    required property var host      // the AdaptiveContainer
    model: host.prismBevel && host.edged && host.width > 0 && host.bodyHeight > 0
        && host.topDepth === 0 && host.bottomDepth === 0 && host.leftDepth === 0 && host.rightDepth === 0
        ? (host.cut !== null ? host.lineRegions.length : 1) : 0
    Item {
        id: part
        required property int index
        readonly property var span: rim.host.cut === null ? ({ x: 0, y: 0, w: rim.host.width, h: rim.host.height }) : rim.host.lineRegions[index] || rim.host.noRegion
        x: span.x; y: span.y; width: span.w; height: span.h
        clip: rim.host.cut !== null
        DropletBevel {
            x: -part.x; y: -part.y; width: rim.host.width; height: rim.host.height
            windowOrigin: rim.host.prismWindowOrigin
            path: rim.host.pathFor(0)
            radius: rim.host.effRadius
            chamfer: rim.host.effChamfer
            bevelWidth: Math.min(8, Math.max(4, rim.host.bodyHeight * 0.22))
            glint: rim.host.prismGlint
        }
    }
}

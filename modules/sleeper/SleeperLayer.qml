import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import "../../lock"

// SleeperLayer — the Sleeper on the desktop, behind every window: ash that rises from the bottom edge and gathers into a pale horned figure
// when the pointer comes there. Where the pointer passes through him his grains drift off; left alone he sinks back and
// nothing is drawn. The figure is lock/SleeperFigure.qml, shared with the lock screen.
PanelWindow {
    id: win
    readonly property real floor: ShellState.bottomBarReservedHeight
    readonly property real strip: 64                       // the bottom edge that notices the pointer (nothing is drawn there)
    readonly property var widgets: WidgetLayoutService.widgetsFor(screen ? screen.name : "")
    anchors { bottom: true; left: true; right: true }
    implicitHeight: Math.round((screen ? screen.height : 1080) * 0.78)
    exclusionMode: ExclusionMode.Ignore
    visible: figure.installed
    color: "transparent"
    WlrLayershell.namespace: "chameleon-sleeper"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // he feels the pointer in the ash, and on himself while he is up; desktop widgets keep theirs
    mask: Region {
        y: figure.height - win.strip; width: win.width; height: win.strip
        Region {
            readonly property bool up: figure.pose.form > 0.15
            x: Math.round(figure.centreX - figure.size); y: Math.round(figure.centreY - figure.size * 0.62)
            width: up ? Math.round(figure.size * 2) : 0; height: up ? Math.round(figure.size * 1.2) : 0
        }
        Region { intersection: Intersection.Subtract; regions: widgetHoles.instances }
    }
    Variants {
        id: widgetHoles
        model: win.widgets
        Region {
            required property var modelData
            x: modelData.x; y: modelData.y - ((win.screen ? win.screen.height : win.height) - win.height); width: modelData.w; height: modelData.h
        }
    }

    SleeperFigure {
        id: figure
        width: parent.width; height: parent.height - win.floor
        still: Theme.reducedMotion
        size: Math.min((win.screen ? win.screen.height : 1080) * 0.22, width * 0.27)
        centreX: width > height * 1.2 ? width * 0.68 : width / 2
    }
    HoverHandler {
        onPointChanged: {
            const p = point.position
            if (!hovered) { figure.away(); return }
            figure.touch(p.x, p.y)
            if (p.y > figure.height - win.strip || figure.near(p.x, p.y)) figure.disturb()
        }
        onHoveredChanged: if (!hovered) figure.away()
    }
}

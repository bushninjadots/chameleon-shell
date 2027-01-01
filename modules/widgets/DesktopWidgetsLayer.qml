pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// DesktopWidgetsLayer — per-monitor WlrLayer.Bottom host for the desktop widgets; edit mode lifts it to Top and adds
// the editor (WidgetEditCanvas: backdrop, guides and keys · WidgetEditOverlay per widget · WidgetEditDock).
PanelWindow {
    id: win
    readonly property string outputName: screen ? screen.name : ""
    // the ones that hang from the screen frame are drawn by it (frame/FramePanels.qml); while editing they are all here,
    // in the places they have there (FrameDock)
    readonly property var items: editing ? FrameDock.shown(outputName) : WidgetLayoutService.deskWidgets(outputName)
    // A replacement JS array would rebuild every Loader on each edit. Keep the delegate
    // model stable while the widget identities and their order are unchanged.
    property var widgetIds: []
    function syncIds() {
        const ids = items.map(w => w.id)
        if (ids.length !== widgetIds.length || ids.some((id, i) => id !== widgetIds[i])) widgetIds = ids
    }
    onItemsChanged: syncIds()
    Component.onCompleted: syncIds()
    readonly property bool editing: WidgetLayoutService.editMode
    readonly property var bounds: ({
        x: ShellState.bezelCutLeft + 12,
        y: Math.max(16, ShellState.topBarReservedHeight + 12),
        w: Math.max(320, width - ShellState.bezelCutLeft - ShellState.bezelCutRight - 24),
        h: Math.max(240, height - Math.max(16, ShellState.topBarReservedHeight + 12) - ShellState.bottomBarReservedHeight - 16)
    })
    // while editing, the focused display takes the keyboard so the keys work at once; any other panel that wants it gets it
    readonly property bool wantsKeys: editing && outputName === WidgetLayoutService.focusedOutput && !Ui.settingsOpen
        && !Ui.exclusiveOverlays.some(k => Ui[k])

    visible: editing || items.length > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-widgets"
    WlrLayershell.layer: editing ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: wantsKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    mask: editing ? null : widgetRegion

    Region { id: widgetRegion; regions: inputRegions.instances }
    Variants {   // one input rectangle per widget, however many there are; everything else clicks through
        id: inputRegions
        model: win.widgetIds
        Region {
            required property var modelData
            readonly property var r: win.items.find(w => w.id === modelData) || ({ x: 0, y: 0, w: 0, h: 0 })
            x: r.x; y: r.y; width: r.w; height: r.h
        }
    }

    DeskCovered { id: desk; screen: win.screen }
    readonly property bool buried: desk.covered && !win.editing
    WidgetShadows { screen: win.screen; frames: frameHosts.all; editing: win.editing; buried: win.buried }

    WidgetEditCanvas {
        id: widgetCanvas
        anchors.fill: parent
        editing: win.editing
        outputName: win.outputName
        bounds: win.bounds
        items: win.items

        Repeater {
            id: frameHosts
            property var all: []
            function gather() { const l = []; for (let i = 0; i < count; i++) if (itemAt(i)) l.push(itemAt(i)); all = l }
            onItemAdded: Qt.callLater(gather)
            onItemRemoved: Qt.callLater(gather)
            model: win.widgetIds
            delegate: WidgetFrame {
                required property var modelData
                widgetData: win.items.find(w => w.id === modelData) || ({ id: modelData, x: 0, y: 0, w: 0, h: 0 })
                outputName: win.outputName
                seat: Qt.point(win.screen?.x ?? 0, win.screen?.y ?? 0)
                bounds: win.bounds
                siblings: win.items
                editing: win.editing
                buried: win.buried && !hung
                edge: win.editing ? FrameDock.edgeOf(win.outputName, modelData) : ""
                hung: edge !== ""
                ground: FrameDock.rooms[win.outputName]?.ground ?? "transparent"
                avoid: win.editing ? ({ x: editDock.x, y: editDock.y, w: editDock.width, h: editDock.height }) : null
                onGuidesChanged: (gx, gy) => { widgetCanvas.guideX = gx; widgetCanvas.guideY = gy }
            }
        }

        WidgetEditDock {
            id: editDock
            visible: win.editing
            z: 30
            outputName: win.outputName
            bounds: win.bounds
            items: win.items
            dragging: widgetCanvas.dragging
        }
    }
}

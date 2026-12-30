pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.widgets

// WidgetsSheet — your widgets themselves, where they are on the desktop.
Item {
    id: root
    property var sheet: null
    readonly property string output: WidgetLayoutService.focusedOutput
    readonly property var items: WidgetLayoutService.widgetsFor(output)
    property var ids: []
    function sync() { const n = items.map(w => w.id); if (n.length !== ids.length || n.some((id, i) => id !== ids[i])) ids = n }
    onItemsChanged: sync()
    Component.onCompleted: sync()
    enabled: false                       // a picture of them: nothing here takes the mouse
    Repeater {
        model: root.ids
        WidgetFrame {
            required property var modelData
            widgetData: root.items.find(w => w.id === modelData) || ({ id: modelData, x: 0, y: 0, w: 0, h: 0 })
            outputName: root.output
            bounds: WidgetLayoutService.focusedBounds
            siblings: []
            editing: false
        }
    }
}

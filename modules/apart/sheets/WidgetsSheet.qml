pragma ComponentBehavior: Bound
import QtQuick
import qs.services
import qs.modules.widgets
import qs.modules.apart.hands

// WidgetsSheet — your widgets themselves, where they are on the desktop.
Item {
    id: root
    property var sheet: null
    readonly property string output: sheet ? sheet.stage.panel.outputName : WidgetLayoutService.focusedOutput
    readonly property var items: WidgetLayoutService.deskWidgets(output)
    property var ids: []
    function sync() { const n = items.map(w => w.id); if (n.length !== ids.length || n.some((id, i) => id !== ids[i])) ids = n }
    onItemsChanged: sync()
    Component.onCompleted: sync()
    Item {
        anchors.fill: parent
        enabled: false                   // a picture of them: only the hands over it take the mouse
        Repeater {
            model: root.ids
            WidgetFrame {
                required property var modelData
                readonly property var saved: root.items.find(w => w.id === modelData) || ({ id: modelData, x: 0, y: 0, w: 0, h: 0 })
                readonly property bool held: hands.item !== null && hands.item.moving === modelData
                widgetData: held ? Object.assign({}, saved, { x: hands.item.to.x, y: hands.item.to.y }) : saved
                outputName: root.output
                bounds: WidgetLayoutService.boundsFor(root.output)
                siblings: []
                editing: false
            }
        }
    }
    DeskThings { anchors.fill: parent; enabled: false }
    Loader { id: hands; anchors.fill: parent; active: root.sheet !== null && root.sheet.mine; sourceComponent: WidgetsHands { sheet: root.sheet; output: root.output; items: root.items; ids: root.ids; hanging: WidgetLayoutService.frameWidgets(root.output).length } }
}

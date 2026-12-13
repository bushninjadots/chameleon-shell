pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import QtQuick.Layouts
import qs.services
import qs.components
import "../../services/widgets/WidgetLayoutMath.js" as WM

// WidgetFrame — interactive desktop widget host with drag, grid/sibling snap, resize handle, and Bento card loader.
Item {
    id: root
    required property var widgetData
    required property string outputName
    required property var bounds
    required property var siblings
    required property bool editing
    readonly property bool selected: editing && WidgetLayoutService.selectedId === widgetData.id
    readonly property var spec: WM.specFor(widgetData.type)

    signal guidesChanged(real gx, real gy)

    x: widgetData.x
    y: widgetData.y
    width: widgetData.w
    height: widgetData.h

    QtObject {
        id: cardBridge
        readonly property bool visible: root.visible
        readonly property bool editLayout: false
        readonly property bool cockpit: (ShellState.bar("top").shape || "") === "notch"
        readonly property var bar: ({ barId: "top" })
        function openSubView(v, o) {
            if (v === "audio") Ui.openDeck("TOOLS", "")
            else if (v === "power") Ui.powerOpen = true
        }
        function openAgenda(d, o) { Ui.notesOpen = true }
        function changed() {}
        function registerTextFocus(on) {}
    }

    SystemClock { id: wClock; precision: SystemClock.Minutes; enabled: root.visible && root.widgetData.type === "clock" }

    AdaptiveContainer {
        anchors.fill: parent
        contrastZone: "center"
        chassisProfile: "panel"
        fillMode: root.widgetData.fill || "glass"
        panelOpacity: Number(root.widgetData.opacity ?? 0.86)
        borderMode: root.selected ? "accent" : "hairline"
        selected: root.selected

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            ColumnLayout {
                visible: root.widgetData.type === "clock"
                Layout.fillWidth: true; Layout.fillHeight: true; spacing: 2
                Text {
                    text: Qt.formatDateTime(ChronoService.zoned(wClock.date), ShellState.layout.clockFormat || "hh:mm AP")
                    color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeXl; font.weight: Font.DemiBold; font.features: Theme.fontFeatures
                }
                Text {
                    text: Qt.formatDateTime(ChronoService.zoned(wClock.date), "ddd dd MMM").toUpperCase()
                    color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm; font.features: Theme.fontFeatures
                }
            }

            Loader {
                id: cardLoader
                visible: root.spec.card !== ""
                active: root.visible && root.spec.card !== ""
                Layout.fillWidth: true; Layout.fillHeight: true
                source: root.spec.card ? Qt.resolvedUrl("../bento/cards/" + root.spec.card) : ""
                onLoaded: if (item && item.hasOwnProperty("panel")) item.panel = cardBridge
            }
        }
    }

    // Edit overlay: drag to move, toggle glass/solid, remove, or corner-drag to resize
    Item {
        anchors.fill: parent
        visible: root.editing
        z: 10

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.SizeAllCursor
            Accessible.role: Accessible.Pane
            Accessible.name: qsTr("Move widget %1").arg(root.widgetData.kind || "widget")
            property real startX: 0; property real startY: 0
            property real origX: 0; property real origY: 0
            onPressed: m => {
                WidgetLayoutService.selectedId = root.widgetData.id
                const pt = mapToItem(root.parent, m.x, m.y)
                startX = pt.x; startY = pt.y; origX = root.x; origY = root.y
            }
            onPositionChanged: m => {
                if (!pressed) return
                const pt = mapToItem(root.parent, m.x, m.y)
                const raw = { id: root.widgetData.id, x: origX + (pt.x - startX), y: origY + (pt.y - startY), w: root.width, h: root.height }
                const sn = WM.snapToSiblings(raw, root.siblings, 10)
                const cl = WM.clampRect({ x: sn.x, y: sn.y, w: root.width, h: root.height }, root.bounds, root.spec)
                root.x = cl.x; root.y = cl.y
                root.guidesChanged(sn.guideX, sn.guideY)
            }
            onReleased: {
                root.guidesChanged(NaN, NaN)
                WidgetLayoutService.update(root.outputName, root.widgetData.id, { x: root.x, y: root.y }, root.bounds)
            }
        }

        Row {
            anchors { top: parent.top; right: parent.right; margins: 6 }
            spacing: 4
            Rectangle {
                width: 44; height: 18; radius: 3
                color: Theme.surface; border.width: 1; border.color: Theme.hairline
                Text { anchors.centerIn: parent; text: (root.widgetData.fill || "glass").toUpperCase(); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                MouseArea {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Toggle widget fill")
                    onClicked: {
                        const next = (root.widgetData.fill || "glass") === "glass" ? "solid" : "glass"
                        WidgetLayoutService.update(root.outputName, root.widgetData.id, { fill: next }, root.bounds)
                    }
                }
            }
            Rectangle {
                width: 18; height: 18; radius: 3
                color: Theme.surface; border.width: 1; border.color: Theme.warning
                Text { anchors.centerIn: parent; text: "×"; color: Theme.warning; font.family: Theme.fontMono; font.pixelSize: Theme.sizeSm }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Remove widget"); onClicked: WidgetLayoutService.remove(root.outputName, root.widgetData.id) }
            }
        }

        Rectangle {
            width: 14; height: 14; radius: 2
            anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
            color: Theme.signal
            MouseArea {
                anchors.fill: parent; cursorShape: Qt.SizeFDiagCursor
                Accessible.role: Accessible.Button; Accessible.name: qsTr("Resize widget")
                property real startX: 0; property real startY: 0; property real origW: 0; property real origH: 0
                onPressed: m => { const pt = mapToItem(root.parent, m.x, m.y); startX = pt.x; startY = pt.y; origW = root.width; origH = root.height }
                onPositionChanged: m => {
                    if (!pressed) return
                    const pt = mapToItem(root.parent, m.x, m.y)
                    const cl = WM.clampRect({ x: root.x, y: root.y, w: WM.snap(origW + pt.x - startX, WM.GRID), h: WM.snap(origH + pt.y - startY, WM.GRID) }, root.bounds, root.spec)
                    root.width = cl.w; root.height = cl.h
                }
                onReleased: WidgetLayoutService.update(root.outputName, root.widgetData.id, { w: root.width, h: root.height }, root.bounds)
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.components

// DesktopWidgetsLayer — per-monitor WlrLayer.Bottom host for draggable/resizable desktop widgets.
PanelWindow {
    id: win
    readonly property string outputName: screen ? screen.name : ""
    readonly property var items: WidgetLayoutService.widgetsFor(outputName)
    readonly property bool editing: WidgetLayoutService.editMode
    readonly property var bounds: ({
        x: ShellState.bezelWidth + 12,
        y: Math.max(16, ShellState.topBarReservedHeight + 12),
        w: Math.max(320, width - (ShellState.bezelWidth + 12) * 2),
        h: Math.max(240, height - Math.max(16, ShellState.topBarReservedHeight + 12) - ShellState.bottomBarReservedHeight - 16)
    })
    property real guideX: NaN
    property real guideY: NaN

    visible: editing || items.length > 0
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-widgets"
    WlrLayershell.layer: editing ? WlrLayer.Top : WlrLayer.Bottom
    WlrLayershell.keyboardFocus: editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    mask: editing ? null : widgetRegion

    Region {
        id: widgetRegion
        function wAt(i) { const a = win.items || []; return i < a.length ? a[i] : ({ x: 0, y: 0, w: 0, h: 0 }) }
        Region { readonly property var r: widgetRegion.wAt(0); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(1); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(2); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(3); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(4); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(5); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(6); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(7); x: r.x; y: r.y; width: r.w; height: r.h }
    }

    Item {
        id: widgetCanvas
        anchors.fill: parent

        Keys.onEscapePressed: if (win.editing) WidgetLayoutService.editMode = false

        Rectangle {
            visible: isFinite(win.guideX)
            x: win.guideX; y: 0; width: 1; height: parent.height
            color: Theme.signal; opacity: 0.65; z: 20
        }
        Rectangle {
            visible: isFinite(win.guideY)
            x: 0; y: win.guideY; width: parent.width; height: 1
            color: Theme.signal; opacity: 0.65; z: 20
        }

        Repeater {
            model: win.items
            delegate: WidgetFrame {
                required property var modelData
                widgetData: modelData
                outputName: win.outputName
                bounds: win.bounds
                siblings: win.items
                editing: win.editing
                onGuidesChanged: (gx, gy) => { win.guideX = gx; win.guideY = gy }
            }
        }

        AdaptiveContainer {
            visible: win.editing
            anchors { bottom: parent.bottom; bottomMargin: 28; horizontalCenter: parent.horizontalCenter }
            width: dockRow.implicitWidth + 24
            height: 38
            radius: 8
            fillMode: "solid"
            borderMode: "accent"
            z: 30

            RowLayout {
                id: dockRow
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["clock", "media", "notes", "telemetry", "calendar", "workspaces"]
                    delegate: Rectangle {
                        id: addBtn
                        required property string modelData
                        Layout.preferredWidth: addLbl.implicitWidth + 14; Layout.preferredHeight: 24; radius: 5
                        color: addMa.containsMouse ? Theme.elevated : Theme.surface
                        border.width: 1; border.color: addMa.containsMouse ? Theme.signal : Theme.hairline
                        Text { id: addLbl; anchors.centerIn: parent; text: "+ " + addBtn.modelData.toUpperCase(); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                        MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Add %1 widget").arg(addBtn.modelData); onClicked: WidgetLayoutService.add(win.outputName, addBtn.modelData, win.bounds) }
                    }
                }
                Rectangle {
                    Layout.preferredWidth: doneLbl.implicitWidth + 16; Layout.preferredHeight: 24; radius: 5
                    color: Theme.signal
                    Text { id: doneLbl; anchors.centerIn: parent; text: qsTr("DONE"); color: Theme.base; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Done editing widgets"); onClicked: WidgetLayoutService.editMode = false }
                }
            }
        }
    }
}

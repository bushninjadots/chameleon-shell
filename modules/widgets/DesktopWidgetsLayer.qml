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
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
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
        Region { readonly property var r: widgetRegion.wAt(8); x: r.x; y: r.y; width: r.w; height: r.h }
        Region { readonly property var r: widgetRegion.wAt(9); x: r.x; y: r.y; width: r.w; height: r.h }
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
            model: win.widgetIds
            delegate: WidgetFrame {
                required property var modelData
                widgetData: win.items.find(w => w.id === modelData) || ({ id: modelData, x: 0, y: 0, w: 0, h: 0 })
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
            width: dock.implicitWidth + 28
            height: dock.implicitHeight + 20
            radius: 10
            fillMode: inh("fill", "glass") === "none" ? "glass" : inh("fill", "glass")
            panelOpacity: inh("opacity", 0.86)
            borderMode: "hairline"
            z: 30

            Rectangle {
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10; topMargin: 1 }
                height: 1; color: Theme.glassSheenTop
            }

            ColumnLayout {
                id: dock
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: [["clock", "visualizer", "media", "notes", "telemetry", "herdr"],
                            ["calendar", "workspaces", "weather", "github", "sysactivity", "gitinfo"]]
                    delegate: RowLayout {
                        id: addRow
                        required property var modelData
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6
                        Repeater {
                            model: addRow.modelData
                            delegate: Rectangle {
                                id: addBtn
                                required property string modelData
                                Layout.preferredWidth: addLbl.implicitWidth + 14; Layout.preferredHeight: 24; radius: 5
                                color: addMa.containsMouse ? Theme.elevated : Theme.surface
                                border.width: 1; border.color: addMa.containsMouse ? Theme.signal : Theme.hairline
                                Text { id: addLbl; anchors.centerIn: parent; text: "+ " + (addBtn.modelData === "sysactivity" ? "ACTIVITY" : addBtn.modelData === "gitinfo" ? "GIT INFO" : addBtn.modelData.toUpperCase()); color: Theme.text; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                                MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Add %1 widget").arg(addBtn.modelData); onClicked: WidgetLayoutService.add(win.outputName, addBtn.modelData, win.bounds) }
                            }
                        }
                    }
                }
                RowLayout {
                    id: presetRow
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6
                    Rectangle {
                        visible: WidgetLayoutService.codingProfileActive
                        implicitWidth: profileLabel.implicitWidth + 14
                        implicitHeight: 22
                        radius: 11
                        color: Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12)
                        Text { id: profileLabel; anchors.centerIn: parent; text: qsTr("CODING PROFILE"); color: Theme.nominal; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                    }
                    Text { visible: !WidgetLayoutService.codingProfileActive; text: qsTr("LAYOUTS"); color: Theme.muted; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                    Repeater {
                        model: WidgetLayoutService.presets
                        delegate: Rectangle {
                            id: preBtn
                            required property string modelData
                            Layout.preferredWidth: preLbl.implicitWidth + 14; Layout.preferredHeight: 22; radius: 5
                            color: preMa.containsMouse ? Theme.elevated : Theme.base
                            border.width: 1; border.color: preMa.containsMouse ? Theme.signal : Theme.hairline
                            Text { id: preLbl; anchors.centerIn: parent; text: preBtn.modelData.toUpperCase(); color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                            MouseArea { id: preMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Apply %1 widget layout").arg(preBtn.modelData); onClicked: WidgetLayoutService.applyPreset(win.outputName, preBtn.modelData, win.bounds) }
                        }
                    }
                    Rectangle {
                        Layout.preferredWidth: clrLbl.implicitWidth + 14; Layout.preferredHeight: 22; radius: 5
                        color: clrMa.containsMouse ? Theme.elevated : Theme.base
                        border.width: 1; border.color: clrMa.containsMouse ? Theme.warning : Theme.hairline
                        Text { id: clrLbl; anchors.centerIn: parent; text: WidgetLayoutService.codingProfileActive ? qsTr("RESET") : qsTr("CLEAR"); color: clrMa.containsMouse ? Theme.warning : Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs }
                        MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: WidgetLayoutService.codingProfileActive ? qsTr("Reset coding widgets") : qsTr("Clear all widgets"); onClicked: WidgetLayoutService.clear(win.outputName) }
                    }
                    Rectangle {
                        Layout.preferredWidth: doneLbl.implicitWidth + 16; Layout.preferredHeight: 22; radius: 5
                        color: Theme.signal
                        Text { id: doneLbl; anchors.centerIn: parent; text: qsTr("DONE"); color: Theme.base; font.family: Theme.fontMono; font.pixelSize: Theme.sizeXs; font.weight: Font.Bold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Done editing widgets"); onClicked: WidgetLayoutService.editMode = false }
                    }
                }
            }
        }
    }
}

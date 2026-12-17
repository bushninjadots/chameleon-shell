pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "../../services/procs/ProcessParse.js" as PP

// TaskManagerDrawer — Refcounted Inkform task manager: live vitals, process filter/sort, SIGTERM & 2-step SIGKILL.
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: Ui.tasksOpen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-tasks"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    property int confirmPid: 0
    property string confirmIdentity: ""
    Timer { id: confirmTimer; interval: 3000; onTriggered: win.confirmPid = 0 }

    UsersDemand { service: ProcessService; active: win.visible }
    UsersDemand { service: SystemStats; active: win.visible }

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: Ui.tasksOpen = false
    }

    onVisibleChanged: {
        if (visible) {
            win.confirmPid = 0
            Qt.callLater(() => searchInput.forceActiveFocus())
        } else {
            ProcessService.query = ""
            win.confirmPid = 0
        }
    }

    component PillBtn: Rectangle {
        id: pb
        property string label: ""
        property bool active: false
        property color accent: Theme.signal
        signal triggered()
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) triggered()
        Keys.onReturnPressed: if (enabled) triggered()
        Keys.onEnterPressed: if (enabled) triggered()
        Keys.onSpacePressed: if (enabled) triggered()
        width: pbTxt.implicitWidth + 14; height: 24; radius: 5
        color: active ? Qt.rgba(accent.r, accent.g, accent.b, 0.22) : (pma.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68))
        border.width: 1; border.color: activeFocus ? Theme.signal : active ? accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, pma.containsMouse ? 0.32 : 0.14)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Text { id: pbTxt; anchors.centerIn: parent; text: pb.label; color: active ? accent : (pma.containsMouse ? Theme.text : Theme.textSecondary); font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs; weight: Font.Bold } }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { pb.forceActiveFocus(Qt.MouseFocusReason); pb.triggered() } }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.42)
        MouseArea { anchors.fill: parent; onClicked: Ui.tasksOpen = false }
    }

    FocusScope {
        id: rootScope
        anchors.centerIn: parent
        width: Math.min(680, win.width - 36)
        height: Math.min(560, win.height - 64)
        Keys.onEscapePressed: e => {
            if (searchInput.activeFocus && searchInput.text !== "") { ProcessService.query = ""; searchInput.text = "" }
            else Ui.tasksOpen = false
            e.accepted = true
        }

        AdaptiveContainer {
            id: card
            anchors.fill: parent
            fillMode: "glass"
            radius: 10
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: Math.max(0.94, Theme.glassFloor)
            borderMode: "hairline"

            Loader {
                anchors.fill: parent; z: -1
                Component.onCompleted: setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false, silkOpacity: 0.16, showAmbientOrb: false })
                onLoaded: if (item) item.shown = Qt.binding(() => win.visible)
            }
            PointerInkLayer { anchors.fill: parent; z: 40; active: win.visible }

            ColumnLayout {
                anchors { fill: parent; margins: 14 }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        width: 24; height: 24; radius: 6
                        color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                        border.width: 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
                        LineIcon { anchors.centerIn: parent; name: "cpu"; width: 12; height: 12; color: Theme.signal }
                    }
                    Text { text: qsTr("TASK MANAGER"); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeSm; weight: Font.Bold; letterSpacing: 0.7 } }
                    Text {
                        text: qsTr("CPU %1% · RAM %2/%3 GB%4")
                            .arg(Math.round(SystemStats.cpu * 100))
                            .arg(SystemStats.memUsedGiB.toFixed(1))
                            .arg(Math.round(SystemStats.memTotalGiB))
                            .arg(SystemStats.cpuTemp > 0 ? (" · " + Math.round(SystemStats.cpuTemp) + "°C") : "")
                        color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs }
                    }
                    Item { Layout.fillWidth: true }
                    PillBtn { label: qsTr("REFRESH"); onTriggered: ProcessService.refresh() }
                    PillBtn { label: qsTr("ESC"); onTriggered: Ui.tasksOpen = false }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 30; radius: 6
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.8)
                        border.width: 1; border.color: searchInput.activeFocus ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                        LineIcon {
                            id: sIcon
                            anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                            name: "lens"; width: 11; height: 11; color: searchInput.activeFocus ? Theme.signal : Theme.muted
                        }
                        TextInput {
                            id: searchInput
                            anchors { left: sIcon.right; leftMargin: 7; right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
                            clip: true
                            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                            font { family: Theme.font; pixelSize: Theme.sizeSm }
                            text: ProcessService.query
                            onTextEdited: ProcessService.query = text
                            Text { visible: searchInput.text.length === 0; text: qsTr("Filter process name, command or PID…"); color: Theme.muted; font: searchInput.font }
                        }
                    }
                    Repeater {
                        model: [{ k: "cpu", t: "CPU" }, { k: "mem", t: "RAM" }, { k: "name", t: "NAME" }, { k: "pid", t: "PID" }]
                        delegate: PillBtn {
                            required property var modelData
                            label: modelData.t
                            active: ProcessService.sortBy === modelData.k
                            onTriggered: ProcessService.sortBy = modelData.k
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 8; spacing: 8
                    Text { Layout.fillWidth: true; text: qsTr("PROCESS"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                    Text { Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight; text: qsTr("PID"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                    Text { Layout.preferredWidth: 48; horizontalAlignment: Text.AlignRight; text: qsTr("CPU"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                    Text { Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; text: qsTr("MEM"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs; weight: Font.Bold } }
                    Item { Layout.preferredWidth: 118 }
                }

                ListView {
                    id: procList
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    model: ProcessService.filtered
                    Accessible.role: Accessible.List
                    Accessible.name: qsTr("Running processes")

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        readonly property var appEntry: AppCatalog.entryForClass(modelData.comm)
                        readonly property bool armedKill: win.confirmPid === modelData.pid && win.confirmIdentity === modelData.identity
                        readonly property bool killable: ProcessService.snapshotValid && !ProcessService.signalBusy && Boolean(modelData.identity) && PP.canKill(modelData.pid, ProcessService.selfPid)
                        width: procList.width; height: 36; radius: 6
                        color: rowMa.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.84) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5)
                        border.width: 1; border.color: armedKill ? Theme.warning : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, rowMa.containsMouse ? 0.22 : 0.1)
                        InkPointerReaction { radius: parent.radius; showRail: false }
                        MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 8
                            AppIcon { size: 16; entry: rowItem.appEntry }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: rowItem.modelData.comm; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeSm; weight: Font.Bold } }
                                Text { Layout.fillWidth: true; elide: Text.ElideMiddle; text: rowItem.modelData.cmdline; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeXs } }
                            }
                            Text { Layout.preferredWidth: 52; horizontalAlignment: Text.AlignRight; text: String(rowItem.modelData.pid); color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs } }
                            Text {
                                Layout.preferredWidth: 48; horizontalAlignment: Text.AlignRight
                                text: rowItem.modelData.cpu.toFixed(1) + "%"
                                color: rowItem.modelData.cpu >= 25 ? Theme.signal : Theme.text
                                font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs; weight: Font.Bold }
                            }
                            Text { Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; text: PP.formatMiB(rowItem.modelData.rssMiB); color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeXs } }
                            PillBtn {
                                label: qsTr("END"); enabled: rowItem.killable; opacity: rowItem.killable ? 1 : 0.35
                                onTriggered: ProcessService.terminate(rowItem.modelData.pid, rowItem.modelData.comm, rowItem.modelData.identity)
                            }
                            PillBtn {
                                label: rowItem.armedKill ? qsTr("[!] SURE") : qsTr("KILL")
                                active: rowItem.armedKill
                                accent: Theme.warning
                                enabled: rowItem.killable; opacity: rowItem.killable ? 1 : 0.35
                                onTriggered: {
                                    if (rowItem.armedKill) { win.confirmPid = 0; confirmTimer.stop(); ProcessService.forceKill(rowItem.modelData.pid, rowItem.modelData.comm, rowItem.modelData.identity) }
                                    else { win.confirmPid = rowItem.modelData.pid; win.confirmIdentity = rowItem.modelData.identity; confirmTimer.restart() }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: (ProcessService.errorMsg || ProcessService.listError) ? ("[!] " + (ProcessService.errorMsg || ProcessService.listError)) : (ProcessService.statusMsg || qsTr("%1 processes shown · click END (SIGTERM) or double-click KILL (SIGKILL)").arg(ProcessService.filtered.length))
                        color: (ProcessService.errorMsg || ProcessService.listError) ? Theme.warning : (ProcessService.statusMsg ? Theme.nominal : Theme.muted)
                        font { family: Theme.font; pixelSize: Theme.sizeXs; weight: (ProcessService.errorMsg || ProcessService.listError) ? Font.Bold : Font.Normal }
                    }
                }
            }
        }
    }
}

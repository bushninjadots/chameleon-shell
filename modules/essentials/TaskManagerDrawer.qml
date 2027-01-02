pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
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

    readonly property int colPid: 60
    readonly property int colCpu: 54
    readonly property int colMem: 68
    readonly property int colAct: 96

    // the rows as a ListModel kept in step with ProcessService.filtered by position: changed rows are set in place,
    // so the view never resets (a new JS array every refresh rebuilt every delegate and jumped the scroll)
    ListModel { id: rows }
    function syncRows() {
        const src = ProcessService.filtered
        let made = 0
        for (let i = 0; i < src.length; i++) {
            const p = src[i]
            const r = { pid: p.pid, identity: p.identity, name: p.comm, cmdline: p.cmdline, cpu: p.cpu, rssMiB: p.rssMiB, critical: p.critical === true }
            if (i >= rows.count) {
                // the rows you see come a few a frame: all at once they hold everything up while the window opens
                if (rows.count < 24 && ++made > 4) { more.restart(); return }
                rows.append(r); continue
            }
            const o = rows.get(i)
            if (o.pid !== r.pid || o.identity !== r.identity || o.cpu !== r.cpu || o.rssMiB !== r.rssMiB || o.name !== r.name || o.cmdline !== r.cmdline || o.critical !== r.critical) rows.set(i, r)
        }
        if (rows.count > src.length) rows.remove(src.length, rows.count - src.length)
    }
    Timer { id: more; interval: 16; onTriggered: win.syncRows() }
    Connections { target: ProcessService; function onFilteredChanged() { win.syncRows() } }
    Component.onCompleted: syncRows()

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
        property string label: ""; property string of: ""      // of: the process, for a screen reader
        property bool active: false
        property color accent: Theme.signal
        signal triggered()
        activeFocusOnTab: enabled
        Accessible.role: Accessible.Button
        Accessible.name: of ? label + " " + of : label
        Accessible.onPressAction: if (enabled) triggered()
        Keys.onReturnPressed: if (enabled) triggered()
        Keys.onEnterPressed: if (enabled) triggered()
        Keys.onSpacePressed: if (enabled) triggered()
        width: pbTxt.implicitWidth + 14; height: 24; radius: Theme.corner(5)
        color: active ? Qt.rgba(accent.r, accent.g, accent.b, 0.22) : (pma.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.68))
        border.width: 1; border.color: activeFocus ? Theme.signal : active ? accent : Theme.outlineOf(Theme.text, pma.containsMouse ? 0.32 : 0.14)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Text { id: pbTxt; anchors.centerIn: parent; text: pb.label; color: active ? Theme.onTint(accent, 0.22) : (pma.containsMouse ? Theme.text : Theme.textSecondary); font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: Font.Bold } }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { pb.forceActiveFocus(Qt.MouseFocusReason); pb.triggered() } }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.42)
        MouseArea { anchors.fill: parent; Accessible.ignored: true; onClicked: Ui.tasksOpen = false }
    }

    PanelShadows { z: 0 }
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
            id: card; casts: true
            anchors.fill: parent
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.86)
            borderMode: "hairline"

            Loader {
                anchors.fill: parent; z: -1
                Component.onCompleted: setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false, silkOpacity: 0.16, showAmbientOrb: false })
                onLoaded: if (item) item.shown = Qt.binding(() => win.visible)
            }
            PointerInkLayer { anchors.fill: parent; z: 40; active: win.visible }

            ColumnLayout {
                anchors { fill: parent; margins: 12 }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        width: 24; height: 24; radius: Theme.corner(6)
                        color: Qt.rgba(Theme.decor.r, Theme.decor.g, Theme.decor.b, 0.12)
                        border.width: 1; border.color: Theme.outlineOf(Theme.decor, 0.4)
                        LineIcon { anchors.centerIn: parent; name: "cpu"; width: 12; height: 12; color: Theme.text }
                    }
                    Text { text: qsTr("Task manager"); color: Theme.text; font { family: Theme.fontDisplay; features: Theme.fontFeatures; pixelSize: Theme.sizeTitle; weight: Font.Bold } }
                    Text {
                        text: qsTr("CPU %1% · Memory %2 of %3 GB%4")
                            .arg(Math.round(SystemStats.cpu * 100))
                            .arg(SystemStats.memUsedGiB.toFixed(1))
                            .arg(Math.round(SystemStats.memTotalGiB))
                            .arg(SystemStats.cpuTemp > 0 ? (" · " + Math.round(SystemStats.cpuTemp) + "°C") : "")
                        color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead }
                    }
                    Item { Layout.fillWidth: true }
                    Text { text: qsTr("Every %1 s").arg(ProcessService.intervalSec.replace(/\.0$/, "")); color: Theme.muted; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                    CloseButton { onActivated: Ui.tasksOpen = false }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 6
                    Rectangle {
                        Layout.fillWidth: true; height: 30; radius: Theme.corner(6)
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.8)
                        border.width: 1; border.color: searchInput.activeFocus ? Theme.signal : Theme.outlineOf(Theme.text, 0.16)
                        LineIcon {
                            id: sIcon
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            name: "lens"; width: 11; height: 11; color: searchInput.activeFocus ? Theme.signal : Theme.muted
                        }
                        TextInput {
                            id: searchInput
                            anchors { left: sIcon.right; leftMargin: 6; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            clip: true
                            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                            font { family: Theme.font; pixelSize: Theme.sizeRead }
                            text: ProcessService.query
                            onTextEdited: ProcessService.query = text
                            Text { visible: searchInput.text.length === 0; text: qsTr("Filter process name, command or PID…"); color: Theme.muted; font: searchInput.font }
                        }
                    }
                    Repeater {
                        model: [{ k: "cpu", t: "CPU" }, { k: "mem", t: qsTr("Memory") }, { k: "name", t: qsTr("Name") }, { k: "pid", t: "PID" }]
                        delegate: PillBtn {
                            required property var modelData
                            label: modelData.t
                            active: ProcessService.sortBy === modelData.k
                            onTriggered: ProcessService.sortBy = modelData.k
                        }
                    }
                }

                // one set of column widths for the heading and the rows (win.colPid / colCpu / colMem / colAct)
                RowLayout {
                    Layout.fillWidth: true; Layout.leftMargin: 8; Layout.rightMargin: 8 + (procList.contentHeight > procList.height ? 6 : 0); spacing: 8
                    Item { Layout.preferredWidth: 18 }
                    Text { Layout.fillWidth: true; text: qsTr("Process"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Text { Layout.preferredWidth: win.colPid; horizontalAlignment: Text.AlignRight; text: qsTr("PID"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Text { Layout.preferredWidth: win.colCpu; horizontalAlignment: Text.AlignRight; text: qsTr("CPU"); color: ProcessService.sortBy === "cpu" ? Theme.text : Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Text { Layout.preferredWidth: win.colMem; horizontalAlignment: Text.AlignRight; text: qsTr("Memory"); color: ProcessService.sortBy === "mem" ? Theme.text : Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Item { Layout.preferredWidth: win.colAct }
                }

                ListView {
                    id: procList
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    model: rows                 // updated in place (win.syncRows): scroll and hover survive each refresh
                    reuseItems: true
                    Accessible.role: Accessible.List
                    Accessible.name: qsTr("Running processes")
                    ScrollIndicator.vertical: ScrollIndicator { }

                    delegate: Rectangle {
                        id: rowItem
                        required property int pid
                        required property string identity
                        required property string name
                        required property string cmdline
                        required property real cpu
                        required property real rssMiB
                        required property bool critical
                        readonly property var appEntry: AppCatalog.entryForClass(name)
                        readonly property bool armedKill: win.confirmPid === pid && win.confirmIdentity === identity
                        readonly property bool killable: !critical && ProcessService.snapshotValid && !ProcessService.signalBusy && identity !== "" && PP.canKill(pid, ProcessService.selfPid)
                        readonly property bool hot: cpu >= 10
                        width: procList.width - (procList.contentHeight > procList.height ? 6 : 0); height: 36; radius: Theme.corner(6)
                        color: rowMa.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.84) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.5)
                        border.width: 1; border.color: armedKill ? Theme.warning : Theme.outlineOf(Theme.text, rowMa.containsMouse ? 0.22 : 0.1)
                        InkPointerReaction { radius: parent.radius; showRail: false }
                        MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                            spacing: 8
                            Item {
                                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                                AppIcon { anchors.centerIn: parent; size: 16; entry: rowItem.appEntry; visible: rowItem.appEntry !== null }
                                Rectangle {     // no desktop entry: a monogram instead of the generic grid glyph
                                    anchors.centerIn: parent; width: 16; height: 16; radius: Theme.corner(4)
                                    visible: rowItem.appEntry === null
                                    color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.07)
                                    border.width: 1; border.color: Theme.outlineOf(Theme.text, 0.14)
                                    Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: rowItem.name.replace(/^[^A-Za-z0-9]+/, "").charAt(0).toUpperCase(); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 0
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: rowItem.name; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                                Text { Layout.fillWidth: true; elide: Text.ElideMiddle; textFormat: Text.PlainText; text: rowItem.cmdline; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                            }
                            Text { Layout.preferredWidth: win.colPid; horizontalAlignment: Text.AlignRight; text: String(rowItem.pid); color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                            Text {
                                Layout.preferredWidth: win.colCpu; horizontalAlignment: Text.AlignRight
                                text: rowItem.cpu.toFixed(1) + "%"
                                color: rowItem.hot ? Theme.text : Theme.textSecondary
                                font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: rowItem.hot ? Font.Black : Font.Bold }
                            }
                            Text { Layout.preferredWidth: win.colMem; horizontalAlignment: Text.AlignRight; text: PP.formatMiB(rowItem.rssMiB); color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                            Row {
                                Layout.preferredWidth: win.colAct; layoutDirection: Qt.RightToLeft; spacing: 6
                                Text {      // the compositor, the user session: ending them logs you out
                                    visible: rowItem.critical; anchors.verticalCenter: parent.verticalCenter
                                    text: qsTr("Session"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold }
                                }
                                PillBtn {
                                    visible: !rowItem.critical
                                    of: rowItem.name; label: rowItem.armedKill ? qsTr("[!] Sure") : qsTr("Kill")
                                    active: rowItem.armedKill
                                    accent: Theme.warning
                                    enabled: rowItem.killable; opacity: rowItem.killable ? 1 : 0.35
                                    onTriggered: {
                                        if (rowItem.armedKill) { win.confirmPid = 0; confirmTimer.stop(); ProcessService.forceKill(rowItem.pid, rowItem.name, rowItem.identity) }
                                        else { win.confirmPid = rowItem.pid; win.confirmIdentity = rowItem.identity; confirmTimer.restart() }
                                    }
                                }
                                PillBtn {
                                    visible: !rowItem.critical
                                    of: rowItem.name; label: qsTr("End"); enabled: rowItem.killable; opacity: rowItem.killable ? 1 : 0.35
                                    onTriggered: ProcessService.terminate(rowItem.pid, rowItem.name, rowItem.identity)
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: (ProcessService.errorMsg || ProcessService.listError) ? ("[!] " + (ProcessService.errorMsg || ProcessService.listError)) : (ProcessService.statusMsg || qsTr("%1 processes · CPU is a share of the whole machine · End asks to quit, Kill twice forces").arg(ProcessService.filtered.length))
                        color: (ProcessService.errorMsg || ProcessService.listError) ? Theme.warning : (ProcessService.statusMsg ? Theme.nominal : Theme.muted)
                        font { family: Theme.font; pixelSize: Theme.sizeRead; weight: (ProcessService.errorMsg || ProcessService.listError) ? Font.Bold : Font.Normal }
                    }
                }
            }
        }
    }
}

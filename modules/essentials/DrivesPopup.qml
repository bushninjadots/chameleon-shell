pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// DrivesPopup — Inkform smoked-glass removable & USB drive manager (mount / open / unmount / safe eject).
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: Ui.drivesOpen
    anchors { top: true; right: true }
    margins { top: Ui.panelTop - room; right: Ui.panelInset - room }   // the layer already starts below the bar's reserved strip
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: 420 + 2 * room
    implicitHeight: Math.min(540, Math.max(180, Math.ceil(rootCol.implicitHeight + 24))) + 2 * room
    mask: Region { item: rootScope }
    CornerClaim { name: "drives"; active: win.visible; screen: win.screen; x1: win.screen ? win.screen.width - Ui.panelInset - 420 : 0; x2: x1 + 420 }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-drives"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: Ui.drivesOpen = false
    }

    onVisibleChanged: if (visible) { DriveService.clearError(); DriveService.refresh(); Qt.callLater(() => rootScope.forceActiveFocus()) }

    component ChipBtn: Rectangle {
        id: btn
        property string label: ""
        property string icon: ""
        property color tone: Theme.text
        property bool primary: false
        property bool disabled: false
        signal triggered()
        width: btnRow.implicitWidth + 16; height: 26; radius: Theme.corner(6)
        opacity: disabled ? 0.45 : 1
        color: primary
            ? (ma.containsMouse ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22))
            : (ma.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
        border.width: 1; border.color: primary ? Theme.signal : Theme.outlineOf(Theme.text, ma.containsMouse ? 0.34 : 0.14)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Row {
            id: btnRow; anchors.centerIn: parent; spacing: 4
            LineIcon { visible: btn.icon !== ""; name: btn.icon; width: 11; height: 11; anchors.verticalCenter: parent.verticalCenter; color: btn.primary && ma.containsMouse ? Theme.base : btn.tone }
            Text { text: btn.label; anchors.verticalCenter: parent.verticalCenter; color: btn.primary && ma.containsMouse ? Theme.base : btn.tone; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: Font.Bold } }
        }
        MouseArea {
            id: ma; anchors.fill: parent; enabled: !btn.disabled; hoverEnabled: true; cursorShape: btn.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
            Accessible.role: Accessible.Button; Accessible.name: btn.label
            onClicked: btn.triggered()
        }
    }

    PanelShadows {}
    FocusScope {
        id: rootScope
        anchors { fill: parent; margins: win.room }
        Keys.onEscapePressed: e => { Ui.drivesOpen = false; e.accepted = true }

        AdaptiveContainer {
            casts: true
            id: card
            anchors.fill: parent
            contrastZone: "tr"
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.86)
            borderMode: "hairline"

            Loader {
                id: backdrop
                anchors.fill: parent
                z: -1
                Component.onCompleted: setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false, silkOpacity: 0.18, showAmbientOrb: false })
                onLoaded: if (item) item.shown = Qt.binding(() => win.visible)
            }
            PointerInkLayer { anchors.fill: parent; z: 40; active: win.visible }

            ColumnLayout {
                id: rootCol
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 }
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Rectangle {
                        width: 24; height: 24; radius: Theme.corner(6)
                        color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.16)
                        border.width: 1; border.color: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45)
                        LineIcon { anchors.centerIn: parent; name: "usb"; width: 12; height: 12; color: Theme.signal }
                    }
                    Text {
                        text: qsTr("Removable drives")
                        color: Theme.text; font { family: Theme.fontDisplay; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.7 }
                    }
                    Text {
                        text: DriveService.count > 0 ? (DriveService.count + " " + qsTr("Detected")) : ""
                        color: Theme.muted; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead }
                    }
                    Item { Layout.fillWidth: true }
                    ChipBtn { label: qsTr("Refresh"); onTriggered: DriveService.refresh() }
                    ChipBtn { icon: "close"; label: qsTr("ESC"); onTriggered: Ui.drivesOpen = false }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) }

                Rectangle {
                    visible: DriveService.errorText !== ""
                    Layout.fillWidth: true; Layout.preferredHeight: errCol.implicitHeight + 12; radius: Theme.corner(6)
                    color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.12)
                    border.width: 1; border.color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.55)
                    ColumnLayout {
                        id: errCol; anchors { fill: parent; margins: 6 } spacing: 4
                        HazardBar { Layout.fillWidth: true; height: 6; variant: "warning"; opacity: 0.7 }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: "[!] " + DriveService.errorText; color: Theme.warning; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    }
                }

                Item {
                    visible: DriveService.count === 0
                    Layout.fillWidth: true; Layout.preferredHeight: 92
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        LineIcon { anchors.horizontalCenter: parent.horizontalCenter; name: "usb"; width: 20; height: 20; color: Theme.muted }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("No removable drives connected"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: qsTr("Plug in a USB drive or SD card to mount & eject here"); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                    }
                }

                Repeater {
                    model: DriveService.drives
                    delegate: Rectangle {
                        id: rowCard
                        required property var modelData
                        readonly property bool busy: DriveService.busyDev === modelData.devPath
                        Layout.fillWidth: true; Layout.preferredHeight: rowCol.implicitHeight + 16; radius: Theme.corner(8)
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.62)
                        border.width: 1; border.color: modelData.mounted ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.35) : Theme.outlineOf(Theme.text, 0.14)
                        InkPointerReaction { radius: parent.radius }

                        ColumnLayout {
                            id: rowCol; anchors { fill: parent; margins: 8 } spacing: 6
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle { width: 8; height: 8; radius: 4; color: modelData.mounted ? Theme.nominal : Theme.muted }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: modelData.label; color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeMd; weight: Font.Bold } }
                                Text { textFormat: Text.PlainText; text: modelData.fstype + " · " + modelData.sizeText; color: Theme.textSecondary; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                            }
                            Text {
                                Layout.fillWidth: true; elide: Text.ElideMiddle
                                textFormat: Text.PlainText
                                text: modelData.mounted ? modelData.mountPoint : (modelData.devPath + (modelData.model ? " · " + modelData.model : ""))
                                color: modelData.mounted ? Theme.nominal : Theme.muted
                                font { family: Theme.font; pixelSize: Theme.sizeRead }
                            }
                            RowLayout {
                                Layout.fillWidth: true; spacing: 6
                                Text { visible: rowCard.busy; text: qsTr("Working…"); color: Theme.signal; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                                Item { Layout.fillWidth: true }
                                ChipBtn { visible: !modelData.mounted; primary: true; disabled: rowCard.busy; label: qsTr("Mount"); onTriggered: DriveService.mount(modelData.devPath, false) }
                                ChipBtn { visible: modelData.mounted; primary: true; disabled: rowCard.busy; label: qsTr("Open"); onTriggered: DriveService.open(modelData.mountPoint) }
                                ChipBtn { visible: modelData.mounted; disabled: rowCard.busy; label: qsTr("Unmount"); onTriggered: DriveService.unmount(modelData.devPath) }
                                ChipBtn { disabled: rowCard.busy; icon: "eject"; label: qsTr("Eject"); tone: Theme.warning; onTriggered: DriveService.eject(modelData.devPath, modelData.parentDev) }
                            }
                        }
                    }
                }
            }
        }
    }
}

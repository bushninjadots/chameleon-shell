pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components

// DisplayPopup — Super+P Inkform multi-monitor switcher (Extend / Mirror / Internal / External + mode/Hz/scale + 10s auto-revert).
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: Ui.displaysOpen
    anchors { top: true; right: true }
    margins { top: Ui.panelTop - room; right: Ui.panelInset - room }   // the layer already starts below the bar's reserved strip
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: 500 + 2 * room
    implicitHeight: Math.min(620, Math.max(220, Math.ceil(rootCol.implicitHeight + 24))) + 2 * room
    mask: Region { item: rootScope }
    CornerClaim { name: "displays"; active: win.visible; screen: win.screen; x1: win.screen ? win.screen.width - Ui.panelInset - 500 : 0; x2: x1 + 500 }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-displays"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: Ui.displaysOpen = false
    }

    onVisibleChanged: if (visible) { DisplayService.clearError(); DisplayService.refresh(); Qt.callLater(() => rootScope.forceActiveFocus()) }

    component ChipBtn: Rectangle {
        id: cb
        property string label: ""
        property bool active: false
        property bool disabled: false
        property color accent: Theme.signal
        signal triggered()
        width: Math.max(44, cbTxt.implicitWidth + 14); height: 24; radius: Theme.corner(5)
        opacity: disabled ? 0.4 : 1
        color: active ? Qt.rgba(accent.r, accent.g, accent.b, 0.22) : (cma.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
        border.width: 1; border.color: active ? accent : Theme.outlineOf(Theme.text, cma.containsMouse ? 0.3 : 0.14)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Text { id: cbTxt; anchors.centerIn: parent; text: cb.label; color: active ? accent : (cma.containsMouse ? Theme.text : Theme.textSecondary); font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: Font.Bold } }
        MouseArea { id: cma; anchors.fill: parent; enabled: !cb.disabled; hoverEnabled: true; cursorShape: cb.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: cb.label; onClicked: cb.triggered() }
    }

    PanelShadows {}
    FocusScope {
        id: rootScope
        anchors { fill: parent; margins: win.room }
        Keys.onEscapePressed: e => { Ui.displaysOpen = false; e.accepted = true }

        AdaptiveContainer {
            casts: true
            anchors.fill: parent
            contrastZone: "tr"
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.86)
            borderMode: DisplayService.revertActive ? "accent" : "hairline"

            Loader {
                anchors.fill: parent; z: -1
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
                        LineIcon { anchors.centerIn: parent; name: "monitor"; width: 12; height: 12; color: Theme.signal }
                    }
                    Text { text: qsTr("Displays"); color: Theme.text; font { family: Theme.fontDisplay; features: Theme.fontFeatures; pixelSize: Theme.sizeTitle; weight: Font.Bold } }
                    Text { text: DisplayService.activeCount + " / " + DisplayService.count + " " + qsTr("active"); color: Theme.muted; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                    Item { Layout.fillWidth: true }
                    ChipBtn { label: qsTr("Refresh"); onTriggered: DisplayService.refresh() }
                    CloseButton { onActivated: Ui.displaysOpen = false }
                }

                GridLayout {
                    Layout.fillWidth: true; columns: 4; columnSpacing: 6; rowSpacing: 6
                    readonly property bool hasExt: (DisplayService.monitors || []).some(m => !m.isInternal)
                    readonly property bool hasInt: (DisplayService.monitors || []).some(m => m.isInternal)
                    Repeater {
                        model: [
                            { k: "extend", t: qsTr("Extend"), en: true },
                            { k: "mirror", t: qsTr("Mirror"), en: DisplayService.count >= 2 },
                            { k: "internal", t: qsTr("Internal"), en: parent.hasInt && DisplayService.count >= 2 },
                            { k: "external", t: qsTr("External"), en: parent.hasExt }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true; height: 30; radius: Theme.corner(6)
                            opacity: modelData.en ? 1 : 0.38
                            color: pma.containsMouse && modelData.en ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.74)
                            border.width: 1; border.color: pma.containsMouse && modelData.en ? Theme.signal : Theme.outlineOf(Theme.text, 0.16)
                            InkPointerReaction { radius: parent.radius; showRail: false }
                            Text { anchors.centerIn: parent; text: modelData.t; color: pma.containsMouse && modelData.en ? Theme.signalInk : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                            MouseArea { id: pma; anchors.fill: parent; enabled: modelData.en && !DisplayService.busy; hoverEnabled: true; cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor; Accessible.role: Accessible.Button; Accessible.name: modelData.t; onClicked: DisplayService.applyPreset(modelData.k) }
                        }
                    }
                }

                Rectangle {
                    visible: DisplayService.errorMsg !== ""
                    Layout.fillWidth: true; height: 28; radius: Theme.corner(6)
                    color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.14)
                    border.width: 1; border.color: Theme.warning
                    Text { anchors { fill: parent; leftMargin: 8; rightMargin: 8 } verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat: Text.PlainText; text: "[!] " + DisplayService.errorMsg; color: Theme.warning; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                }

                Repeater {
                    model: DisplayService.monitors
                    delegate: Rectangle {
                        id: monCard
                        required property var modelData
                        Layout.fillWidth: true; Layout.preferredHeight: monCol.implicitHeight + 16; radius: Theme.corner(8)
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.62)
                        border.width: 1; border.color: modelData.focused ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.45) : Theme.outlineOf(Theme.text, 0.14)

                        ColumnLayout {
                            id: monCol; anchors { fill: parent; margins: 8 } spacing: 6
                            RowLayout {
                                Layout.fillWidth: true; spacing: 8
                                Rectangle { width: 8; height: 8; radius: 4; color: monCard.modelData.disabled ? Theme.muted : (monCard.modelData.focused ? Theme.signal : Theme.nominal) }
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 1
                                    Text { textFormat: Text.PlainText; text: monCard.modelData.name + (monCard.modelData.isInternal ? qsTr(" · Built-in") : qsTr(" · External")); color: Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                                    Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: monCard.modelData.model; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                                }
                                ChipBtn {
                                    label: monCard.modelData.disabled ? qsTr("Off") : qsTr("On")
                                    active: !monCard.modelData.disabled
                                    accent: Theme.nominal
                                    disabled: !monCard.modelData.disabled && DisplayService.activeCount <= 1
                                    onTriggered: DisplayService.applyMonitor(monCard.modelData.name, monCard.modelData.currentSpec, monCard.modelData.scale, monCard.modelData.disabled)
                                }
                            }

                            Flow {
                                visible: !monCard.modelData.disabled
                                Layout.fillWidth: true; spacing: 4
                                Repeater {
                                    model: monCard.modelData.modes || []
                                    delegate: ChipBtn {
                                        required property var modelData
                                        readonly property bool isCur: Math.round(monCard.modelData.refreshRate) === Math.round(modelData.hz) && monCard.modelData.width === modelData.w && monCard.modelData.height === modelData.h
                                        label: modelData.label
                                        active: isCur
                                        onTriggered: DisplayService.applyMonitor(monCard.modelData.name, modelData.spec, monCard.modelData.scale, true)
                                    }
                                }
                            }

                            RowLayout {
                                visible: !monCard.modelData.disabled
                                Layout.fillWidth: true; spacing: 4
                                Text { text: qsTr("Scale"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                                Repeater {
                                    model: [1.0, 1.25, 1.5, 2.0]
                                    delegate: ChipBtn {
                                        required property real modelData
                                        label: modelData.toFixed(modelData % 1 === 0 ? 1 : 2) + "x"
                                        active: Math.abs(monCard.modelData.scale - modelData) < 0.05
                                        onTriggered: DisplayService.applyMonitor(monCard.modelData.name, monCard.modelData.currentSpec, modelData, true)
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: DisplayService.revertActive
                    Layout.fillWidth: true; Layout.preferredHeight: revCol.implicitHeight + 12; radius: Theme.corner(7)
                    color: Qt.rgba(Theme.warning.r, Theme.warning.g, Theme.warning.b, 0.14)
                    border.width: 1; border.color: Theme.warning
                    ColumnLayout {
                        id: revCol; anchors { fill: parent; margins: 6 } spacing: 6
                        HazardBar { Layout.fillWidth: true; height: 5; variant: "warning"; opacity: 0.75 }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { Layout.fillWidth: true; text: qsTr("[!] AUTO-REVERT IN %1s").arg(DisplayService.revertSeconds); color: Theme.warning; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                            ChipBtn { label: qsTr("Keep"); active: true; accent: Theme.signal; onTriggered: DisplayService.keepChanges() }
                            ChipBtn { label: qsTr("Revert"); onTriggered: DisplayService.revertNow() }
                        }
                    }
                }
            }
        }
    }
}

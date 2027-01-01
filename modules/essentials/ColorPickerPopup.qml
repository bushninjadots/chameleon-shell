pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "ColorMath.js" as CM

// ColorPickerPopup — Smoked-glass swatch inspector (HEX / RGB / HSL / OKLCH copy + 12-swatch history).
PanelWindow {
    id: win

    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: Ui.colorPickerOpen
    anchors { top: true; right: true }
    margins { top: Ui.panelTop - room; right: Ui.panelInset - room }   // the layer already starts below the bar's reserved strip
    readonly property real room: Shadows.room      // around the panel, for its shadow
    implicitWidth: 376 + 2 * room
    implicitHeight: Math.min(540, Math.max(240, Math.ceil(rootCol.implicitHeight + 24))) + 2 * room
    mask: Region { item: rootScope }
    CornerClaim { name: "color"; active: win.visible; screen: win.screen; x1: win.screen ? win.screen.width - Ui.panelInset - 376 : 0; x2: x1 + 376 }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-colorpicker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    readonly property var fmt: CM.toFormats(ColorPickService.activeHex)

    HyprlandFocusGrab {
        windows: [win]
        active: win.visible
        onCleared: Ui.colorPickerOpen = false
    }

    onVisibleChanged: if (visible) Qt.callLater(() => rootScope.forceActiveFocus())

    component PillBtn: Rectangle {
        id: pb
        property string label: ""
        property bool primary: false
        signal triggered()
        width: pbTxt.implicitWidth + 14; height: 24; radius: Theme.corner(5)
        color: primary ? (pma.containsMouse ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22))
                       : (pma.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72))
        border.width: 1; border.color: primary ? Theme.signal : Theme.outlineOf(Theme.text, 0.16)
        InkPointerReaction { radius: parent.radius; showRail: false }
        Text { id: pbTxt; anchors.centerIn: parent; text: pb.label; color: primary && pma.containsMouse ? Theme.base : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
        MouseArea { id: pma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: pb.label; onClicked: pb.triggered() }
    }

    PanelShadows {}
    FocusScope {
        id: rootScope
        anchors { fill: parent; margins: win.room }
        Keys.onEscapePressed: e => { Ui.colorPickerOpen = false; e.accepted = true }

        AdaptiveContainer {
            casts: true
            anchors.fill: parent
            contrastZone: "tr"
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.86)
            borderMode: "hairline"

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
                        LineIcon { anchors.centerIn: parent; name: "eyedropper"; width: 12; height: 12; color: Theme.signal }
                    }
                    Text { text: qsTr("Color picker"); color: Theme.text; font { family: Theme.fontDisplay; pixelSize: Theme.sizeRead; weight: Font.Bold; letterSpacing: 0.7 } }
                    Text { visible: ColorPickService.copiedLabel !== ""; text: ColorPickService.copiedLabel; color: Theme.nominal; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Item { Layout.fillWidth: true }
                    PillBtn { label: qsTr("Pick new"); primary: true; onTriggered: { Ui.colorPickerOpen = false; Qt.callLater(() => ColorPickService.pick()) } }
                    PillBtn { label: qsTr("ESC"); onTriggered: Ui.colorPickerOpen = false }
                }

                Rectangle {
                    visible: win.fmt !== null
                    Layout.fillWidth: true; height: 56; radius: Theme.corner(8)
                    color: win.fmt ? Qt.rgba(win.fmt.r / 255.0, win.fmt.g / 255.0, win.fmt.b / 255.0, 1.0) : Theme.surface
                    border.width: 1; border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.24)
                    Text {
                        anchors.centerIn: parent
                        text: win.fmt ? win.fmt.hex : ""
                        color: (win.fmt && win.fmt.darkText) ? Theme.base : Theme.text
                        font { family: Theme.fontDisplay; features: Theme.fontFeatures; pixelSize: Theme.sizeLg; weight: Font.Bold; letterSpacing: 1.0 }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Copy %1").arg(win.fmt ? win.fmt.hex : ""); Accessible.onPressAction: clicked(null); onClicked: if (win.fmt) ColorPickService.copyValue(win.fmt.hex, "HEX") }
                }

                Item {
                    visible: win.fmt === null
                    Layout.fillWidth: true; Layout.preferredHeight: 68
                    Text { anchors.centerIn: parent; text: qsTr("Click Pick new to sample a screen pixel"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                }

                Repeater {
                    model: win.fmt ? [
                        { k: "HEX", v: win.fmt.hex },
                        { k: "RGB", v: win.fmt.rgb },
                        { k: "HSL", v: win.fmt.hsl },
                        { k: "OKLCH", v: win.fmt.oklch }
                    ] : []
                    delegate: Rectangle {
                        id: fmtRow
                        required property var modelData
                        Layout.fillWidth: true; height: 30; radius: Theme.corner(6)
                        color: fma.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.88) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.56)
                        border.width: 1; border.color: Theme.outlineOf(Theme.text, fma.containsMouse ? 0.28 : 0.12)
                        InkPointerReaction { radius: parent.radius; showRail: false }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 8
                            Text { Layout.preferredWidth: 48; text: fmtRow.modelData.k; color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: fmtRow.modelData.v; color: Theme.text; font { family: Theme.font; features: Theme.fontFeatures; pixelSize: Theme.sizeRead } }
                            Text { text: qsTr("Copy"); color: fma.containsMouse ? Theme.signal : Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                        }
                        MouseArea { id: fma; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Copy %1 %2").arg(fmtRow.modelData.k).arg(fmtRow.modelData.v); Accessible.onPressAction: clicked(null); onClicked: ColorPickService.copyValue(fmtRow.modelData.v, fmtRow.modelData.k) }
                    }
                }

                RowLayout {
                    visible: ColorPickService.history.length > 0
                    Layout.fillWidth: true
                    Text { text: qsTr("Recent swatches"); color: Theme.muted; font { family: Theme.font; pixelSize: Theme.sizeRead; weight: Font.Bold } }
                    Item { Layout.fillWidth: true }
                    PillBtn { label: qsTr("Clear"); onTriggered: ColorPickService.clearHistory() }
                }

                GridLayout {
                    visible: ColorPickService.history.length > 0
                    Layout.fillWidth: true; columns: 6; columnSpacing: 6; rowSpacing: 6
                    Repeater {
                        model: ColorPickService.history
                        delegate: Rectangle {
                            id: sw
                            required property string modelData
                            readonly property var p: CM.parseHex(modelData)
                            readonly property bool active: ColorPickService.activeHex === modelData
                            Layout.fillWidth: true; height: 28; radius: Theme.corner(6)
                            color: p ? Qt.rgba(p.r / 255.0, p.g / 255.0, p.b / 255.0, 1.0) : Theme.surface
                            border.width: active ? 2 : 1
                            border.color: active ? Theme.signal : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.24)
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Recent colour %1").arg(sw.modelData); Accessible.onPressAction: clicked(null); onClicked: ColorPickService.select(sw.modelData) }
                        }
                    }
                }
            }
        }
    }
}

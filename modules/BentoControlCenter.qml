pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento

// BentoControlCenter — the one system panel (docs/superpowers/specs/2026-11-30-bento-control-center-design.md):
// home face (media, sliders, tiles, telemetry) and Wi-Fi / Bluetooth / audio views sliding in place.
// Opened per bar through bar.bentoView; closes on outside click, Esc (back first) or the header ×.
// Exposes the list components' `drawer` contract: cockpit, pwTargetSsid.
PopupWindow {
    id: pop
    required property var bar
    readonly property string view: pop.bar.bentoView
    readonly property bool opensUp: pop.bar.isBottom
    readonly property bool cockpit: (ShellState.bar(pop.bar.barId).shape || "") === "notch"
    property string pwTargetSsid: ""
    readonly property real gap: 8
    readonly property real panelW: 430
    readonly property real maxH: 520
    readonly property alias content: body
    readonly property var home: homeFace
    readonly property var titles: ({ home: "SYSTEM // CONTROL", wifi: "WI-FI", bt: "BLUETOOTH", audio: "AUDIO" })

    implicitWidth: pop.panelW
    implicitHeight: box.height + pop.gap
    color: "transparent"
    visible: true
    anchor.window: pop.bar
    anchor.rect.x: Math.round(Math.max(12, Math.min(pop.bar.width - pop.panelW - 12, pop.bar.bentoAnchorX - pop.panelW / 2)))
    anchor.rect.y: pop.opensUp ? -pop.implicitHeight + 2 : pop.bar.implicitHeight - 2

    HyprlandFocusGrab {
        windows: [pop, pop.bar]
        active: pop.visible
        onCleared: pop.bar.bentoView = ""
    }

    function back() { if (pop.view !== "home") pop.bar.openBento("home"); else pop.bar.bentoView = "" }

    // 1px vermilion connector toward the bar
    Rectangle {
        x: Math.round(Math.max(16, Math.min(pop.width - 16, pop.bar.bentoAnchorX - pop.anchor.rect.x)))
        y: pop.opensUp ? box.height : 0
        width: 1; height: pop.gap
        color: Theme.signal
    }

    AdaptiveContainer {
        id: box
        chassisProfile: "panel"
        focus: true
        Keys.onEscapePressed: pop.back()
        barId: pop.bar.barId
        y: pop.opensUp ? 0 : pop.gap
        width: pop.panelW
        height: Math.min(pop.maxH, col.implicitHeight + 24)
        radius: Math.min(inh("cornerRadius", 8), 8)
        chamfer: Math.min(inh("chamferSize", 0), 18)
        prismRim: pop.bar.prismRimOn
        prismBevel: pop.bar.prismRimOn
        prismWindowOrigin: Qt.point(pop.bar.windowOrigin.x + pop.anchor.rect.x, pop.bar.windowOrigin.y + pop.anchor.rect.y)

        ColumnLayout {
            id: col
            x: 12; y: 12
            width: parent.width - 24
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                BentoLabel {
                    visible: pop.view !== "home"
                    text: "‹"
                    font.pixelSize: Theme.sizeLg
                    PanelAction { label: qsTr("Back"); anchors.fill: parent; anchors.margins: -4; onActivated: pop.back() }
                }
                BentoLabel { text: pop.titles[pop.view] || pop.titles.home; font.pixelSize: Theme.sizeMd; Layout.fillWidth: true }
                BentoLabel {
                    text: "⏻"
                    color: Theme.textSecondary
                    PanelAction { label: qsTr("Power menu"); anchors.fill: parent; anchors.margins: -4
                                  onActivated: { Ui.powerOpen = true; pop.bar.bentoView = "" } }
                }
                BentoLabel {
                    text: "×"
                    color: Theme.textSecondary
                    PanelAction { label: qsTr("Close"); anchors.fill: parent; anchors.margins: -4; onActivated: pop.bar.bentoView = "" }
                }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Theme.hairline }

            Item {
                id: body
                Layout.fillWidth: true
                implicitHeight: childrenRect.height
                BentoHome { id: homeFace; panel: pop; width: body.width; visible: pop.view === "home" }
            }
        }
    }
}

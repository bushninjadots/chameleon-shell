pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.services
import qs.components
import qs.modules.bento
import "bento/BentoLogic.js" as BentoLogic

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
    readonly property var home: homePage.item
    // slide state for BentoPage: prevView slides out, view slides in (slideT 0 -> 1)
    property string prevView: ""
    property string _lastView: ""
    property real slideT: 1
    property int slideDir: 1
    readonly property bool sliding: slideAnim.running
    signal changed()                                   // a setting flipped inside the panel (one glint)
    onChanged: panelGlint.trigger()
    GlintPulse { id: panelGlint; active: pop.visible && pop.bar.prismRimOn }
    readonly property real glintValue: panelGlint.value
    // QA hook: read by the external Bento QA harness (scratchpad QA copies), not by the shell. Keep.
    readonly property bool glassChassis: box.prismRim && box.prismBevel
    // keyboard: 1-4 toggle NET/BT/DND/GLASS, W/B/A open a view, Space plays/pauses (Esc is back())
    function handleKey(text) {
        const action = BentoLogic.keyAction(text)
        if (action === "toggle-net") NetworkService.setWifi(!NetworkService.wifiOn)
        else if (action === "toggle-bt") NetworkService.setBt(!NetworkService.btOn)
        else if (action === "toggle-dnd") NotificationService.setDnd(!NotificationService.dnd)
        else if (action === "toggle-glass" && pop.home) pop.home.setGlass(!pop.home.glassOn)
        else if (action.indexOf("view-") === 0) pop.bar.openBento(action.slice(5))
        else if (action === "play-pause") MprisService.togglePlay()
        if (action.indexOf("toggle-") === 0) pop.changed()
        return action
    }
    // QA hook: read by the external Bento QA harness (scratchpad QA copies), not by the shell. Keep.
    function pageItem(n) { return ({ home: homePage, wifi: wifiPage, bt: btPage, audio: audioPage })[n] || null }
    onViewChanged: {
        if (!pop.view) return
        pop.prevView = pop._lastView
        pop._lastView = pop.view
        if (!pop.prevView || pop.prevView === pop.view) return
        pop.slideDir = pop.view === "home" ? -1 : 1
        panelGlint.trigger()
        if (Theme.reducedMotion) { slideAnim.stop(); pop.slideT = 1 } else slideAnim.restart()
    }
    Component.onCompleted: { pop._lastView = pop.view; Qt.callLater(reveal.play) }
    NumberAnimation { id: slideAnim; target: pop; property: "slideT"; from: 0; to: 1; duration: Theme.animMs(170); easing.type: Easing.OutCubic }
    BentoViews { id: views; panel: pop }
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
        Keys.onPressed: e => { if (pop.handleKey(e.text)) e.accepted = true }
        barId: pop.bar.barId
        y: pop.opensUp ? 0 : pop.gap
        width: pop.panelW
        height: Math.min(pop.maxH, col.implicitHeight + 24)
        radius: Math.min(inh("cornerRadius", 8), 8)
        chamfer: Math.min(inh("chamferSize", 0), 18)
        prismRim: pop.bar.prismRimOn
        prismBevel: pop.bar.prismRimOn
        prismGlint: panelGlint.value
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

            Flickable {
                id: body
                readonly property real pagesH: Math.max(homePage.visible ? homePage.implicitHeight : 0, wifiPage.visible ? wifiPage.implicitHeight : 0,
                                                        btPage.visible ? btPage.implicitHeight : 0, audioPage.visible ? audioPage.implicitHeight : 0)
                Layout.fillWidth: true
                implicitHeight: Math.min(body.pagesH, pop.maxH - 60)
                contentHeight: body.pagesH
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                BentoPage { id: homePage; panel: pop; name: "home"; keep: true; face: Component { BentoHome { panel: pop; onChanged: pop.changed() } } }
                BentoPage { id: wifiPage; panel: pop; name: "wifi"; face: views.wifi }
                BentoPage { id: btPage; panel: pop; name: "bt"; face: views.bt }
                BentoPage { id: audioPage; panel: pop; name: "audio"; face: views.audio }
            }
        }
    }

    // the panel materialises as a dot-matrix sweep from the bar edge it opens from (inspiration R4)
    PixelReveal { id: reveal; x: box.x; y: box.y; width: box.width; height: box.height; z: 10; cut: Math.max(box.radius, box.chamfer); fromTop: !pop.opensUp }
}

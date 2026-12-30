pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.island
import "../PenBar.js" as PenBar

// RadioPanel — Systemma FM on the right edge of the screen: tune it, phone in, read the log. It stays open while you work
// (Esc, × or the bar button close it) and the station plays on without it.
PanelWindow {
    id: root
    readonly property var st: RadioService.st
    readonly property bool ready: RadioService.hello !== null && (RadioService.link === "ok" || RadioService.link === "")   // "": a moment, on the way back
    readonly property bool settled: ready || RadioService.link !== "" || patience.done   // no flash of the notice before the first answer
    readonly property string words: st.line
    property bool showLog: false

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; right: true }
    readonly property real rightBar: {   // never on top of a bar on the right edge
        const pen = ShellState.layout.barStyle === "relay" ? PenBar.resolve(ShellState.layout, ShellState.layout.barStyle) : null
        return pen ? (pen.edge === "right" ? pen.height + pen.inset : 0) : ShellState.barExclusiveExtent("right", screen?.name ?? "")
    }
    readonly property real room: Shadows.room      // around the panel, for its shadow
    readonly property real inset: Math.max(Ui.panelInset, ShellState.bezelWidth + 8, rightBar + 8)
    readonly property real panelH: root.ready ? Math.min(844, Math.max(360, (screen?.height ?? 800) - ShellState.topBarReservedHeight - 24)) : notice.implicitHeight + 24
    margins { top: ShellState.topBarReservedHeight + Ui.panelGap - room; right: inset - room }
    implicitWidth: 2 * room + Math.min(406, Math.max(296, (screen?.width ?? 420) - 2 * ShellState.bezelWidth - 16))
    implicitHeight: 2 * room + panelH
    mask: Region { item: sheet }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-radio"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    CornerClaim { name: "radio"; active: root.visible; screen: root.screen; x1: root.screen ? root.screen.width - root.inset - root.implicitWidth + 2 * root.room : 0; x2: x1 + root.implicitWidth - 2 * root.room }

    Component.onCompleted: { RadioService.watchers += 1; RadioService.wake(); Qt.callLater(() => body.forceActiveFocus()); if (settled) slide.start() }
    onSettledChanged: if (settled) slide.start()
    onWordsChanged: if (showLog) RadioService.readLog()          // the log grows while you read it
    Timer { id: patience; property bool done: false; interval: 400; running: true; onTriggered: done = true }
    Component.onDestruction: RadioService.watchers -= 1
    onShowLogChanged: if (showLog) RadioService.readLog()

    PanelShadows {}
    Item {
        id: sheet
        anchors { fill: parent; margins: root.room }
        opacity: 0
        transform: Translate { id: shift; x: Theme.reducedMotion ? 0 : 24 }
        ParallelAnimation {
            id: slide
            NumberAnimation { target: sheet; property: "opacity"; to: 1; duration: Theme.animMs(160); easing.type: Easing.OutCubic }
            NumberAnimation { target: shift; property: "x"; to: 0; duration: Theme.animMs(180); easing.type: Easing.OutCubic }
        }
        HudFrame { anchors.fill: parent; barId: "top"; frameStyle: "hairline"; radiusOverride: Theme.corner(10) }

        FocusScope {
            id: body
            anchors.fill: parent
            anchors.margins: 12
            focus: true
            Keys.onEscapePressed: { if (root.st.phone) RadioService.send({ do: "hang" }); else Ui.radioOpen = false }
            Keys.onLeftPressed: RadioService.step(-1)
            Keys.onRightPressed: RadioService.step(1)
            Keys.onUpPressed: louder(0.05)
            Keys.onDownPressed: louder(-0.05)
            Keys.onSpacePressed: e => { if (!e.isAutoRepeat) RadioService.toggle() }
            function louder(d) { if (root.ready) RadioService.send({ do: "volume", v: Math.max(0, Math.min(1, Math.round((root.st.vol + d) * 100) / 100)) }) }

            ColumnLayout {
                id: notice
                visible: !root.ready
                anchors { left: parent.left; right: parent.right; top: parent.top }
                spacing: 8
                PanelHeader { Layout.fillWidth: true; eyebrow: "RADIO // " + RadioService.status.toUpperCase(); title: qsTr("Pirate radio"); onCloseRequested: Ui.radioOpen = false }
                ChamLabel {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.weight: Font.Medium
                    color: Theme.textSecondary
                    text: RadioService.link === "setup" ? qsTr("The hosts need their voices first: a 600 MB download, once. After that everything runs on this computer.")
                        : RadioService.link === "busy" ? RadioService.doing + "."
                        : RadioService.link === "failed" ? RadioService.why || qsTr("The station did not answer.") : qsTr("Looking for the station.")
                }
                BentoLabel { Layout.fillWidth: true; visible: RadioService.link === "busy"; text: qsTr("You can close this. It carries on."); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                IslandButton { visible: RadioService.link === "failed"; implicitHeight: 28; text: qsTr("TRY AGAIN"); onActivated: RadioService.wake() }
                ChamLabel {
                    Layout.fillWidth: true
                    visible: RadioService.link === "setup"
                    wrapMode: Text.Wrap
                    font.weight: Font.Medium
                    color: Theme.textSecondary
                    text: qsTr("Do you want AI as well? With it, you can phone the hosts about anything; without it, they only answer questions about this computer. It is 2.5 GB more, needs about 5 GB of memory during a call and can be slow. You can add or remove it later in Settings.")
                }
                IslandButton { visible: RadioService.link === "setup"; Layout.fillWidth: true; implicitHeight: 28; text: qsTr("VOICES ONLY · 600 MB"); onActivated: RadioService.setUp("setup") }
                IslandButton { visible: RadioService.link === "setup"; Layout.fillWidth: true; implicitHeight: 28; text: qsTr("VOICES AND AI · 3.1 GB"); onActivated: RadioService.setUp("setup --ai") }
            }

            ColumnLayout {
                visible: root.ready
                anchors.fill: parent
                spacing: 8

                PanelHeader { Layout.fillWidth: true; eyebrow: "RADIO // SYSTEMMA FM"; title: qsTr("Pirate radio"); alert: Boolean(root.st.alert) && !root.st.alert.test; onCloseRequested: Ui.radioOpen = false }
                RadioStage { Layout.fillWidth: true; Layout.preferredHeight: Math.max(188, Math.min(236, root.panelH - 420), Math.min(364, root.panelH - 480)) }
                RadioDial {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    stations: RadioService.hello?.stations ?? []
                    met: root.st.met
                    low: RadioService.hello?.low ?? 86
                    high: RadioService.hello?.high ?? 109
                    value: root.st.f
                    onTuned: f => RadioService.tune(f)
                }
                RadioKeys { Layout.fillWidth: true }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    LineIcon { Layout.preferredWidth: 14; Layout.preferredHeight: 14; name: root.st.vol > 0 ? "vol" : "volMute"; color: Theme.textSecondary }
                    ParametricSlider { id: volume; Layout.fillWidth: true; label: qsTr("Volume"); showHeader: false; trackTouched: false; value: root.st.vol; onMoved: v => RadioService.send({ do: "volume", v: v }) }
                    BentoLabel { Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight; text: volume.displayValue; color: Theme.textSecondary }
                }
                RowLayout {
                    visible: !root.st.phone
                    Layout.fillWidth: true
                    spacing: 6
                    IslandButton { implicitHeight: 28; text: qsTr("STATIONS"); selected: !root.showLog; onActivated: root.showLog = false }
                    IslandButton { implicitHeight: 28; text: qsTr("THE LOG"); selected: root.showLog; onActivated: root.showLog = true }
                    Item { Layout.fillWidth: true }
                    IslandButton { visible: root.st.songs > 0; implicitHeight: 28; text: qsTr("MY MUSIC ON 101.3"); label: qsTr("Play your own %1 songs on 101.3 instead of the machine's jungle").arg(root.st.songs); on: root.st.records === true; onActivated: RadioService.send({ do: "records", v: !root.st.records }) }
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: root.st.phone ? phoneView : listView
                    Component { id: listView; RadioList { showLog: root.showLog } }
                    Component { id: phoneView; RadioPhone { Component.onCompleted: Qt.callLater(take) } }
                }
                KeyHints { Layout.fillWidth: true; hints: root.st.phone ? [{ k: "Enter", t: qsTr("ask") }, { k: "↑↓", t: qsTr("volume") }, { k: "Esc", t: qsTr("hang up") }]      // the cursor is in the question: ←→ and Space belong to it
                    : [{ k: "←→", t: qsTr("station") }, { k: "↑↓", t: qsTr("volume") }, { k: "Space", t: qsTr("on/off") }, { k: "Esc", t: qsTr("close") }] }
            }
        }
    }
}

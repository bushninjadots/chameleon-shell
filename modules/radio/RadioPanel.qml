pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.bento
import "../../services/radio/RadioLogic.js" as Logic
import "../PenBar.js" as PenBar

// RadioPanel — Systemma FM on the right edge of the screen: tune it, phone in, read the log. It stays open while you work
// (Esc, × or the bar button close it) and the station plays on without it.
PanelWindow {
    id: root
    readonly property var st: RadioService.st
    readonly property bool ready: RadioService.link === "ok" && RadioService.hello !== null
    property bool showLog: false

    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; right: true }
    readonly property real rightBar: {   // never on top of a bar on the right edge
        const pen = ["faultline", "relay"].includes(ShellState.layout.barStyle) ? PenBar.resolve(ShellState.layout, ShellState.layout.barStyle) : null
        return pen ? (pen.edge === "right" ? pen.height + pen.inset : 0) : ShellState.barExclusiveExtent("right", screen?.name ?? "")
    }
    margins { top: ShellState.topBarReservedHeight + Ui.panelGap; right: Math.max(Ui.panelInset, ShellState.bezelWidth + 8, rightBar + 8) }
    implicitWidth: Math.min(406, Math.max(296, (screen?.width ?? 420) - 2 * ShellState.bezelWidth - 16))
    implicitHeight: root.ready ? Math.min(776, Math.max(360, (screen?.height ?? 800) - ShellState.topBarReservedHeight - 24)) : notice.implicitHeight + 24
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-radio"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    CornerClaim { name: "radio"; active: root.visible; screen: root.screen; x1: root.screen ? root.screen.width - root.margins.right - root.implicitWidth : 0; x2: x1 + root.implicitWidth }

    Component.onCompleted: { RadioService.watchers += 1; RadioService.wake(); Qt.callLater(() => body.forceActiveFocus()); slide.start() }
    Component.onDestruction: RadioService.watchers -= 1
    onShowLogChanged: if (showLog) RadioService.readLog()

    Item {
        id: sheet
        anchors.fill: parent
        opacity: Theme.reducedMotion ? 1 : 0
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

            ColumnLayout {
                id: notice
                visible: !root.ready
                anchors { left: parent.left; right: parent.right; top: parent.top }
                spacing: 8
                PanelHeader { Layout.fillWidth: true; eyebrow: "RADIO // " + RadioService.status.toUpperCase(); title: "Systemma FM"; onCloseRequested: Ui.radioOpen = false }
                ChamLabel {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.weight: Font.Medium
                    color: Theme.textSecondary
                    text: RadioService.link === "setup" ? qsTr("The hosts need their voices first: a 600 MB download, once. After that everything runs on this computer.")
                        : RadioService.link === "busy" ? RadioService.step + "."
                        : RadioService.link === "failed" ? RadioService.why || qsTr("The station did not answer.") : qsTr("Looking for the station.")
                }
                BentoLabel { Layout.fillWidth: true; visible: RadioService.link === "busy"; text: qsTr("You can close this. It carries on."); font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                BentoPillChip { visible: RadioService.link === "failed"; text: qsTr("TRY AGAIN"); onActivated: RadioService.wake() }
                BentoPillChip { visible: RadioService.link === "setup"; text: qsTr("GET THE VOICES"); onActivated: RadioService.setUp("setup") }
            }

            ColumnLayout {
                visible: root.ready
                anchors.fill: parent
                spacing: 8

                PanelHeader { Layout.fillWidth: true; eyebrow: "RADIO // SYSTEMMA FM"; title: root.st.alert ? root.st.alert.title : qsTr("Pirate radio"); alert: Boolean(root.st.alert) && !root.st.alert.test; onCloseRequested: Ui.radioOpen = false }
                RadioStage { Layout.fillWidth: true }

                ColumnLayout {   // the words being said; always the same height, so nothing below jumps
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: 88
                    spacing: 4
                    ChamLabel {
                        Layout.fillWidth: true
                        text: root.st.alert ? root.st.alert.more : root.st.error ? root.st.error : root.st.on ? root.st.line : qsTr("Turn it on. Keep it down.")
                        wrapMode: Text.Wrap
                        maximumLineCount: 5
                        elide: Text.ElideRight
                        font.pixelSize: Theme.sizeSm
                        font.weight: Font.Medium
                    }
                    RowLayout {
                        visible: Boolean(root.st.alert)
                        spacing: 6
                        BentoPillChip { compact: true; text: qsTr("GOT IT"); onActivated: RadioService.send({ do: "ok" }) }
                        BentoPillChip { compact: true; text: qsTr("SAY IT AGAIN"); onActivated: RadioService.send({ do: "again" }) }
                    }
                    BentoLabel { Layout.fillWidth: true; visible: !root.st.alert && text !== ""; text: root.st.on ? root.st.fact : ""; font.pixelSize: Theme.sizeXs; color: Theme.textSecondary }
                    Item { Layout.fillHeight: true }
                }

                RadioDial {
                    Layout.fillWidth: true
                    stations: RadioService.hello?.stations ?? []
                    met: root.st.met
                    low: RadioService.hello?.low ?? 86
                    high: RadioService.hello?.high ?? 109
                    value: root.st.f
                    onTuned: f => RadioService.tune(f)
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    BentoPillChip { iconName: "prev"; label: qsTr("Previous station"); onActivated: RadioService.step(-1) }
                    BentoPillChip { Layout.fillWidth: true; iconName: "power"; text: root.st.on ? qsTr("TURN OFF") : qsTr("TURN ON"); active: root.st.on; nominal: true; checkable: true; onActivated: RadioService.toggle() }
                    BentoPillChip { iconName: "next"; label: qsTr("Next station"); onActivated: RadioService.step(1) }
                    BentoPillChip { Layout.fillWidth: true; iconName: "mic"; text: qsTr("PHONE IN"); active: Boolean(root.st.phone); onActivated: { RadioService.send({ do: root.st.phone ? "hang" : "call" }) } }
                }
                ParametricSlider { Layout.fillWidth: true; label: qsTr("VOLUME"); trackTouched: false; value: root.st.vol; onMoved: v => RadioService.send({ do: "volume", v: v }) }
                RowLayout {
                    visible: !root.st.phone
                    Layout.fillWidth: true
                    spacing: 6
                    BentoPillChip { compact: true; checkable: true; text: qsTr("STATIONS"); active: !root.showLog; onActivated: root.showLog = false }
                    BentoPillChip { compact: true; checkable: true; text: qsTr("THE LOG"); active: root.showLog; onActivated: root.showLog = true }
                    Item { Layout.fillWidth: true }
                    BentoPillChip { visible: root.st.songs > 0; compact: true; checkable: true; text: qsTr("MY MUSIC ON 101.3"); label: qsTr("Play your own %1 songs on 101.3 instead of the machine's jungle").arg(root.st.songs); active: root.st.records === true; onActivated: RadioService.send({ do: "records", v: !root.st.records }) }
                }
                Loader {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    sourceComponent: root.st.phone ? phoneView : listView
                    Component { id: listView; RadioList { showLog: root.showLog } }
                    Component { id: phoneView; RadioPhone { Component.onCompleted: Qt.callLater(take) } }
                }
                KeyHints { Layout.fillWidth: true; hints: [{ k: "←→", t: qsTr("station") }, { k: "Tab", t: qsTr("controls") }, { k: "Esc", t: root.st.phone ? qsTr("hang up") : qsTr("close") }] }
            }
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import "../../components/MotionText.js" as MT
import "NetListSync.js" as NLS

Item {
    id: wifiList
    required property var drawer
    // WS3 V7: rows are keyed by SSID and edited in place (NetListSync), so a scan that only changes signal or order
    // keeps the existing delegates (open password prompt, connect-result flash) instead of rebuilding every row
    readonly property var byKey: {
        const m = {}
        for (const n of NetworkService.networks) m[n.ssid] = n
        return m
    }
    ListModel { id: netModel }
    function syncRows() {
        const cur = []
        for (let i = 0; i < netModel.count; i++) cur.push(netModel.get(i).key)
        for (const o of NLS.plan(cur, NetworkService.networks.map(n => n.ssid))) {
            if (o.op === "remove") netModel.remove(o.index)
            else if (o.op === "move") netModel.move(o.from, o.to, 1)
            else netModel.insert(o.index, { key: o.key })
        }
    }
    Connections { target: NetworkService; function onNetworksChanged() { wifiList.syncRows() } }
    Component.onCompleted: syncRows()
    Layout.fillWidth: true
    // grow to the content: the popout / Bento panel already scrolls, so an inner Flickable only trapped the wheel
    implicitHeight: NetworkService.wifiOn
                  ? Math.max(32, wifiListCol.implicitHeight + 6)
                  : 28

    Rectangle {
        anchors.fill: parent
        radius: Theme.corner(7)
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.52)
        border.width: 1
        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
    }

    ConnLabel {
        visible: !NetworkService.wifiOn || NetworkService.networks.length === 0
        anchors.centerIn: parent
        text: !NetworkService.wifiOn
            ? "WI-FI DISABLED"
            : (NetworkService.scanning ? "SCANNING..." : "NO NETWORKS")
        color: Theme.muted
        font.pixelSize: Theme.sizeXs
        font.weight: Font.Medium
    }

    Column {
        id: wifiListCol
        visible: NetworkService.wifiOn && NetworkService.networks.length > 0
        anchors.fill: parent
        anchors.margins: 3
        spacing: 2

            Repeater {
                model: netModel

                Column {
                    id: netEntry
                    required property string key
                    readonly property var modelData: wifiList.byKey[key] || ({ ssid: key, signal: 0, secured: false, saved: false, active: false })
                    readonly property bool isPromptOpen: wifiList.drawer.pwTargetSsid === modelData.ssid
                    property int requestId: 0
                    readonly property bool isBusy: requestId > 0 && NetworkService.connectingRequestId === requestId
                    // R5: the outcome shows in place (OK / [!] FAIL) for a moment, then the row settles to LINKED / signal
                    property string result: ""
                    Connections {
                        target: NetworkService
                        function onWifiConnectOutcomeChanged() {
                            const outcome = NetworkService.wifiConnectOutcome
                            netEntry.result = MT.connectOutcomeResult(outcome, netEntry.requestId, netEntry.modelData.ssid)
                            if (netEntry.result) resultClear.restart()
                            // the saved password no longer works: ask for the new one right here
                            if (netEntry.result === "fail" && netEntry.modelData.secured && /secret|password|802-1x|psk/i.test(outcome.error))
                                wifiList.drawer.pwTargetSsid = netEntry.modelData.ssid
                        }
                    }
                    Timer { id: resultClear; interval: netEntry.result === "fail" ? 2500 : 1200; onTriggered: netEntry.result = "" }
                    readonly property var status: MT.wifiStatus({ busy: isBusy, active: modelData.active, signal: modelData.signal, result: result })
                    width: wifiListCol.width
                    spacing: 2

                    Rectangle {
                        width: parent.width
                        height: 24
                        radius: Theme.corner(5)
                        clip: true
                        color: netEntry.modelData.active ? Qt.rgba(Theme.nominal.r, Theme.nominal.g, Theme.nominal.b, 0.12) : "transparent"
                        border.width: netEntry.modelData.active || netEntry.isPromptOpen ? 1 : 0
                        border.color: netEntry.modelData.active ? Theme.nominal : Theme.signal
                        InkPointerReaction { z: 0; radius: Theme.corner(5); selected: netEntry.modelData.active; accent: Theme.nominal; showRail: netEntry.modelData.active }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 6

                            ConnSignalBars {
                                strength: netEntry.modelData.signal
                                active: netEntry.modelData.active
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ConnLabel {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: netEntry.modelData.ssid
                                color: netEntry.modelData.active ? Theme.nominal : Theme.text
                                font.pixelSize: Theme.sizeSm
                                font.weight: netEntry.modelData.active ? Font.Bold : Font.Medium
                            }

                            ConnLabel {
                                visible: netEntry.modelData.secured && !netEntry.modelData.active
                                text: netEntry.modelData.saved ? "SAVED" : "LOCK"
                                color: Theme.muted
                                font.pixelSize: Theme.sizeXs
                                font.weight: Font.Medium
                            }

                            StatusMorph {
                                text: netEntry.status.text
                                color: Theme.namedColor(netEntry.status.role, Theme.textSecondary)
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }

                        PanelAction {
                            label: netEntry.modelData.active
                                   ? qsTr("Disconnect from %1").arg(netEntry.modelData.ssid)
                                   : qsTr("Connect to %1").arg(netEntry.modelData.ssid)
                            id: netMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onActivated: {
                                const n = netEntry.modelData
                                if (n.active) {
                                    wifiList.drawer.pwTargetSsid = ""
                                    NetworkService.disconnectWifi()
                                } else if (n.secured && !n.saved) {
                                    wifiList.drawer.pwTargetSsid = (wifiList.drawer.pwTargetSsid === n.ssid) ? "" : n.ssid
                                } else {
                                    wifiList.drawer.pwTargetSsid = ""
                                    netEntry.result = ""
                                    netEntry.requestId = NetworkService.connect(n.ssid, "")
                                }
                            }
                        }
                    }

                    // Inline password prompt
                    Rectangle {
                        visible: netEntry.isPromptOpen
                        width: parent.width
                        height: 26
                        radius: Theme.corner(5)
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.78)
                        border.width: 1
                        border.color: Theme.signal

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 3
                            spacing: 4

                            TextInput {
                                id: pwInput
                                Layout.fillWidth: true
                                color: Theme.text
                                selectionColor: Theme.signal
                                selectedTextColor: Theme.base
                                font.family: Theme.font
                                font.pixelSize: Theme.sizeSm
                                echoMode: TextInput.Password
                                clip: true
                                focus: netEntry.isPromptOpen
                                onVisibleChanged: {
                                    text = ""
                                    if (visible) forceActiveFocus()
                                }
                                Keys.onReturnPressed: {
                                    if (text.length > 0) {
                                        const pw = text
                                        wifiList.drawer.pwTargetSsid = ""
                                        netEntry.result = ""
                                        netEntry.requestId = NetworkService.connect(netEntry.modelData.ssid, pw)
                                    }
                                }
                                Keys.onEscapePressed: wifiList.drawer.pwTargetSsid = ""

                                Text {
                                    visible: pwInput.text.length === 0
                                    text: "PASSPHRASE..."
                                    color: Theme.textSecondary
                                    font.family: Theme.font
                                    font.pixelSize: Theme.sizeXs
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            Rectangle {
                                implicitWidth: 48
                                implicitHeight: 18
                                color: Theme.signal
                                ConnLabel { anchors.centerIn: parent; text: "JOIN"; color: Theme.base; font.pixelSize: Theme.sizeXs }
                                PanelAction {
                                    label: qsTr("Join %1").arg(wifiList.drawer.pwTargetSsid)
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onActivated: {
                                        if (pwInput.text.length > 0) {
                                            const pw = pwInput.text
                                            wifiList.drawer.pwTargetSsid = ""
                                            netEntry.result = ""
                                            netEntry.requestId = NetworkService.connect(netEntry.modelData.ssid, pw)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                radius: Theme.corner(4)
                                implicitWidth: 18
                                implicitHeight: 18
                                color: "transparent"
                                border.width: 1
                                border.color: Theme.hairline
                                ConnLabel { anchors.centerIn: parent; text: "✕"; color: Theme.textSecondary; font.pixelSize: Theme.sizeXs }
                                PanelAction {
                                    label: qsTr("Cancel password for %1").arg(wifiList.drawer.pwTargetSsid)
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onActivated: wifiList.drawer.pwTargetSsid = ""
                                }
                            }
                        }
                    }
                }
            }
        }
}

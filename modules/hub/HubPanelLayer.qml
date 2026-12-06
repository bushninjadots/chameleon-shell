pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubPanelLayer — the Control Hub's detail panels over the grid (Ui.controlHubView): wifi → HubNetPanel,
// bt → HubBtPanel, audio → HubAudioPanel, music → a wide HubMusic, system → HubSystem. A scrim dims the grid; a
// click on it, the Back button or Escape returns to the plain Hub (backRequested), the X closes the Hub. The panel
// is created on demand and destroyed once the layer has faded out, which releases its service holds.
FocusScope {
    id: layer
    required property var host
    property string view: ""
    readonly property bool shown: layer.view !== ""
    property string shownView: ""                   // keeps the panel alive while the layer fades out
    readonly property Item panelItem: loader.item   // for tools/pen-hub-check.mjs
    signal backRequested()
    signal closeRequested()

    readonly property var titles: ({ wifi: qsTr("Wi-Fi"), bt: qsTr("Bluetooth"), audio: qsTr("Sound"),
                                     music: qsTr("Music"), system: qsTr("System") })

    property real reveal: layer.shown ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: Theme.animMs(200); easing.type: Easing.OutCubic } }
    visible: layer.reveal > 0.001 || layer.shown
    onViewChanged: if (layer.view) { layer.shownView = layer.view; flick.contentY = 0 }
    onRevealChanged: if (layer.reveal <= 0.001 && !layer.shown) layer.shownView = ""

    function goBack() { layer.backRequested() }
    function focusPanel() { back.forceActiveFocus() }
    Keys.onEscapePressed: layer.goBack()

    Accessible.role: Accessible.Dialog
    Accessible.name: layer.titles[layer.shownView] || ""

    Rectangle {
        anchors.fill: parent
        opacity: layer.reveal
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, layer.host.faultline ? 0.6 : 0.7)
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: Math.max(height, col.y + col.height + 32)
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        opacity: layer.reveal
        transform: Translate { y: (1 - layer.reveal) * 12 }

        MouseArea {
            width: flick.contentWidth; height: flick.contentHeight
            enabled: layer.shown
            acceptedButtons: Qt.AllButtons
            onClicked: layer.backRequested()
        }

        // backdrop: the panel reads on its own over the dimmed grid in both skins (faultline sections have no fill)
        Rectangle {
            x: col.x - 20; y: col.y - 12
            width: col.width + 40; height: col.height + 32
            radius: layer.host.faultline ? 0 : 4
            color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, layer.host.faultline ? 0.9 : 0.96)
            border.width: layer.host.faultline ? 0 : 1
            border.color: Theme.hairline
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }     // clicks inside never go back
        }
        Column {
            id: col
            x: Math.round((flick.width - width) / 2)
            y: Math.max(28, Math.round((flick.height - height) / 4))
            width: Math.min(layer.shownView === "music" ? 880 : 680, flick.width - 32)
            spacing: 10

            Item {
                width: col.width
                height: 32
                HubButton {
                    id: back
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "left"
                    text: qsTr("Back to hub")
                    label: qsTr("Back to the Control Hub")
                    onClicked: layer.backRequested()
                }
                HubButton {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "close"
                    label: qsTr("Close the Control Hub")
                    onClicked: layer.closeRequested()
                }
            }
            Loader {
                id: loader
                width: col.width
                active: layer.shownView !== ""
                sourceComponent: ({ wifi: netPanel, bt: btPanel, audio: audioPanel, music: musicPanel,
                                    system: systemPanel })[layer.shownView] || null
            }
        }
    }

    Component { id: netPanel; HubNetPanel { host: layer.host } }
    Component { id: btPanel; HubBtPanel { host: layer.host } }
    Component { id: audioPanel; HubAudioPanel { host: layer.host } }
    Component { id: musicPanel; HubMusic { host: layer.host; readonly property string panelKind: "music" } }
    Component { id: systemPanel; HubSystem { host: layer.host; live: layer.shown && layer.host.live } }
}

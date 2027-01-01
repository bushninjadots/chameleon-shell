pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.components
import "../inkfx"

// PolkitDialog — Native Inkform authentication dialog loaded lazily by PolkitOverlay.
PanelWindow {
    id: win
    property var overlay: null
    readonly property var flow: overlay ? overlay.activeFlow : null
    readonly property var screenNow: {
        const m = Hyprland.focusedMonitor
        return Quickshell.screens.find(s => m && s.name === m.name) || Quickshell.screens[0]
    }
    screen: screenNow
    visible: overlay !== null && flow !== null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "chameleon-polkit"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    property real pulse: 0
    Behavior on pulse { NumberAnimation { duration: Theme.animMs(160); easing.type: Easing.OutCubic } }

    function triggerPulse() { pulse = 1; pulseReset.restart() }
    Timer { id: pulseReset; interval: Theme.animMs(140); onTriggered: win.pulse = 0 }

    function cancel() { if (win.overlay) win.overlay.cancelFlow() }
    function submit() {
        if (!win.overlay) return
        win.overlay.submitFlow(pwInput.text)
        pwInput.text = ""
    }

    // it covers the screen and holds the keyboard: a click beside it is no answer, only Escape and the buttons cancel
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.56)
        MouseArea { anchors.fill: parent; Accessible.ignored: true; onClicked: pwInput.forceActiveFocus() }
    }

    WallpaperTex { id: wallTex; visible: false }

    PanelShadows { z: 0 }
    FocusScope {
        anchors.centerIn: parent
        width: Math.min(430, win.width - 32)
        height: cardCol.implicitHeight + 32
        Keys.onEscapePressed: event => { win.cancel(); event.accepted = true }

        AdaptiveContainer {
            id: card; casts: true
            anchors.fill: parent
            barId: "top"; fillMode: "glass"
            radius: Theme.corner(10)
            chamfer: Math.min(inh("chamferSize", 0), 8)
            panelOpacity: inh("opacity", 0.88)
            borderMode: (win.flow && win.flow.supplementaryIsError) ? "accent" : "hairline"

            Loader {
                anchors.fill: parent; z: -1
                Component.onCompleted: setSource(Qt.resolvedUrl("../bento/BentoInkBackdrop.qml"), { shown: false, silkOpacity: 0.2, showAmbientOrb: false })
                onLoaded: if (item) item.shown = Qt.binding(() => win.visible)
            }
            PointerInkLayer { anchors.fill: parent; z: 40; active: win.visible }

            ColumnLayout {
                id: cardCol
                anchors { fill: parent; margins: 16 }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true; spacing: 12
                    Item {
                        width: 44; height: 44
                        InkOrb { cx: 22; cy: 22; orbR: 18; orbScale: 1 + win.pulse * 0.14; wallTex: wallTex; interactive: true }
                    }
                    Text {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText
                        text: win.flow && win.flow.supplementaryIsError ? qsTr("[!] That did not work") : win.flow && !win.flow.isResponseRequired ? qsTr("Permission needed") : qsTr("Password needed")
                        color: win.flow && win.flow.supplementaryIsError ? Theme.warning : Theme.text
                        font { family: Theme.fontDisplay; pixelSize: Theme.sizeTitle; weight: Font.DemiBold }
                    }
                    Rectangle {
                        width: 24; height: 24; radius: Theme.corner(6)
                        color: xMa.containsMouse ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) : "transparent"
                        LineIcon { anchors.centerIn: parent; name: "close"; width: 11; height: 11; color: Theme.textSecondary }
                        MouseArea { id: xMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Cancel"); Accessible.onPressAction: win.cancel(); onClicked: win.cancel() }
                    }
                }

                Text {
                    Layout.fillWidth: true; wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    text: (win.flow && win.flow.message) ? win.flow.message : qsTr("A program wants to do something only an administrator may.")
                    color: Theme.text
                    font { family: Theme.font; pixelSize: Theme.sizeText; weight: Font.Medium }
                }

                RowLayout {
                    visible: Boolean(win.flow && win.flow.identities && win.flow.identities.length > 0)
                    Layout.fillWidth: true; spacing: 6
                    Text { text: qsTr("As"); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeRead } }
                    Repeater {
                        model: (win.flow && win.flow.identities) ? win.flow.identities : []
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: win.flow && win.flow.selectedIdentity === modelData
                            width: idLbl.implicitWidth + 14; height: 22; radius: Theme.corner(5)
                            color: sel ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.2) : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.7)
                            border.width: 1; border.color: sel ? Theme.signal : Theme.outline
                            Text { id: idLbl; anchors.centerIn: parent; textFormat: Text.PlainText; text: modelData.displayName || String(modelData); color: sel ? Theme.text : Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText; weight: Font.DemiBold } }
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -1; cursorShape: Qt.PointingHandCursor
                                Accessible.role: Accessible.RadioButton; Accessible.name: idLbl.text; Accessible.checked: parent.sel; Accessible.onPressAction: act()
                                function act() { if (win.flow) win.flow.selectedIdentity = modelData }
                                onClicked: act()
                            }
                        }
                    }
                }

                Rectangle {
                    visible: !win.flow || win.flow.isResponseRequired !== false
                    Layout.fillWidth: true; height: 38; radius: Theme.corner(7)
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.85)
                    border.width: 1; border.color: pwInput.activeFocus ? Theme.signal : Theme.outlineOf(Theme.text, 0.18)

                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 8
                        LineIcon { name: "lock"; width: 12; height: 12; color: pwInput.activeFocus ? Theme.signal : Theme.muted }
                        TextInput {
                            id: pwInput
                            Layout.fillWidth: true
                            color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                            echoMode: (win.flow && win.flow.responseVisible) ? TextInput.Normal : TextInput.Password
                            font { family: Theme.font; pixelSize: Theme.sizeText }
                            onTextEdited: win.triggerPulse()
                            Keys.onReturnPressed: win.submit()
                            Keys.onEnterPressed: win.submit()
                            Component.onCompleted: Qt.callLater(() => pwInput.forceActiveFocus())
                            Text { visible: pwInput.text.length === 0; textFormat: Text.PlainText; text: (win.flow && win.flow.inputPrompt) ? win.flow.inputPrompt : qsTr("Password"); color: Theme.muted; font: pwInput.font }
                        }
                    }
                }

                Rectangle {
                    visible: Boolean(win.flow && win.flow.supplementaryMessage)
                    Layout.fillWidth: true; Layout.preferredHeight: supCol.implicitHeight + 12; radius: Theme.corner(6)
                    readonly property bool err: Boolean(win.flow && win.flow.supplementaryIsError)
                    color: Qt.rgba((err ? Theme.warning : Theme.signal).r, (err ? Theme.warning : Theme.signal).g, (err ? Theme.warning : Theme.signal).b, 0.12)
                    border.width: 1; border.color: err ? Theme.warning : Theme.signal
                    ColumnLayout {
                        id: supCol; anchors { fill: parent; margins: 6 } spacing: 4
                        HazardBar { visible: parent.parent.err; Layout.fillWidth: true; height: 5; variant: "warning"; opacity: 0.7 }
                        Text { Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: (parent.parent.err ? "[!] " : "") + (win.flow ? win.flow.supplementaryMessage : ""); color: parent.parent.err ? Theme.warning : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText; weight: Font.DemiBold } }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true; spacing: 8
                    Text {     // the action's own name, for those who want to look it up
                        Layout.fillWidth: true; elide: Text.ElideMiddle; textFormat: Text.PlainText
                        text: (win.flow && win.flow.actionId) || ""
                        color: Theme.textSecondary
                        font { family: Theme.font; pixelSize: Theme.sizeRead }
                    }
                    Rectangle {
                        width: cLbl.implicitWidth + 18; height: 28; radius: Theme.corner(6)
                        color: cMa.containsMouse ? Theme.surface : Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.72)
                        border.width: 1; border.color: Theme.outline
                        Text { id: cLbl; anchors.centerIn: parent; text: qsTr("Cancel"); color: Theme.textSecondary; font { family: Theme.font; pixelSize: Theme.sizeText; weight: Font.DemiBold } }
                        MouseArea { id: cMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Cancel authentication"); onClicked: win.cancel() }
                    }
                    Rectangle {
                        width: aLbl.implicitWidth + 20; height: 28; radius: Theme.corner(6)
                        color: aMa.containsMouse ? Theme.signal : Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.24)
                        border.width: 1; border.color: Theme.signal
                        Text { id: aLbl; anchors.centerIn: parent; text: qsTr("Allow"); color: aMa.containsMouse ? Theme.base : Theme.text; font { family: Theme.font; pixelSize: Theme.sizeText; weight: Font.DemiBold } }
                        MouseArea { id: aMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; Accessible.role: Accessible.Button; Accessible.name: qsTr("Authenticate"); onClicked: win.submit() }
                    }
                }
            }
        }
    }
}

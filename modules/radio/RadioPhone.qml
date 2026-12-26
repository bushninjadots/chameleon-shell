pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.island
import qs.modules.bento

// RadioPhone — you are on the air. Hold the button and talk, type, or pick a question; the host answers over the music.
ColumnLayout {
    id: phone
    readonly property var st: RadioService.st
    spacing: 8
    function take() { ask.takeFocus() }
    function hold(v) { RadioService.send({ do: v ? "hold" : "release" }) }
    Component.onDestruction: if (talk.action.pressed || phone.st.recording) phone.hold(false)   // never leave the microphone open

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: 4
        spacing: 8
        Rectangle { Layout.alignment: Qt.AlignTop; Layout.topMargin: 4; implicitWidth: 7; implicitHeight: 7; radius: width / 2; color: phone.st.recording ? Theme.nominal : "transparent"; border.width: phone.st.recording ? 0 : 1; border.color: Theme.textSecondary }
        ChamLabel {
            Layout.fillWidth: true
            text: phone.st.note || qsTr("You are on the air.")
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.pixelSize: Theme.sizeMd
            font.weight: Font.Medium
            Accessible.role: Accessible.StaticText
            Accessible.name: text
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IslandField {
            id: ask
            Layout.fillWidth: true
            implicitHeight: 28
            placeholder: qsTr("Ask anything, then press Enter")
            hintStays: true                      // a call puts the cursor here at once
            maximumLength: 300
            onAccepted: { const q = text.trim(); if (q) { RadioService.send({ do: "ask", q: q }); clear() } }
        }
        BentoPillChip {
            id: talk
            property bool byHand: false          // this press came from the pointer, which lets go by itself
            visible: phone.st.ears === true
            Layout.preferredHeight: 28
            Layout.minimumWidth: 128             // the same under the pointer when its words change
            iconName: "mic"
            text: phone.st.recording ? qsTr("LET GO") : qsTr("HOLD TO TALK")
            active: phone.st.recording === true
            nominal: true
            // the pointer holds it down; from the keyboard one press starts and the next one stops
            onActivated: if (!byHand) phone.hold(!phone.st.recording)
            Connections {
                target: talk.action
                function onPressedChanged() {
                    phone.hold(talk.action.pressed)
                    if (talk.action.pressed) talk.byHand = true
                    else Qt.callLater(() => { talk.byHand = false })
                }
            }
        }
    }
    Column {
        Layout.fillWidth: true
        Repeater {
            model: RadioService.hello?.asks ?? []
            Rectangle {
                id: ready
                required property var modelData
                required property int index
                width: parent.width
                height: question.implicitHeight + 16
                radius: Theme.corner(4)
                color: hit.containsMouse ? Theme.elevated : "transparent"
                Rectangle { visible: ready.index > 0; width: parent.width; height: 1; color: Theme.hairline; opacity: 0.6 }
                BentoLabel { id: question; anchors { left: parent.left; right: arrow.left; verticalCenter: parent.verticalCenter; leftMargin: 10; rightMargin: 8 } text: ready.modelData; font.pixelSize: Theme.sizeMd; font.weight: Font.Medium }
                LineIcon { id: arrow; anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } width: 11; height: 11; rotation: -90; name: "chevron"; color: Theme.textSecondary }
                PanelAction { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: ready.modelData; onActivated: RadioService.send({ do: "ask", q: ready.modelData }) }
            }
        }
    }
    Item { Layout.fillHeight: true }
}

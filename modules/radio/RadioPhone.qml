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
    function take() { ask.forceActiveFocus() }
    function hold(v) { RadioService.send({ do: v ? "hold" : "release" }) }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: said.implicitHeight + 16
        radius: Theme.corner(7)
        color: Theme.base
        border.width: 1
        border.color: phone.st.recording ? Theme.nominal : Theme.hairline
        ChamLabel {
            id: said
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 8 }
            text: phone.st.note
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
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
            placeholder: qsTr("Ask anything")
            maximumLength: 300
            onAccepted: { const q = text.trim(); if (q) { RadioService.send({ do: "ask", q: q }); clear() } }
        }
        BentoPillChip {
            id: talk
            visible: phone.st.ears === true
            Layout.minimumWidth: 112             // the same under the pointer when its words change
            compact: true
            iconName: "mic"
            text: phone.st.recording ? qsTr("LET GO") : qsTr("HOLD TO TALK")
            active: phone.st.recording === true
            nominal: true
            // the pointer holds it down; from the keyboard one press starts and the next one stops
            onActivated: if (!talk.action.containsMouse) phone.hold(!phone.st.recording)
            Connections {
                target: talk.action
                function onPressedChanged() { phone.hold(talk.action.pressed) }
            }
        }
        BentoPillChip { compact: true; text: qsTr("HANG UP"); onActivated: RadioService.send({ do: "hang" }) }
    }
    Repeater {
        model: RadioService.hello?.asks ?? []
        BentoPillChip {
            id: ready
            required property var modelData
            Layout.fillWidth: true
            text: modelData
            onActivated: RadioService.send({ do: "ask", q: ready.modelData })
        }
    }
    Item { Layout.fillHeight: true }
}

pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubNotes — the shell's scratchpad notes (ControlCenterService.notes, the bento NotesCard store) in the hub's
// borderless type: add on Enter, check off, pin to the top, delete. Pinned notes come first (the service sorts).
// Shows the six newest; the bento panel keeps the full list.
HubSection {
    id: nt
    required property var host

    faultline: nt.host.faultline
    title: qsTr("Notes")

    readonly property var items: (ControlCenterService.notes || []).slice(0, 6)

    titleExtra: HubText {
        visible: ControlCenterService.notes.length > 0
        text: String(ControlCenterService.notes.length)
        color: Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeLg
    }

    function submit() {
        if (ControlCenterService.addNote(input.text)) input.text = ""
    }

    Item {
        width: parent.width
        height: 36
        TextInput {
            id: input
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            cursorDelegate: Rectangle { width: 1; color: Theme.signal; visible: input.cursorVisible }
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
            clip: true
            activeFocusOnTab: true
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("New note")
            onAccepted: nt.submit()
            Keys.onEscapePressed: { text = ""; nt.host.forceActiveFocus() }
        }
        HubText {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text && !input.activeFocus
            text: qsTr("Add a note…")
            color: Theme.textSecondary
            Accessible.ignored: true
        }
        HoverHandler { cursorShape: Qt.IBeamCursor }
    }
    Rectangle { width: parent.width; height: 1; color: input.activeFocus ? Theme.signal : Theme.hairline }
    HubText {
        visible: ControlCenterService.noteSaveError !== ""
        width: parent.width
        topPadding: 4
        text: "[!] " + ControlCenterService.noteSaveError
        color: Theme.warning
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeSm
    }

    Repeater {
        model: nt.items
        Item {
            id: row
            required property var modelData
            width: nt.width - nt.pad * 2
            height: 30
            HubButton {
                id: done
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 22; implicitHeight: 24
                icon: row.modelData.done ? "check" : ""
                text: row.modelData.done ? "" : "○"
                lit: row.modelData.done
                label: row.modelData.done ? qsTr("Mark not done") : qsTr("Mark done")
                onClicked: ControlCenterService.toggleNoteDone(row.modelData.id)
            }
            HubText {
                x: done.width + 6
                anchors.verticalCenter: parent.verticalCenter
                width: row.width - x - pin.width - del.width - 6
                text: row.modelData.text
                color: row.modelData.done ? Theme.textSecondary : Theme.text
                font.strikeout: row.modelData.done
            }
            HubButton {
                id: pin
                anchors.right: del.left
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 22; implicitHeight: 24
                icon: "pin"; iconSize: 12
                lit: row.modelData.pinned
                label: row.modelData.pinned ? qsTr("Unpin note") : qsTr("Pin note")
                onClicked: ControlCenterService.toggleNotePin(row.modelData.id)
            }
            HubButton {
                id: del
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 22; implicitHeight: 24
                icon: "close"; iconSize: 12
                label: qsTr("Delete note")
                onClicked: ControlCenterService.deleteNote(row.modelData.id)
            }
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.hairline }
        }
    }
}

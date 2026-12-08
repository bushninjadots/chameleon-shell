pragma ComponentBehavior: Bound
import QtQuick
import qs.services

// HubDayNotes — the notes for the chosen calendar day (sandbox .hub-notes-label / textarea / .hub-notes-status),
// stored in the shell's existing calendar-note store: TimeService.notesFor / addNote / removeNote. The sandbox kept
// one free-text blob per day in localStorage; here each line is a note, and a leading "14:30 " turns it into a
// reminder (TimeService fires it as a notification). Enter adds, × removes.
Column {
    id: dn
    required property var host
    property string day: ""
    property string dayLabel: ""
    property string status: ""
    readonly property var list: { TimeService.notes; return TimeService.notesFor(dn.day) }

    onDayChanged: { dn.status = ""; input.text = "" }

    function submit() {
        const raw = input.text.trim()
        if (!raw) return
        const m = raw.match(/^(\d{1,2}[:.]\d{2})\s+(.+)$/)
        const ok = m ? TimeService.addNote(dn.day, m[2], m[1]) : TimeService.addNote(dn.day, raw, "")
        if (ok) { input.text = ""; dn.status = m ? qsTr("Saved · reminder at %1").arg(m[1]) : qsTr("Saved") }
        else dn.status = "[!] " + qsTr("Not saved: check the time (HH:MM)")
    }

    spacing: 0

    Flow {
        width: parent.width
        topPadding: 11
        spacing: 9
        HubText { text: qsTr("Notes"); font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold }
        HubText { text: dn.dayLabel; color: Theme.textSecondary; font.pixelSize: Theme.sizeMd }
    }
    Item { width: 1; height: 5 }
    Rectangle { width: parent.width; height: 1; color: Theme.hairline }

    Repeater {
        model: dn.list
        Item {
            id: row
            required property var modelData
            width: dn.width
            height: Math.max(26, noteText.implicitHeight + 8)
            HubText {
                id: when
                anchors.verticalCenter: parent.verticalCenter
                width: row.modelData.remindAt > 0 ? 40 : 0
                visible: row.modelData.remindAt > 0
                text: row.modelData.remindAt > 0 ? Qt.formatTime(new Date(row.modelData.remindAt), ChronoService.timeFormat(false)) : ""
                color: row.modelData.fired ? Theme.textSecondary : Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeMd
            }
            HubText {
                id: noteText
                x: when.width
                anchors.verticalCenter: parent.verticalCenter
                width: row.width - x - del.width - 4
                text: row.modelData.text
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Theme.sizeLg
            }
            HubButton {
                id: del
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"; iconSize: 12
                implicitWidth: 22; implicitHeight: 24
                label: qsTr("Delete note: %1").arg(row.modelData.text)
                onClicked: TimeService.removeNote(row.modelData.id)
            }
        }
    }

    Item {
        width: parent.width
        height: Math.max(42, input.contentHeight + 14)
        TextInput {
            id: input
            anchors.fill: parent
            topPadding: 7; bottomPadding: 7
            verticalAlignment: TextInput.AlignVCenter
            color: Theme.text
            selectionColor: Theme.signal
            selectedTextColor: Theme.base
            cursorDelegate: Rectangle { width: 1; color: Theme.signal; visible: input.cursorVisible }
            font.family: Theme.font
            font.pixelSize: Theme.sizeLg
            maximumLength: 400
            wrapMode: TextInput.Wrap
            activeFocusOnTab: true
            Accessible.role: Accessible.EditableText
            Accessible.name: qsTr("New note for %1").arg(dn.dayLabel)
            onAccepted: dn.submit()
            Keys.onEscapePressed: { text = ""; dn.host.forceActiveFocus() }
        }
        HubText {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text && !input.activeFocus
            text: qsTr("Write a note for this date… (start with 14:30 for a reminder)")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeLg
            Accessible.ignored: true
        }
        HoverHandler { cursorShape: Qt.IBeamCursor }
    }
    Rectangle { width: parent.width; height: 1; color: input.activeFocus ? Theme.signal : Theme.hairline }
    HubText {
        topPadding: 4
        width: parent.width
        height: 17
        text: dn.status
        color: dn.status.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary
        font.family: Theme.fontMono
        font.pixelSize: Theme.sizeSm
        Accessible.role: Accessible.StatusBar
    }
}

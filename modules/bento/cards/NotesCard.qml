pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// NotesCard — notes in two stores, chosen by the ‹ date › row (Ui.noteDay; a day clicked in the Calendar card sets it):
// no date = scratch lines and to-dos (NotesService, notes.json: capture grammar "[] todo", "@fri 14:30"; inline edit,
// pin, check-off, delete); a date = that day's calendar notes (TimeService, time.json; "14:30 text" also sets a
// reminder) plus notes.json items dated that day. Both survive restarts.
ColumnLayout {
    id: root
    required property var panel

    spacing: 4

    readonly property string day: Ui.noteDay
    readonly property string dayLabel: root.day ? root.dayDate(root.day).toLocaleDateString(ChronoService.locale, "ddd d MMM") : ""
    readonly property var dated: { TimeService.notes; NotesService.items; return root.day ? TimeService.notesFor(root.day).concat(NotesService.onDay(root.day)) : [] }
    readonly property var lines: NotesService.items.filter(n => n.kind === "scratch" || n.kind === "todo")
    property string status: ""
    onDayChanged: root.status = ""

    function dayDate(key) { const p = String(key).split("-").map(Number); return new Date(p[0], p[1] - 1, p[2]) }
    function shiftDay(delta) {
        const base = root.day ? root.dayDate(root.day) : ChronoService.zoned(new Date())
        Ui.noteDay = TimeService.dayKey(new Date(base.getFullYear(), base.getMonth(), base.getDate() + delta))
    }
    function submitNew() {
        const raw = newInput.text.trim()
        let added = false
        if (raw && !root.day) {
            const r = NotesService.capture(raw, "line")
            root.status = r.message
            if (r.ok) { newInput.clear(); added = true }
        }
        else if (raw) {
            const m = raw.match(/^(\d{1,2}[:.]\d{2})\s+(.+)$/)
            const ok = m ? TimeService.addNote(root.day, m[2], m[1].replace(".", ":")) : TimeService.addNote(root.day, raw, "")
            if (ok) { newInput.clear(); added = true; root.status = m ? qsTr("Saved, reminder at %1").arg(m[1]) : qsTr("Saved for %1").arg(root.dayLabel) }
            else root.status = "[!] " + qsTr("Not saved: check the time (HH:MM)")
        }
        if (added && root.panel && root.panel.boxItem && root.panel.boxItem.burstAt) root.panel.boxItem.burstAt(newInput, 36)
        newInput.forceActiveFocus()
    }

    RowLayout {   // ‹ date ›
        spacing: 4
        Layout.fillWidth: true
        BentoLabel {
            text: "‹"
            font.pixelSize: Theme.sizeMd
            color: prevDay.containsMouse ? Theme.text : Theme.textSecondary
            PanelAction { id: prevDay; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; label: qsTr("Previous day"); cursorShape: Qt.PointingHandCursor; onActivated: root.shiftDay(-1) }
        }
        BentoLabel {
            text: root.day ? root.dayLabel : qsTr("Notes without a date")
            font.pixelSize: Theme.sizeRead
            color: root.day ? Theme.signalInk : Theme.textSecondary
            horizontalAlignment: Text.AlignHCenter
            Layout.fillWidth: true
            PanelAction {
                anchors.fill: parent
                label: root.day ? qsTr("Notes for %1. Activate for undated notes").arg(root.dayLabel) : qsTr("Undated notes. Activate to write for today")
                cursorShape: Qt.PointingHandCursor
                onActivated: Ui.noteDay = root.day ? "" : TimeService.dayKey(ChronoService.zoned(new Date()))
            }
        }
        BentoLabel {
            text: "›"
            font.pixelSize: Theme.sizeMd
            color: nextDay.containsMouse ? Theme.text : Theme.textSecondary
            PanelAction { id: nextDay; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; label: qsTr("Next day"); cursorShape: Qt.PointingHandCursor; onActivated: root.shiftDay(1) }
        }
        BentoPillChip {
            iconName: "region"
            compact: true
            label: qsTr("Open the notes")
            onActivated: { root.panel.requestClose(); Ui.notesOpen = true }
        }
    }

    RowLayout {
        spacing: 4
        Layout.fillWidth: true

        Rectangle {
            implicitHeight: 28
            radius: Theme.corner(6)
            color: Theme.base
            border.width: 1
            border.color: newInput.activeFocus ? Theme.signal : Theme.outline
            Layout.fillWidth: true

            TextInput {
                id: newInput
                property bool heldFocus: false
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: Theme.sizeMd
                clip: true
                activeFocusOnTab: true
                anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6
                Accessible.role: Accessible.EditableText
                Accessible.name: root.day ? qsTr("New note for %1").arg(root.dayLabel) : qsTr("New note")
                onActiveFocusChanged: {
                    if (activeFocus === heldFocus) return
                    heldFocus = activeFocus
                    if (root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(activeFocus)
                }
                Keys.onEscapePressed: focus = false
                onAccepted: root.submitNew()
                Component.onDestruction: if (heldFocus && root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(false)

                BentoLabel {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: !newInput.text && !newInput.activeFocus
                    text: root.day ? qsTr("Note for %1 (14:30 first = reminder)").arg(root.dayLabel) : qsTr("Add a note")
                    font.pixelSize: Theme.sizeMd
                    color: Theme.textSecondary
                }
            }
        }

        BentoPillChip {
            iconName: "plus"
            implicitWidth: 28
            implicitHeight: 28
            label: qsTr("Add note")
            onActivated: root.submitNew()
        }
    }

    BentoFault { message: root.status.indexOf("[!]") === 0 ? root.status.slice(4) : NotesService.saveError }
    BentoLabel {
        visible: root.status !== "" && root.status.indexOf("[!]") !== 0
        text: root.status
        font.pixelSize: Theme.sizeRead
        color: Theme.textSecondary
        Layout.fillWidth: true
    }

    Flickable {
        id: listFlick
        implicitHeight: Math.min(340, Math.max(46, notesCol.implicitHeight))
        contentHeight: notesCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Layout.fillWidth: true

        ColumnLayout {
            id: notesCol
            width: listFlick.width
            spacing: 4

            BentoLabel {
                visible: root.day ? root.dated.length === 0 : root.lines.length === 0
                text: root.day ? qsTr("No notes for this day. Type above.") : qsTr("No notes yet. Type above.")
                font.pixelSize: Theme.sizeRead
                color: Theme.muted
                Layout.fillWidth: true
            }

            Repeater {   // the chosen day's notes (TimeService)
                model: root.day ? root.dated : []
                Rectangle {
                    id: dayRow
                    required property var modelData
                    implicitHeight: 26
                    radius: Theme.corner(6)
                    color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
                    border.width: 1
                    border.color: Theme.outline
                    Layout.fillWidth: true
                    clip: true
                    InkPointerReaction { z: 0; radius: Theme.corner(6); showRail: false }
                    RowLayout {
                        spacing: 4
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        BentoLabel {
                            visible: dayRow.modelData.remindAt > 0
                            text: dayRow.modelData.remindAt > 0 ? Qt.formatTime(new Date(dayRow.modelData.remindAt), ChronoService.timeFormat(false)) : ""
                            font.pixelSize: Theme.sizeRead
                            color: dayRow.modelData.fired ? Theme.muted : Theme.textSecondary
                        }
                        BentoLabel {
                            text: dayRow.modelData.text
                            font { pixelSize: Theme.sizeRead; weight: Font.Normal; strikeout: dayRow.modelData.done === true }
                            color: dayRow.modelData.done === true ? Theme.muted : Theme.text
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        BentoLabel {
                            text: "×"
                            font.pixelSize: Theme.sizeRead
                            color: dayDel.containsMouse ? Theme.warning : Theme.muted
                            PanelAction { id: dayDel; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; label: qsTr("Delete note: %1").arg(dayRow.modelData.text); cursorShape: Qt.PointingHandCursor; onActivated: dayRow.modelData.kind ? NotesService.remove(dayRow.modelData.id) : TimeService.removeNote(dayRow.modelData.id) }
                        }
                    }
                }
            }

            Repeater {   // undated scratchpad
                model: root.day ? [] : root.lines
                Rectangle {
                    id: noteRow
                    required property var modelData
                    property bool editing: false
                    implicitHeight: 26
                    radius: Theme.corner(6)
                    color: noteRow.modelData.pinned ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.12) : Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.72)
                    border.width: 1
                    border.color: noteEdit.activeFocus || noteRow.modelData.pinned ? Theme.signal : Theme.outline
                    Layout.fillWidth: true
                    clip: true
                    InkPointerReaction { z: 0; radius: Theme.corner(6); selected: noteRow.modelData.pinned; showRail: noteRow.modelData.pinned }

                    RowLayout {
                        spacing: 4
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }

                        BentoLabel {
                            text: noteRow.modelData.pinned ? "★" : "·"
                            font.pixelSize: Theme.sizeRead
                            color: noteRow.modelData.pinned ? Theme.signalInk : Theme.muted
                            PanelAction { anchors.fill: parent; anchors.margins: -3; label: qsTr("Pin note"); cursorShape: Qt.PointingHandCursor; onActivated: NotesService.togglePin(noteRow.modelData.id) }
                        }

                        BentoLabel {
                            text: noteRow.modelData.done ? "✓" : "○"
                            font.pixelSize: Theme.sizeRead
                            color: noteRow.modelData.done ? Theme.nominal : Theme.textSecondary
                            PanelAction { anchors.fill: parent; anchors.margins: -3; label: qsTr("Toggle note done"); cursorShape: Qt.PointingHandCursor; onActivated: NotesService.toggleDone(noteRow.modelData.id) }
                        }

                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            BentoLabel {
                                anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                visible: !noteRow.editing
                                text: noteRow.modelData.text
                                color: noteRow.modelData.done ? Theme.muted : Theme.text
                                font { pixelSize: Theme.sizeRead; weight: Font.Normal; strikeout: noteRow.modelData.done }
                                PanelAction {
                                    anchors.fill: parent
                                    label: qsTr("Edit note")
                                    cursorShape: Qt.IBeamCursor
                                    onActivated: {
                                        noteEdit.text = noteRow.modelData.text
                                        noteRow.editing = true
                                        noteEdit.forceActiveFocus()
                                        noteEdit.selectAll()
                                    }
                                }
                            }
                            TextInput {
                                id: noteEdit
                                property bool heldFocus: false
                                anchors.fill: parent; verticalAlignment: TextInput.AlignVCenter
                                visible: noteRow.editing
                                Accessible.name: qsTr("Edit note")
                                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                                font.family: Theme.font; font.pixelSize: Theme.sizeRead
                                clip: true
                                onActiveFocusChanged: {
                                    if (activeFocus !== heldFocus) {
                                        heldFocus = activeFocus
                                        if (root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(activeFocus)
                                    }
                                    if (!activeFocus && noteRow.editing) {
                                        const draft = text
                                        noteRow.editing = false
                                        NotesService.update(noteRow.modelData.id, { text: draft })
                                    }
                                }
                                Keys.onEscapePressed: { noteRow.editing = false; focus = false }
                                onAccepted: {
                                    const draft = text
                                    noteRow.editing = false
                                    NotesService.update(noteRow.modelData.id, { text: draft })
                                    newInput.forceActiveFocus()
                                }
                                Component.onDestruction: if (heldFocus && root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(false)
                            }
                        }

                        BentoLabel {
                            text: "×"
                            font.pixelSize: Theme.sizeRead
                            color: delHit.containsMouse ? Theme.warning : Theme.muted
                            PanelAction { id: delHit; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; label: qsTr("Delete note"); cursorShape: Qt.PointingHandCursor; onActivated: NotesService.remove(noteRow.modelData.id) }
                        }
                    }
                }
            }
        }
    }
}

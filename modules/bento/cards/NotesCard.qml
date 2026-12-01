pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento

// NotesCard — built-in persistent scratchpad (add, inline edit, pin, check-off, delete).
ColumnLayout {
    id: root
    required property var panel

    spacing: 5

    function submitNew() {
        if (ControlCenterService.addNote(newInput.text)) newInput.clear()
        newInput.forceActiveFocus()
    }

    RowLayout {
        spacing: 5
        Layout.fillWidth: true

        Rectangle {
            implicitHeight: 24
            radius: 3
            color: Theme.surface
            border.width: 1
            border.color: newInput.activeFocus ? Theme.signal : Theme.hairline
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
                Accessible.name: qsTr("New note")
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
                    text: qsTr("Add a note")
                    font.pixelSize: Theme.sizeMd
                    color: Theme.textSecondary
                }
            }
        }

        Rectangle {
            implicitWidth: 24; implicitHeight: 24
            radius: 3
            color: addHit.containsMouse ? Theme.elevated : Theme.surface
            border.width: 1; border.color: addHit.activeFocus ? Theme.signal : Theme.hairline
            BentoLabel { anchors.centerIn: parent; text: "+"; font.pixelSize: Theme.sizeMd }
            PanelAction {
                id: addHit
                anchors.fill: parent; hoverEnabled: true; label: qsTr("Add note")
                cursorShape: Qt.PointingHandCursor
                onActivated: root.submitNew()
            }
        }
    }

    BentoFault { message: ControlCenterService.noteSaveError }

    Flickable {
        id: listFlick
        implicitHeight: Math.min(136, Math.max(46, notesCol.implicitHeight))
        contentHeight: notesCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Layout.fillWidth: true

        ColumnLayout {
            id: notesCol
            width: listFlick.width
            spacing: 4

            BentoLabel {
                visible: ControlCenterService.notes.length === 0
                text: "NO NOTES YET — TYPE ABOVE"
                font.pixelSize: Theme.sizeXs
                color: Theme.muted
                Layout.fillWidth: true
            }

            Repeater {
                model: ControlCenterService.notes
                Rectangle {
                    id: noteRow
                    required property var modelData
                    property bool editing: false
                    implicitHeight: 24
                    radius: 3
                    color: noteRow.modelData.pinned ? Theme.elevated : Theme.surface
                    border.width: 1
                    border.color: noteEdit.activeFocus || noteRow.modelData.pinned ? Theme.signal : Theme.hairline
                    Layout.fillWidth: true

                    RowLayout {
                        spacing: 5
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }

                        BentoLabel {
                            text: noteRow.modelData.pinned ? "★" : "·"
                            font.pixelSize: Theme.sizeSm
                            color: noteRow.modelData.pinned ? Theme.signal : Theme.muted
                            PanelAction { anchors.fill: parent; anchors.margins: -3; label: qsTr("Pin note"); cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.toggleNotePin(noteRow.modelData.id) }
                        }

                        BentoLabel {
                            text: noteRow.modelData.done ? "✓" : "○"
                            font.pixelSize: Theme.sizeXs
                            color: noteRow.modelData.done ? Theme.nominal : Theme.textSecondary
                            PanelAction { anchors.fill: parent; anchors.margins: -3; label: qsTr("Toggle note done"); cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.toggleNoteDone(noteRow.modelData.id) }
                        }

                        Item {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            BentoLabel {
                                anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                visible: !noteRow.editing
                                text: noteRow.modelData.text
                                color: noteRow.modelData.done ? Theme.muted : Theme.text
                                font { pixelSize: Theme.sizeSm; weight: Font.Normal; strikeout: noteRow.modelData.done }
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
                                font.family: Theme.font; font.pixelSize: Theme.sizeSm
                                clip: true
                                onActiveFocusChanged: {
                                    if (activeFocus !== heldFocus) {
                                        heldFocus = activeFocus
                                        if (root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(activeFocus)
                                    }
                                    if (!activeFocus && noteRow.editing) {
                                        const draft = text
                                        noteRow.editing = false
                                        ControlCenterService.updateNote(noteRow.modelData.id, draft)
                                    }
                                }
                                Keys.onEscapePressed: { noteRow.editing = false; focus = false }
                                onAccepted: {
                                    const draft = text
                                    noteRow.editing = false
                                    ControlCenterService.updateNote(noteRow.modelData.id, draft)
                                    newInput.forceActiveFocus()
                                }
                                Component.onDestruction: if (heldFocus && root.panel && root.panel.registerTextFocus) root.panel.registerTextFocus(false)
                            }
                        }

                        BentoLabel {
                            text: "×"
                            font.pixelSize: Theme.sizeSm
                            color: delHit.containsMouse ? Theme.warning : Theme.muted
                            PanelAction { id: delHit; anchors.fill: parent; anchors.margins: -3; hoverEnabled: true; label: qsTr("Delete note"); cursorShape: Qt.PointingHandCursor; onActivated: ControlCenterService.deleteNote(noteRow.modelData.id) }
                        }
                    }
                }
            }
        }
    }
}

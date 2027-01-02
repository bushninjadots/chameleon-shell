pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.services
import qs.components
import qs.modules.bento
import "ControlCenterLayout.js" as LayoutMath

// BentoMonoDesk — frameless DESK lens for BentoMonolith: borderless editorial month calendar
// separated by a vertical fading hairline from an underlined Inkform Scratchpad.
RowLayout {
    id: root
    required property var slab
    required property var panel

    property date now: new Date()
    property int viewYear: zonedNow.getFullYear()
    property int viewMonth: zonedNow.getMonth()
    readonly property date zonedNow: ChronoService.zoned(root.now)
    readonly property string todayKey: Qt.formatDate(root.zonedNow, "yyyy-MM-dd")
    readonly property var cells: LayoutMath.monthGrid(root.viewYear, root.viewMonth, new Date(root.todayKey + "T12:00:00"))
    readonly property var noteDays: NotesService.days
    readonly property string monthLabel: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")

    readonly property string day: Ui.noteDay
    readonly property string dayLabel: root.day ? root.dayDate(root.day).toLocaleDateString(ChronoService.locale, "ddd d MMM") : ""
    readonly property var dated: { TimeService.notes; NotesService.items; return root.day ? TimeService.notesFor(root.day).concat(NotesService.onDay(root.day)) : [] }
    readonly property var lines: NotesService.items.filter(n => n.kind === "scratch" || n.kind === "todo")
    property string status: ""
    onDayChanged: root.status = ""
    onVisibleChanged: if (visible) root.now = new Date()

    spacing: 12

    function stepMonth(delta) {
        const d = new Date(root.viewYear, root.viewMonth + delta, 1)
        root.viewYear = d.getFullYear(); root.viewMonth = d.getMonth()
    }
    function jumpToday() {
        const z = ChronoService.zoned(new Date())
        root.now = new Date(); root.viewYear = z.getFullYear(); root.viewMonth = z.getMonth()
    }
    function dayDate(key) { const p = String(key).split("-").map(Number); return new Date(p[0], p[1] - 1, p[2]) }
    function submitNew() {
        const raw = newInput.text.trim()
        let added = false
        if (raw && !root.day) {
            const r = NotesService.capture(raw, "line")
            root.status = r.message
            if (r.ok) { newInput.clear(); added = true }
        } else if (raw) {
            const m = raw.match(/^(\d{1,2}[:.]\d{2})\s+(.+)$/)
            const ok = m ? TimeService.addNote(root.day, m[2], m[1].replace(".", ":")) : TimeService.addNote(root.day, raw, "")
            if (ok) { newInput.clear(); added = true; root.status = m ? qsTr("Saved, reminder at %1").arg(m[1]) : qsTr("Saved for %1").arg(root.dayLabel) }
            else root.status = "[!] " + qsTr("Check the time (HH:MM)")
        }
        if (added && root.slab?.burstAt) root.slab.burstAt(newInput, 30)
        newInput.forceActiveFocus()
    }

    // Left half: Borderless editorial month calendar
    ColumnLayout {
        Layout.preferredWidth: 210
        Layout.fillHeight: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            BentoLabel {
                text: root.monthLabel
                font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeText; font.weight: Font.Bold
                color: Theme.text; Layout.fillWidth: true
                PanelAction { anchors.fill: parent; label: qsTr("Jump to current month"); cursorShape: Qt.PointingHandCursor; onActivated: root.jumpToday() }
            }
            BentoLabel {
                text: "‹"; font.pixelSize: Theme.sizeMd
                color: prevHit.containsMouse ? Theme.text : Theme.textSecondary
                PanelAction { id: prevHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Previous month"); onActivated: root.stepMonth(-1) }
            }
            BentoLabel {
                text: "›"; font.pixelSize: Theme.sizeMd
                color: nextHit.containsMouse ? Theme.text : Theme.textSecondary
                PanelAction { id: nextHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Next month"); onActivated: root.stepMonth(1) }
            }
        }

        GridLayout {
            columns: 7; rowSpacing: 4; columnSpacing: 2; Layout.fillWidth: true

            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                BentoLabel {
                    required property string modelData
                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                    text: modelData; font.pixelSize: Theme.sizeRead; color: Theme.muted
                }
            }

            Repeater {
                model: root.cells
                Item {
                    id: dayCell
                    required property var modelData
                    readonly property string key: TimeService.dayKey(dayCell.modelData.date)
                    readonly property bool chosen: dayCell.key === Ui.noteDay
                    Layout.fillWidth: true; implicitHeight: 24

                    Rectangle {
                        anchors.centerIn: parent; width: 22; height: 22; radius: 11
                        color: dayCell.chosen ? Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.22)
                             : dayHit.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.6) : "transparent"
                        border.width: dayCell.modelData.isToday || dayCell.chosen ? 1.5 : 0
                        border.color: Theme.signal
                    }
                    BentoLabel {
                        anchors.centerIn: parent
                        text: String(dayCell.modelData.day)
                        color: dayCell.modelData.isToday || dayCell.chosen ? Theme.text
                             : dayCell.modelData.inMonth ? Theme.textSecondary : Theme.muted
                        font { pixelSize: Theme.sizeRead; weight: dayCell.modelData.isToday || dayCell.chosen ? Font.Bold : Font.Medium }
                    }
                    Rectangle {
                        visible: root.noteDays[dayCell.key] === true
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 1 }
                        width: 3; height: 3; radius: 1.5; color: Theme.prismPrimary
                    }
                    PanelAction {
                        id: dayHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        label: qsTr("Notes for %1").arg(Qt.formatDate(dayCell.modelData.date, "ddd dd MMM"))
                        onActivated: Ui.noteDay = dayCell.chosen ? "" : dayCell.key
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        RowLayout {
            Layout.fillWidth: true; spacing: 10
            BentoLabel {
                visible: ControlCenterService.calendarPath.length > 0 || Ui.noteDay.length > 0
                text: qsTr("Agenda ›"); font.pixelSize: Theme.sizeRead
                color: agendaHit.containsMouse || agendaHit.activeFocus ? Theme.signalInk : Theme.textSecondary
                PanelAction {
                    id: agendaHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    label: qsTr("Open calendar agenda")
                    onActivated: root.panel.openAgenda(Ui.noteDay ? new Date(Ui.noteDay + "T12:00:00") : root.zonedNow, agendaHit)
                }
            }
            Item { Layout.fillWidth: true }
            BentoLabel {
                text: qsTr("Widgets ›"); font.pixelSize: Theme.sizeRead
                color: widgetHit.containsMouse || widgetHit.activeFocus ? Theme.signalInk : Theme.textSecondary
                PanelAction {
                    id: widgetHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    label: qsTr("Edit desktop widgets")
                    onActivated: { root.panel.requestClose(); WidgetLayoutService.editMode = true }
                }
            }
        }
    }

    // Vertical fading hairline separator
    Rectangle {
        Layout.preferredWidth: 1; Layout.fillHeight: true; opacity: 0.65
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.15; color: Theme.hairline }
            GradientStop { position: 0.85; color: Theme.hairline }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Right half: Frameless Inkform Scratchpad
    ColumnLayout {
        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8

        RowLayout {
            Layout.fillWidth: true; spacing: 6
            BentoLabel {
                Layout.fillWidth: true
                text: root.day ? root.dayLabel : qsTr("Notes without a date")
                font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeText; font.weight: Font.Bold
                color: root.day ? Theme.signalInk : Theme.text
                PanelAction {
                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    label: root.day ? qsTr("Return to undated scratchpad") : qsTr("Filter notes to today")
                    onActivated: Ui.noteDay = root.day ? "" : TimeService.dayKey(ChronoService.zoned(new Date()))
                }
            }
            BentoLabel {
                visible: root.day !== ""
                text: "×"; font.pixelSize: Theme.sizeMd
                color: clearDayHit.containsMouse ? Theme.signalInk : Theme.muted
                PanelAction { id: clearDayHit; anchors.fill: parent; anchors.margins: -5; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; label: qsTr("Clear date filter"); onActivated: Ui.noteDay = "" }
            }
            Item {
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                LineIcon {
                    anchors.centerIn: parent; width: 12; height: 12; name: "region"
                    color: expandHit.containsMouse ? Theme.signal : Theme.textSecondary
                }
                PanelAction {
                    id: expandHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    label: qsTr("Open the notes")
                    onActivated: { root.panel.requestClose(); Ui.notesOpen = true }
                }
            }
        }

        // Bottom-underlined frameless capture field
        Item {
            Layout.fillWidth: true; implicitHeight: 28
            TextInput {
                id: newInput
                property bool heldFocus: false
                anchors { fill: parent; bottomMargin: 3 }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; selectionColor: Theme.signal; selectedTextColor: Theme.base
                font.family: Theme.font; font.pixelSize: Theme.sizeMd; clip: true; activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: root.day ? qsTr("Capture note for %1").arg(root.dayLabel) : qsTr("Capture quick note")
                onActiveFocusChanged: {
                    if (activeFocus === heldFocus) return
                    heldFocus = activeFocus
                    if (root.panel?.registerTextFocus) root.panel.registerTextFocus(activeFocus)
                }
                Keys.onEscapePressed: focus = false
                onAccepted: root.submitNew()
                Component.onDestruction: if (heldFocus && root.panel?.registerTextFocus) root.panel.registerTextFocus(false)

                BentoLabel {
                    anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                    visible: !newInput.text && !newInput.activeFocus
                    text: root.day ? qsTr("+ Note for %1…").arg(root.dayLabel) : qsTr("+ Capture quick note…")
                    font.pixelSize: Theme.sizeText; color: Theme.muted
                }
            }
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: newInput.activeFocus ? 1.5 : 1
                color: newInput.activeFocus ? Theme.signal : Theme.hairline
            }
        }

        BentoLabel {
            visible: root.status !== "" || NotesService.saveError !== ""
            text: root.status || NotesService.saveError
            font.pixelSize: Theme.sizeRead
            color: root.status.indexOf("[!]") === 0 ? Theme.warning : Theme.textSecondary
            Layout.fillWidth: true
        }

        Flickable {
            id: notesFlick
            Layout.fillWidth: true; Layout.fillHeight: true
            contentHeight: notesCol.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
                contentItem: Rectangle { implicitWidth: 2; color: Theme.textSecondary }
                visible: notesFlick.contentHeight > notesFlick.height; active: visible
            }

            ColumnLayout {
                id: notesCol
                width: notesFlick.width; spacing: 4

                BentoLabel {
                    visible: root.day ? root.dated.length === 0 : root.lines.length === 0
                    text: root.day ? qsTr("No notes for this day yet.") : qsTr("Scratchpad clear.")
                    font.pixelSize: Theme.sizeRead; color: Theme.muted
                }

                Repeater {
                    model: root.day ? root.dated : root.lines
                    Item {
                        id: noteItem
                        required property var modelData
                        Layout.fillWidth: true; implicitHeight: 28

                        InkPointerReaction { z: 0; radius: Theme.corner(4); selected: !root.day && noteItem.modelData.pinned === true; showRail: false }

                        // Permanent delicate left ink caret matching Arrival concept
                        Rectangle {
                            readonly property bool lit: (!root.day && noteItem.modelData.pinned === true) || noteActHover.hovered
                            anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: 1 }
                            width: 1.5; height: 14; radius: 1
                            color: lit ? Theme.signal : Theme.hairline
                            opacity: lit ? 1.0 : 0.45
                            Behavior on opacity { NumberAnimation { duration: Theme.animQuick } }
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 4 }
                            spacing: 6
                            BentoLabel {
                                visible: !root.day || noteItem.modelData.remindAt > 0
                                text: root.day ? Qt.formatTime(new Date(noteItem.modelData.remindAt), ChronoService.timeFormat(false))
                                    : (noteItem.modelData.done ? "✓" : "○")
                                font.pixelSize: Theme.sizeRead
                                color: noteItem.modelData.done ? Theme.nominal : Theme.muted
                                PanelAction {
                                    anchors.fill: parent; anchors.margins: -4; enabled: !root.day
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    label: qsTr("Toggle note done")
                                    onActivated: NotesService.toggleDone(noteItem.modelData.id)
                                }
                            }
                            BentoLabel {
                                Layout.fillWidth: true
                                text: noteItem.modelData.text
                                font { pixelSize: Theme.sizeText; strikeout: noteItem.modelData.done === true }
                                color: noteItem.modelData.done === true ? Theme.muted : Theme.text
                                elide: Text.ElideRight
                            }
                            BentoLabel {
                                text: "×"; font.pixelSize: Theme.sizeText
                                color: delAct.containsMouse ? Theme.warning : Theme.muted
                                opacity: delAct.containsMouse || noteActHover.hovered ? 1.0 : 0.4
                                PanelAction {
                                    id: delAct; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    label: qsTr("Delete note")
                                    onActivated: (root.day && !noteItem.modelData.kind) ? TimeService.removeNote(noteItem.modelData.id) : NotesService.remove(noteItem.modelData.id)
                                }
                            }
                        }
                        HoverHandler { id: noteActHover; blocking: false }
                    }
                }
            }
        }
    }
}

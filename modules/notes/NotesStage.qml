pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components
import qs.modules.bento
import qs.modules.launcher
import "../inkfx"
import "../../services/notes/NotesLogic.js" as N

// NotesStage — the Inkform Notes stage (InkformStage's sibling): blurred translucent backdrop, faint InkformSilk, the
// launcher's ink ring forming the typed line on the left, NotesList on the right (NotesEditor in its place while an
// item is open: openId), NotesDayRibbon along the bottom (it picks Ui.noteDay and shows the Days tab).
// The field speaks NotesLogic's capture grammar: Enter = a line (Tab first, or "[] ", = a to-do), Shift+Enter = a note
// (opened in the editor), "@fri 14:30" dates it; the hint under it shows what Enter will do.
// A refused save keeps the text and shows the "[!]" fault in amber. Focus: the field on open; Down / Ctrl+J into the list.
// Unsaved text survives a close (Ui.noteDraft); Esc in a typed field clears it as one undoable edit (Ctrl+Z brings it back).
// With nothing to undo in the field, Ctrl+Z there takes back a repeat advance the list still offers (NotesList.advanceUndo).
// Ui.noteOpenId (set by the Margin) opens that item in the editor on open, then is cleared; a refused editor save wins.
Item {
    id: stage
    property alias captureField: field
    property alias list: notesList
    property bool todo: false                 // Tab flips between the tab's default capture kind and to-do/scratch
    property string message: ""               // NotesService.capture's last answer
    property bool fault: false
    property string openId: ""                // the item open in the editor ("" = the list shows)
    property string typed: ""                 // field.text, kept on the root: children may be gone at destruction
    property string todayKey: TimeService.dayKey(new Date())   // refreshed at midnight while shown (Days tab, ribbon)
    property double parseNow: Date.now()
    readonly property string baseMode: notesList.tab === "todo" ? "todo" : notesList.tab === "note" ? "note" : "line"
    readonly property string mode: todo ? (baseMode === "todo" ? "line" : "todo") : baseMode
    readonly property string placeholder: notesList.tab === "todo" ? qsTr("To-do")
        : notesList.tab === "note" ? qsTr("Note")
        : notesList.tab === "days" ? qsTr("Day") : qsTr("Jot")
    function captureInput(raw, m, now) {
        if (notesList.tab !== "days" || raw.trim() === "") return raw
        const p = N.parseCapture(raw, m, now)
        return p.ok && !p.day ? (raw.trim() + " @" + notesList.day) : raw
    }
    readonly property var parsed: N.parseCapture(captureInput(field.text, mode, parseNow), mode, parseNow)
    // a fault first, then a "[!]" in the typing, then a store fault (a refused toggle / remove), then the saved answer
    readonly property string status: fault ? message
        : parsed.hint.indexOf("[!]") === 0 ? parsed.hint
        : NotesService.saveError ? "[!] " + NotesService.saveError
        : message || parsed.hint
        || (notesList.tab === "todo" ? qsTr("⏎ ADDS TO-DO · TAB SCRATCH · ⇧⏎ NOTE · @FRI 14:30 DATES IT")
          : notesList.tab === "note" ? qsTr("⏎ ADDS NOTE · ⇧⏎ NOTE + EDIT · TAB TO-DO · @FRI 14:30 DATES IT")
          : notesList.tab === "days" ? qsTr("⏎ ADDS TO %1 · TAB TO-DO · ⇧⏎ NOTE").arg(N.dayLabel(notesList.day))
          : qsTr("⏎ SAVES · TAB TO-DO · ⇧⏎ NOTE · @FRI 14:30 DATES IT"))
    signal dismissRequested()

    function focusField() { field.forceActiveFocus() }
    function clearField() { field.selectAll(); field.remove(0, field.length) }   // not text = "": that wipes the undo history
    function openEditor(id) { openId = id; Qt.callLater(editor.focusBody) }
    function editorClosed(msg) {   // the editor saved (or was told to discard); its last word goes to the status line
        if (msg !== "") { message = msg; fault = msg.indexOf("[!]") === 0 }
        openId = ""
        if (notesList.rows.length) notesList.enter()
        else focusField()
    }
    function openUp() {
        const want = Ui.noteOpenId
        Ui.noteOpenId = ""
        restoreDraft()
        const n = openId === "" && want !== "" ? NotesService.items.find(x => x.id === want) : null
        if (n) { notesList.tab = n.kind; notesList.selectedId = n.id; openId = n.id }
        if (openId !== "") editor.focusBody(); else focusField()
    }
    function restoreDraft() {   // any editor saves refused before the last close: back in the editor (or the field)
        const drafts = Ui.noteEditorDrafts || {}
        const keys = Object.keys(drafts)
        if (!keys.length) return
        for (let i = 0; i < keys.length; i++) {
            const d = drafts[keys[i]]
            if (NotesService.items.some(n => n.id === d.id)) { openId = d.id; editor.restoreDraft(d); return }
            Ui.clearEditorDraft(d.id)
            if (field.text === "") field.text = [d.title, d.body].filter(s => s.trim() !== "").join(" ").replace(/\s*\n\s*/g, " ")
        }
    }
    function refreshToday() { parseNow = Date.now(); todayKey = TimeService.dayKey(new Date()); midnight.interval = N.msToMidnight(parseNow) + 500 }
    function tabKey(e) {   // Ctrl+Tab / Ctrl+Shift+Tab switch tabs wherever focus is
        if (!(e.modifiers & Qt.ControlModifier) || (e.key !== Qt.Key_Tab && e.key !== Qt.Key_Backtab)) return false
        e.accepted = true
        if (openId !== "" && !editor.leave(false)) return true   // a refused save keeps the editor open, "[!]" shown
        notesList.cycleTab(e.key === Qt.Key_Backtab || (e.modifiers & Qt.ShiftModifier) ? -1 : 1)
        return true
    }
    function submit(asNote) {
        const text = field.text
        if (text.trim() === "") return
        const now = Date.now(), m = asNote ? "note" : mode
        const raw = asNote ? text : captureInput(text, m, now)
        const p = N.parseCapture(raw, m, now), r = NotesService.capture(raw, m)
        if (!r.ok) { message = r.message; fault = true; return }   // keep the text: fix it or retry
        field.text = ""; todo = false; message = r.message
        notesList.flashCount(notesList.tab === "days" && p.day ? "days" : (p.kind === "scratch" && p.day ? "days" : p.kind))
        silk.kick(1)
        if (asNote && r.id) { notesList.tab = "note"; notesList.selectedId = r.id; openEditor(r.id) }
    }

    // the window is only created while Ui.notesOpen; openT eases the card in
    readonly property bool shown: visible && !!Window.window && Window.window.visible
    property real openT: 0
    Behavior on openT { NumberAnimation { duration: Theme.animMs(220); easing.type: Easing.OutCubic } }
    onShownChanged: { if (shown) refreshToday(); else editor.park() }   // the stage hides: nothing typed is lost
    Timer { id: midnight; interval: 60000; repeat: true; running: stage.shown; onTriggered: stage.refreshToday() }   // a clock, not motion
    Timer { id: parseTick; interval: 60000; repeat: true; running: stage.shown; onTriggered: stage.parseNow = Date.now() }
    Component.onCompleted: {
        refreshToday()
        openT = 1
        if (Ui.noteDraft !== "") { field.text = Ui.noteDraft; Ui.noteDraft = "" }   // last close's text, or Shift+Enter from capture
        Qt.callLater(stage.openUp)   // after every child's onCompleted (the editor loads itself there)
    }
    Component.onDestruction: if (typed.trim() !== "") Ui.noteDraft = typed   // closed without Enter: the next open restores it

    Accessible.role: Accessible.Dialog
    Accessible.name: qsTr("Inkform notes")
    Keys.onPressed: e => stage.tabKey(e)   // keys the field and the list leave unhandled bubble up here

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, Hypr.blurEnabled ? Math.max(0.54, Theme.hudScrimAlpha, Math.min(0.84, 0.34 + Theme.zoneLuma("center") * 0.52)) : 0.88)
        TapHandler { onTapped: stage.dismissRequested() }
    }
    InkformSilk { id: silk; anchors.fill: parent; shown: stage.shown; openT: stage.openT; query: field.text }
    WallpaperTex { id: orbWallTex; wallpaperPath: stage.shown && !Theme.reducedMotion ? WallpaperService.current : "" }

    Item {
        width: Math.min(1160, Math.max(680, parent.width - 72))
        height: Math.min(548, Math.max(428, parent.height - 92))
        anchors.centerIn: parent
        opacity: stage.openT
        scale: Theme.reducedMotion ? 1.0 : (0.975 + 0.025 * stage.openT)
        MouseArea { anchors.fill: parent; z: -1 }

        RowLayout {
            id: topHdr
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 36
            spacing: 10
            Item {
                Layout.preferredWidth: 22; Layout.preferredHeight: 22
                InkOrb {
                    cx: 11; cy: 11; orbR: 10.5
                    visible: stage.shown && !Theme.reducedMotion
                    time: silk.time
                    wallTex: orbWallTex
                }
                Rectangle {
                    visible: !stage.shown || Theme.reducedMotion
                    anchors.centerIn: parent; width: 14; height: 14; radius: 7
                    color: "transparent"; border.width: 1.5; border.color: Theme.prismPrimary
                    Rectangle { anchors.centerIn: parent; width: 4; height: 4; radius: 2; color: Theme.signal }
                }
            }
            LauncherLabel { text: qsTr("INKFORM NOTES"); color: Theme.text; font.family: Theme.fontDisplay; font.pixelSize: Theme.sizeLg; font.weight: Font.DemiBold; font.letterSpacing: 0.8 }
            Item { Layout.fillWidth: true }
            LauncherLabel { text: qsTr("%1 OPEN").arg(String(NotesService.openTodos).padStart(2, "0")); color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
            BentoPillChip {
                text: qsTr("SIDE")
                compact: true
                label: qsTr("Switch to Notes Side panel")
                onActivated: { Ui.notesOpen = false; Ui.notesSideOpen = true }
            }
            BentoPillChip {
                iconName: "close"
                compact: true
                label: qsTr("Close notes")
                onActivated: stage.dismissRequested()
            }
        }

        Item {
            id: stageBox
            anchors { left: parent.left; right: parent.right; top: topHdr.bottom; bottom: ribbonSlot.top; topMargin: 6; bottomMargin: 6 }

            Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }
            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; opacity: 0.55; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Theme.hairline } GradientStop { position: 1.0; color: "transparent" } } }

            InkformCanvas {
                anchors.fill: parent
                query: field.text
                scrollOffset: Math.max(0, fieldMeasure.advanceWidth - field.width + 6)
                editCursor: field.cursorPosition
                activeItem: null
                ringCx: stageBox.width * 0.285
                ringCy: stageBox.height * 0.50
                ringR: Math.min(stageBox.width * 0.17, stageBox.height * 0.34)
                wordX: fieldRow.x + fieldBox.x
                wordY: fieldRow.y
                wordH: fieldRow.height
                wordFontFamily: Theme.fontDisplay
                wordFontSize: Theme.sizeXl * 2
                iconX: fieldRow.x + glyphSpace.x + glyphSpace.width / 2
                iconY: fieldRow.y + glyphSpace.y + glyphSpace.height / 2
                iconSize: glyphSpace.height
                rowYs: stage.openId !== "" ? [] : notesList.visRowYs.map(y => y + notesList.y)
                rowStartX: notesList.x - 12
                selectedRowIndex: notesList.visSelIdx
            }

            Item {   // the capture line inside the ring (same geometry as the launcher's query row)
                id: fieldRow
                x: Math.round(stageBox.width * 0.04)
                y: Math.round((stageBox.height - height) * 0.50)
                width: Math.round(stageBox.width * 0.48)
                height: 74

                Item {
                    id: fieldBox
                    readonly property real textW: Math.max(12, Math.min(fieldRow.width - 96, fieldMeasure.advanceWidth + 6))
                    width: Math.min(fieldRow.width - 96, Math.max(88, textW))
                    x: Math.round(Math.max(0, (fieldRow.width - (width + 88)) * 0.5))
                    height: fieldRow.height

                    TextMetrics {
                        id: fieldMeasure
                        font: field.font
                        text: field.text.length > 0 ? field.text : stage.placeholder
                    }

                    TextInput {
                        id: field
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        color: Theme.text
                        selectionColor: Qt.rgba(Theme.signal.r, Theme.signal.g, Theme.signal.b, 0.30)
                        selectedTextColor: Theme.text
                        cursorVisible: false
                        clip: true
                        activeFocusOnTab: false
                        font { family: Theme.fontDisplay; pixelSize: Theme.sizeXl * 2; weight: Font.Medium; letterSpacing: -0.8 }
                        Accessible.role: Accessible.EditableText
                        Accessible.name: qsTr("Capture a note")
                        Accessible.description: stage.status
                        onTextChanged: {
                            stage.parseNow = Date.now()
                            stage.typed = text
                            if (text.trim() === "") stage.todo = false
                            if (stage.message !== "") { stage.message = ""; stage.fault = false }
                        }
                        Keys.onPressed: e => {
                            if (stage.tabKey(e)) return
                            const enter = e.key === Qt.Key_Return || e.key === Qt.Key_Enter
                            if (enter) stage.submit(!!(e.modifiers & Qt.ShiftModifier))
                            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { if (text.trim() !== "") stage.todo = !stage.todo }
                            else if (e.key === Qt.Key_Down || ((e.modifiers & Qt.ControlModifier) && e.key === Qt.Key_J)) notesList.enter()
                            else if (e.key === Qt.Key_Escape) { if (text !== "") stage.clearField(); else stage.dismissRequested() }
                            else if (e.key === Qt.Key_Z && (e.modifiers & Qt.ControlModifier) && !canUndo && notesList.visible && notesList.advanceUndo.advanced) notesList.advanceUndo.undo()
                            else return
                            e.accepted = true
                        }

                        Text { visible: field.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: stage.placeholder; color: Theme.textSecondary; font: field.font }
                    }

                    Rectangle {
                        width: 2
                        height: Math.round(Theme.sizeXl * 2.1)
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.min(parent.width - 2, Math.max(0, field.cursorRectangle.x))
                        color: Theme.signal
                        visible: field.activeFocus && field.selectedText.length === 0
                    }
                }

                Item { id: glyphSpace; x: fieldBox.x + fieldBox.width + 14; width: 74; height: 74; anchors.verticalCenter: parent.verticalCenter }
            }

            Row {   // live: what Enter will do (or why it can't), then the saved answer
                x: fieldRow.x + fieldBox.x
                y: fieldRow.y + fieldRow.height + 6
                width: fieldRow.width - fieldBox.x
                spacing: 8
                LauncherLabel { visible: stage.parsed.kind === "todo" && stage.message === ""; text: "[ ]"; color: Theme.text; font.pixelSize: Theme.sizeRead }
                LauncherLabel {
                    width: parent.width - 40
                    text: stage.status
                    color: text.indexOf("[!]") === 0 ? Theme.warning : stage.message !== "" ? Theme.text : Theme.textSecondary
                    font.pixelSize: Theme.sizeRead
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                x: notesList.x - 12
                y: 8
                width: notesList.width + 24
                height: stageBox.height - 16
                radius: Theme.corner(10)
                color: Qt.rgba(Theme.base.r, Theme.base.g, Theme.base.b, 0.56)
                border.width: 1
                border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.12)
                Rectangle {
                    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 10; rightMargin: 10 }
                    height: 1
                    gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0.0; color: "transparent" } GradientStop { position: 0.5; color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.14) } GradientStop { position: 1.0; color: "transparent" } }
                }
            }

            NotesList {
                id: notesList
                visible: stage.openId === ""
                today: stage.todayKey
                x: Math.round(stageBox.width * 0.56)
                width: Math.round(stageBox.width * 0.41)
                height: Math.min(stageBox.height - 24, 24 + 8 + 8 * notesList.rowH)
                anchors.verticalCenter: parent.verticalCenter
                onBackToField: stage.focusField()
                onOpenItem: itemId => stage.openEditor(itemId)
                onRibbonRequested: ribbonSlot.enter()
                onTabChanged: stage.todo = false
            }

            NotesEditor {
                id: editor
                visible: stage.openId !== ""
                itemId: stage.openId
                x: notesList.x
                width: notesList.width
                height: stageBox.height - 24
                anchors.verticalCenter: parent.verticalCenter
                keyFilter: e => stage.tabKey(e)
                onCloseRequested: msg => stage.editorClosed(msg)
            }
        }

        NotesDayRibbon {
            id: ribbonSlot
            anchors { left: parent.left; right: parent.right; bottom: keyBar.top; bottomMargin: 4 }
            height: 40
            today: stage.todayKey
            onPicked: day => { if (stage.openId === "" || editor.leave(false)) { Ui.noteDay = day; notesList.tab = "days" } }
            onBackRequested: { if (notesList.rows.length) notesList.enter(); else stage.focusField() }
        }

        KeyHints {
            id: keyBar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 32
            hints: stage.openId !== ""
                ? [{ k: "Tab", t: qsTr("body") }, { k: "⇧Tab", t: qsTr("title") }, { k: "Ctrl+Tab", t: qsTr("tab") }, { k: "Esc", t: editor.discardArmed ? qsTr("again: discard") : qsTr("save · back") }]
                : notesList.listFocused
                ? [{ k: "↑↓", t: qsTr("move") }, { k: "Space", t: qsTr("done") }, { k: "P", t: qsTr("pin") }, { k: "Del", t: qsTr("remove") }, { k: "⏎", t: qsTr("open") }, { k: "Ctrl+Tab", t: qsTr("tab") }, { k: "Esc", t: qsTr("back") }]
                : [{ k: "⏎", t: qsTr("save") }, { k: "Tab", t: qsTr("to-do") }, { k: "⇧⏎", t: qsTr("note") }, { k: "↓", t: qsTr("list") }, { k: "Ctrl+Tab", t: qsTr("tab") }, { k: "Esc", t: field.text !== "" ? qsTr("clear") : qsTr("close") }]
        }
    }
}

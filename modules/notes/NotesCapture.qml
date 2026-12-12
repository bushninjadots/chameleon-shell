pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.components
import qs.modules.bento
import "../stash/StashPlacement.js" as Placement
import "../../services/notes/NotesLogic.js" as N

// NotesCapture — the quick-capture field that drops from the bar's notes module (Ui.noteCaptureAnchor; null = top-right
// of the focused screen). Enter saves a line (Tab first: a to-do), shows NotesService's answer for 900 ms and closes;
// a refused save keeps the text and shows the "[!]" fault. Shift+Enter hands the text to the stage. Esc closes.
// Closed any other way with text still in the field (Esc, a click outside, another panel): the text waits in
// Ui.noteCaptureDraft and comes back on the next open.
PanelWindow {
    id: root
    property int keyFocus: WlrKeyboardFocus.Exclusive   // QA copies pass WlrKeyboardFocus.None
    property bool todo: false                          // Tab armed: Enter stores a to-do
    property string message: ""                        // NotesService.capture's answer
    property bool fault: false
    property bool saved: false
    property string typed: ""                          // field.text, kept on the root: children may be gone at destruction
    property bool handedOff: false                     // Shift+Enter gave the text to the stage
    property alias text: field.text
    readonly property var parsed: N.parseCapture(field.text, todo ? "todo" : "line", Date.now())
    readonly property var trigger: Ui.noteCaptureAnchor
    readonly property var bar: trigger?.bar ?? null
    readonly property var placement: {
        const displayWidth = screen?.width ?? implicitWidth
        const displayHeight = screen?.height ?? implicitHeight
        const inset = ShellState.bezelWidth + 8
        const fallback = { x: displayWidth - implicitWidth - inset, y: ShellState.topBarReservedHeight + 8 }
        if (!bar || !trigger) return fallback
        const point = trigger.mapToItem(bar.contentItem, 0, 0)
        const edge = bar.edge || "top"
        const host = bar.isCorner || bar.vertical ? null : trigger.hostInfo()
        return Placement.position(edge, {
            x: bar.screenOriginX + point.x, y: bar.screenOriginY + point.y,
            width: trigger.width, height: trigger.height,
            edgeY: host ? bar.screenOriginY + host.T : null
        }, displayWidth, displayHeight, implicitWidth, implicitHeight, inset)
    }

    function close() { Ui.noteCaptureOpen = false }
    function submit() {
        if (saved || field.text.trim() === "") return
        const r = NotesService.capture(field.text, todo ? "todo" : "line")
        message = r.message
        fault = !r.ok
        if (!r.ok) return                       // keep the text: the user can fix it or retry
        saved = true
        closeTimer.start()
    }
    function toStage() {
        if (saved) return
        handedOff = true
        Ui.noteDraft = Ui.noteDraft.trim() !== "" ? Ui.noteDraft + " " + field.text : field.text   // never over a stage draft
        Ui.noteCaptureOpen = false
        Ui.notesOpen = true
    }

    screen: bar?.screen ?? Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors { top: true; left: true }
    margins { left: root.placement.x; top: root.placement.y }
    implicitWidth: Math.min(404, Math.max(240, (screen?.width ?? 420) - 2 * ShellState.bezelWidth - 16))
    implicitHeight: content.implicitHeight + 20
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "chameleon-notes-capture"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.keyFocus

    HudFrame {
        anchors.fill: parent
        barId: root.bar?.barId ?? ""
        frameStyle: "hairline"
    }

    // a click anywhere outside closes it, like the other floating panels
    HyprlandFocusGrab {
        windows: [root]
        active: root.keyFocus !== WlrKeyboardFocus.None
        onCleared: { Ui.noteCaptureGrabClosedAt = Date.now(); root.close() }   // the module's own click lands here first
    }

    Timer {   // a reading hold for the confirmation, not motion: stays 900 ms under reduced motion too
        id: closeTimer
        interval: 900
        onTriggered: root.close()
    }

    Component.onCompleted: {
        if (Ui.noteCaptureDraft !== "") { field.text = Ui.noteCaptureDraft; Ui.noteCaptureDraft = ""; field.cursorPosition = field.length }
        Qt.callLater(() => field.forceActiveFocus())
    }
    Component.onDestruction: if (!saved && !handedOff && typed.trim() !== "") Ui.noteCaptureDraft = typed

    ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        BentoLabel {
            text: qsTr("NOTES // CAPTURE")
            color: Theme.textSecondary
            font.pixelSize: Theme.sizeXs
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {   // the to-do box: lit while Tab has armed it
                visible: root.todo || root.parsed.kind === "todo"
                text: "[ ]"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: Theme.sizeLg
            }
            TextInput {
                id: field
                Layout.fillWidth: true
                focus: true
                activeFocusOnTab: false
                readOnly: root.saved
                clip: true
                color: Theme.text
                selectionColor: Theme.signal
                selectedTextColor: Theme.base
                font.family: Theme.fontDisplay
                font.pixelSize: Theme.sizeXl
                Accessible.role: Accessible.EditableText
                Accessible.name: qsTr("Quick note")
                onTextChanged: {
                    root.typed = text
                    if (text.trim() === "") root.todo = false
                    if (root.fault) { root.fault = false; root.message = "" }
                }
                Keys.onPressed: event => {
                    const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                    if (enter && (event.modifiers & Qt.ShiftModifier)) root.toStage()
                    else if (enter) root.submit()
                    else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { if (text.trim() !== "" && !root.saved) root.todo = !root.todo }
                    else if (event.key === Qt.Key_Escape) root.close()
                    else return
                    event.accepted = true
                }
                Text {
                    visible: !field.text && !root.saved
                    text: qsTr("jot a line…")
                    color: Theme.muted
                    font: field.font
                }
            }
        }

        BentoLabel {   // live: what Enter will do (or why it can't), then the saved answer
            Layout.fillWidth: true
            text: root.saved || root.fault ? root.message
                : root.parsed.hint.indexOf("[!]") === 0 ? root.parsed.hint   // the latest typing wins over an old saveError
                : NotesService.saveError ? "[!] " + NotesService.saveError
                : root.parsed.hint || qsTr("ENTER SAVES · @FRI 14:30 DATES IT")
            color: text.indexOf("[!]") === 0 ? Theme.warning : root.saved ? Theme.text : Theme.textSecondary
            font.pixelSize: Theme.sizeSm
            elide: Text.ElideRight
        }

        KeyHints {
            Layout.fillWidth: true
            hints: [{ k: "⏎", t: qsTr("save") }, { k: "Tab", t: qsTr("to-do") }, { k: "⇧⏎", t: qsTr("notes") }, { k: "Esc", t: qsTr("close") }]
        }
    }
}

pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell
import qs.services
import qs.components
import qs.modules.customizer
import "TokensApply.js" as TokensApply

// PenTokensCard — the sandbox's Export tab: the live layout / geometry / theme state as JSON. Copy puts it on the
// clipboard; Apply validates the edited text (TokensApply + StateValidator), deep-merges it over the current state
// and goes through the 10 s auto-revert. The text is built only while the card is open.
CustomizerCard {
    id: card
    required property var ctx
    property string domain: "all"
    property string status: ""
    property bool statusError: false

    function snapshot() {
        if (card.domain === "all") return { layout: ShellState.layout, geometry: ShellState.geometry, theme: ShellState.theme }
        return ShellState[card.domain]
    }
    function refresh() {
        editor.text = JSON.stringify(card.snapshot(), null, 2)
        card.status = ""
    }
    function copy() {
        Quickshell.clipboardText = editor.text
        card.statusError = false
        card.status = "COPIED " + editor.text.length + " CHARS"
    }
    function apply() {
        const p = TokensApply.plan(editor.text, card.domain)
        card.statusError = Boolean(p.error)
        if (p.error) { card.status = "[!] " + p.error; return }
        let failed = ""
        card.ctx.risky("Apply tokens JSON", () => {
            for (const w of p.writes) {
                const err = ShellState.set(w.file, w.path, ShellState.merge(ShellState[w.file][w.path], w.value))
                if (err && !failed) failed = w.file + "." + w.path + ": " + err
            }
        })
        card.statusError = failed.length > 0
        card.status = failed ? "[!] " + failed : "APPLIED " + p.writes.length + " KEYS · KEEP OR REVERT"
    }

    title: "Tokens JSON"
    open: false
    advanced: true
    badge: card.domain.toUpperCase()
    description: "Each top-level key maps to one state file. Edit, then Apply: it is checked first and auto-reverts in 10 s."
    onOpenChanged: if (card.open) card.refresh()
    onDomainChanged: if (card.open) card.refresh()

    CustomizerPicker {
        options: [ { v: "all", t: "ALL" }, { v: "layout", t: "LAYOUT" }, { v: "geometry", t: "GEOMETRY" }, { v: "theme", t: "THEME" } ]
        current: card.domain
        onChose: v => card.domain = v
    }
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 240
        color: Theme.surface
        border.width: 1
        border.color: editor.activeFocus ? Theme.signal : Theme.hairline
        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: Theme.spaceSm
            contentWidth: editor.paintedWidth
            contentHeight: editor.paintedHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: ChameleonScrollBar {}
            TextEdit {
                id: editor
                width: Math.max(flick.width, paintedWidth)
                color: Theme.text
                selectionColor: Theme.signal
                selectedTextColor: Theme.base
                font.family: Theme.fontMono
                font.pixelSize: Theme.sizeRead
                selectByMouse: true
                persistentSelection: true
                activeFocusOnTab: true
                Accessible.role: Accessible.EditableText
                Accessible.name: "Tokens JSON for " + card.domain
                onCursorRectangleChanged: {
                    const r = cursorRectangle
                    if (r.y < flick.contentY) flick.contentY = r.y
                    else if (r.y + r.height > flick.contentY + flick.height) flick.contentY = r.y + r.height - flick.height
                }
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spaceXs
        CustomizerChoice { text: "RELOAD"; hint: "Read the current state again (drops your edits)"; onPicked: card.refresh() }
        CustomizerChoice { text: "COPY"; hint: "Copy the JSON to the clipboard"; onPicked: card.copy() }
        CustomizerChoice { text: "APPLY JSON"; hint: "Validate and apply the edited JSON (10 s auto-revert)"; onPicked: card.apply() }
    }
    CustomizerLabel {
        visible: card.status.length > 0
        Layout.fillWidth: true
        text: card.status
        color: card.statusError ? Theme.warningInk : Theme.textSecondary
        font.pixelSize: Theme.sizeRead
        wrapMode: Text.Wrap
    }
}

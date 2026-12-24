pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services

// ClockCard — SYS.CFG → BAR → CLOCK. Writes layout.clockFormat / layout.clockTimezone through ShellState.set, the same
// validated path IPC uses, so a value set over IPC shows here and a value typed here is what `get` returns.
CustomizerCard {
    id: card
    title: "Clock"
    description: "Pick a format, or write your own: hh or HH for the hour (12 or 24 h), mm minutes, ss seconds, AP for am/pm."
    readonly property string fmt: ShellState.layout.clockFormat || "hh:mm AP"
    readonly property string tz: ShellState.layout.clockTimezone || ""
    badge: fmt.toUpperCase() + (tz ? " · " + tz.toUpperCase() : " · LOCAL")
    property string error: ""
    function apply(key, value) { const e = ShellState.set("layout", key, value); card.error = e || "" }

    component Field: Rectangle {
        radius: Theme.corner(4)
        id: fieldBox
        property alias text: input.text
        property string placeholder: ""
        signal accepted(string value)
        Layout.fillWidth: true; implicitHeight: Math.max(24, hint.implicitHeight + 8)   // the hint wraps in a narrow panel
        color: Theme.base; border.width: 1; border.color: input.activeFocus ? Theme.signal : Theme.hairline
        TextInput {
            id: input; anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 6; verticalAlignment: TextInput.AlignVCenter
            color: Theme.text; selectionColor: Theme.signal; clip: true; font.family: Theme.font; font.pixelSize: Theme.sizeRead
            activeFocusOnTab: true
            Accessible.role: Accessible.EditableText
            Accessible.name: fieldBox.placeholder
            onAccepted: fieldBox.accepted(text.trim())
        }
        CustomizerLabel { id: hint; visible: !input.text; x: 6; width: parent.width - 12; wrapMode: Text.WordWrap; anchors.verticalCenter: parent.verticalCenter; text: fieldBox.placeholder; color: Theme.textSecondary; font.pixelSize: Theme.sizeRead }
    }

    CustomizerPicker {
        showLabel: true
        label: qsTr("Clock format")
        options: [ { v: "hh:mm AP", t: "12H" }, { v: "HH:mm", t: "24H" }, { v: "HH:mm:ss", t: "24H WITH SECONDS" }, { v: "ddd hh:mm AP", t: "DAY AND 12H" } ]
        current: card.fmt
        onChose: v => card.apply("clockFormat", v)
    }
    Field { placeholder: "Your own format, Enter to apply (now: " + card.fmt + ")"; onAccepted: v => { card.apply("clockFormat", v); if (!card.error) text = "" } }

    CustomizerPicker {
        showLabel: true
        label: qsTr("Timezone")
        options: [ { v: "", t: "LOCAL" }, { v: "UTC", t: "UTC" } ]
        current: card.tz
        onChose: v => card.apply("clockTimezone", v === "" ? undefined : v)
    }
    Field { placeholder: "Another zone, such as Europe/Madrid, Enter to apply (now: " + (card.tz || "local") + ")"; onAccepted: v => { card.apply("clockTimezone", v === "" ? undefined : v); if (!card.error) text = "" } }

    CustomizerLabel {
        visible: card.error !== "" || !ChronoService.tzValid
        Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: Theme.sizeRead; color: Theme.warning
        text: card.error !== "" ? "[!] " + card.error.replace(/^ERR: /, "") : "[!] There is no timezone called " + card.tz + ", so the clock shows local time."
    }
}

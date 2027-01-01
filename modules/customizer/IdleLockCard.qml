pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.components

// IdleLockCard — SYS.CFG › SYSTEM › LOCK & PRIVACY: how long the session sits idle before hypridle dims, locks, turns the
// screen off and suspends (IdleService → tools/idle-settings.sh → hypridle.conf), plus keep-awake and lock-now. The times only
// show while something runs them; else the card says what is wrong.
CustomizerCard {
    id: idleCard
    title: qsTr("Screen & lock")
    badge: IdleService.busy ? qsTr("Saving") : CaffeineService.enabled ? qsTr("Keep awake on") : IdleService.theirs ? qsTr("Your own setup") : !IdleService.works && IdleService.state !== "" ? qsTr("[!] Off") : (IdleService.lock > 0 ? qsTr("Lock %1").arg(idleCard.fmt(IdleService.lock)) : qsTr("No auto-lock"))
    searchWords: "lock screen time dim screen idle timeout sleep screensaver suspend sound"
    description: qsTr("What happens when you leave the computer alone, and after how long.")

    function fmt(s) {
        if (s <= 0) return qsTr("Never")
        if (s < 60) return qsTr("%1 S").arg(s)
        if (s % 3600 === 0) return qsTr("%1 H").arg(s / 3600)
        return qsTr("%1 min").arg(Math.round(s / 6) / 10)
    }
    readonly property var rows: [
        { key: "dim", label: qsTr("Dim the screen"), hint: qsTr("Lower the brightness as a warning"), presets: [0, 60, 120, 180, 270, 300, 600, 900] },
        { key: "lock", label: qsTr("Lock the screen"), hint: qsTr("Lock the session"), presets: [0, 60, 120, 180, 300, 600, 900, 1800] },
        { key: "screen_off", label: qsTr("Turn the screen off"), hint: qsTr("Turn the display off"), presets: [0, 120, 300, 600, 900, 1200, 1800, 3600] },
        { key: "suspend", label: qsTr("Suspend"), hint: qsTr("Put the laptop to sleep"), presets: [0, 300, 600, 900, 1200, 1800, 3600] }
    ]
    function valueOf(key) {
        return key === "dim" ? IdleService.dim : key === "lock" ? IdleService.lock : key === "screen_off" ? IdleService.screenOff : IdleService.suspend
    }

    Component.onCompleted: IdleService.check()
    CustomizerNote {
        visible: text.length > 0
        color: IdleService.works ? Theme.textSecondary : Theme.warning
        text: {
            switch (IdleService.state) {
            case "own": return qsTr("You have an idle setup of your own (hypridle or swayidle), so the times are set there. Chameleon leaves it alone.")
            case "own-stopped": return qsTr("[!] You have an idle setup of your own (hypridle or swayidle), but it is not running, so the screen does not dim, lock or turn off by itself.")
            case "missing": return qsTr("[!] hypridle is not installed, so the screen does not dim, lock or turn off by itself. Run ~/.config/quickshell/chameleon/install.sh to add it.")
            case "stopped": return qsTr("[!] hypridle does not run, so the screen does not dim, lock or turn off by itself. Pick a time to start it.")
            case "copy": return qsTr("[!] This is a copy of the shell, not the installed one, so it leaves dimming and locking alone.")
            }
            return ""
        }
    }
    Repeater {
        model: IdleService.theirs ? [] : idleCard.rows
        ColumnLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            Component.onCompleted: Ui.registerSettingsControl(row, "row", row.modelData.label)
            Component.onDestruction: Ui.unregisterSettingsEntry(row)
            CustomizerLabel {
                Layout.fillWidth: true
                text: row.modelData.label + "  ·  " + idleCard.fmt(idleCard.valueOf(row.modelData.key))
                color: Theme.textSecondary; font.family: Theme.fontMono; font.pixelSize: Theme.sizeText
            }
            GridLayout {
                Layout.fillWidth: true; uniformCellWidths: true; columns: width < 520 ? 4 : 8; rowSpacing: 4; columnSpacing: 4
                Repeater {
                    model: row.modelData.presets
                    CustomizerChoice {
                        required property int modelData
                        segmented: true
                        text: idleCard.fmt(modelData)
                        hint: modelData > 0 ? qsTr("%1 after %2 idle").arg(row.modelData.hint).arg(idleCard.fmt(modelData).toLowerCase()) : qsTr("Never: %1").arg(row.modelData.hint.toLowerCase())
                        active: idleCard.valueOf(row.modelData.key) === modelData
                        enabled: !ShellState.safeMode
                        onPicked: IdleService.set(row.modelData.key, modelData)
                    }
                }
            }
        }
    }
    TacticalToggle {
        visible: IdleService.suspend > 0 && !IdleService.theirs
        settingsRow: true
        label: qsTr("Also suspend while plugged in")
        checked: IdleService.suspendOnAc
        enabled: !ShellState.safeMode
        onToggled: on => IdleService.set("suspend_on_ac", on)
    }
    CustomizerLabel {   // order mistakes that leave a gap someone could walk up to
        Layout.fillWidth: true; wrapMode: Text.Wrap; color: Theme.warning; font.pixelSize: Theme.sizeText
        visible: text.length > 0
        text: IdleService.theirs ? "" : IdleService.lock > 0 && IdleService.screenOff > 0 && IdleService.screenOff < IdleService.lock
              ? qsTr("[!] The screen turns off before it locks: until then the session is unlocked behind a dark screen.")
              : IdleService.dim > 0 && IdleService.lock > 0 && IdleService.dim >= IdleService.lock
              ? qsTr("[!] Dimming comes at or after the lock, so it gives no warning. Pick a shorter dim time.") : ""
    }
    CustomizerLabel { Layout.fillWidth: true; wrapMode: Text.Wrap; text: IdleService.error; visible: text.length > 0; color: Theme.warning; font.pixelSize: Theme.sizeText }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Sound when the screen locks and unlocks")
        checked: IdleService.lockSound
        enabled: !ShellState.safeMode
        onToggled: on => IdleService.setLockSound(on)
    }
    TacticalToggle {
        settingsRow: true
        label: qsTr("Keep awake until I turn this off")
        checked: CaffeineService.enabled
        onToggled: on => CaffeineService.setEnabled(on)
    }
    RowLayout {
        Layout.fillWidth: true; spacing: 6
        CustomizerChoice { text: qsTr("Lock now"); hint: qsTr("Lock the screen now"); onPicked: SessionService.leave("lock") }
    }
}
